module rules

import estree
import time

// Port of the `unicorn/no-useless-concat` rule of eslint-plugin-unicorn 81.0.2, with its fix.

const untxuc_messages = {
	'no-useless-concat': 'Do not concatenate two literals, combine them into one.'
}

// untxuc_is_stringish ports isStringish: a string or a template.
fn untxuc_is_stringish(t &estree.EsTree, node int) bool {
	return un_is_string_literal(t, node) || un_is_type(t, node, .template_literal)
}

// untxuc_string_value ports getStringValue: the text of a string or a template, and false for a
// template with expressions.
fn untxuc_string_value(t &estree.EsTree, node int) (string, bool) {
	if t.typ(node) == .literal {
		value := t.get(node, .value)
		return if value is string { value } else { '' }, true
	}
	if (t.list(node, .expressions) or { []int{} }).len > 0 {
		return '', false
	}
	quasis := t.list(node, .quasis) or { return '', false }
	value := t.get(quasis[0], .value)
	return if value is estree.TemplateValue { value.cooked } else { '' }, true
}

// untxuc_has_placeholder ports hasTemplatePlaceholder: `/\$\{[^}]+\}/u`.
fn untxuc_has_placeholder(text string) bool {
	mut from := 0
	for {
		start := text.index_after('\${', from) or { return false }
		end := text.index_after('}', start) or { return false }
		if end > start + 2 {
			return true
		}
		from = start + 1
	}
	return false
}

// untxuc_template_raw ports toTemplateElementRaw: the text of a literal between the backticks of a
// template.
fn (c &Checker) untxuc_template_raw(t &estree.EsTree, node int) string {
	if t.typ(node) == .template_literal {
		return c.src[t.nodes[node].start + 1..t.nodes[node].end - 1]
	}
	raw := un_raw(t, node)
	return unc_escape_template_element_raw(raw[1..raw.len - 1])
}

// untxuc_is_plus ports `node.type === 'BinaryExpression' && node.operator === '+'`.
fn untxuc_is_plus(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .binary_expression)
		&& (t.string_of(node, .operator) or { '' }) == '+'
}

// untxuc_fix is the fix of a concatenation, none when it aborts.
fn (c &Checker) untxuc_fix(t &estree.EsTree, tokens &SourceTokens, node int, left int, right int, replacement string, right_is_dynamic bool) !(bool, Fix) {
	start, _ := c.un_parenthesized_range(t, tokens, left)
	_, end := c.un_parenthesized_range(t, tokens, right)
	node_left := t.node(node, .left) or { return false, Fix{} }
	is_chain := left != node_left
	// The parentheses of `(foo + 'a') + 'b'` are inside the range, and the expressions of the right
	// template would run before the left side becomes a string.
	if un_has_comment_in_range(tokens, start, end)
		|| (is_chain && (right_is_dynamic || c.un_is_parenthesized(t, tokens, node_left))) {
		return false, Fix{}
	}
	mut fixes := []Fix{}
	if replacement.starts_with('`') {
		if unc_has_template_incompatible_escape(replacement) {
			return false, Fix{}
		}
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	}
	text := if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), replacement) {
		';' + replacement
	} else {
		replacement
	}
	fixes << fix_replace_range(start, end, text)
	return c.merge_fixes(fixes)!
}

fn (mut c Checker) lint_unicorn_no_useless_concat(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		stats.checked++
		right := t.node(node, .right) or { continue }
		if !untxuc_is_plus(t, node) || !untxuc_is_stringish(t, right) {
			continue
		}
		// The literal before the `+`: in `foo + 'a' + 'b'`, the right operand of the left one.
		node_left := t.node(node, .left) or { continue }
		mut left := node_left
		if !untxuc_is_stringish(t, left) {
			if !untxuc_is_plus(t, left) {
				continue
			}
			left = t.node(left, .right) or { continue }
			if !untxuc_is_stringish(t, left) {
				continue
			}
		}
		left_line, _ := t.line_column(t.nodes[left].end)
		right_line, _ := t.line_column(t.nodes[right].start)
		if left_line != right_line {
			continue
		}
		left_value, left_is_static := untxuc_string_value(t, left)
		right_value, right_is_static := untxuc_string_value(t, right)
		mut replacement := ''
		if left_is_static && right_is_static {
			joined := left_value + right_value
			// Together they are what no-template-curly-in-string reports.
			if untxuc_has_placeholder(joined) {
				continue
			}
			replacement = unb_escape_string(joined, "'")
			// The concatenation ends the directive prologue: alone, the string could be a directive.
			if left == node_left && unc_is_in_directive_statement_list(t, unb_outermost_ts(t, node))
				&& !c.un_is_parenthesized(t, tokens, node) {
				replacement = '(${replacement})'
			}
		} else {
			left_raw := c.untxuc_template_raw(t, left)
			right_raw := c.untxuc_template_raw(t, right)
			if left_raw.ends_with('$') && right_raw.starts_with('{') {
				continue
			}
			replacement = '`${left_raw}${right_raw}`'
		}
		mut operator := tokens.before(t.nodes[right].start, false) or { continue }
		for c.token_text(operator) != '+' {
			operator = tokens.before(operator.start, false) or { break }
		}
		has_fix, fix := c.untxuc_fix(t, tokens, node, left, right, replacement, !right_is_static)!
		findings << Finding{
			stmt:       c.position_range(operator.start, operator.end)
			message_id: 'no-useless-concat'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
