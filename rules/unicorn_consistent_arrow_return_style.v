module rules

import estree
import time

// Port of the `unicorn/consistent-arrow-return-style` rule of eslint-plugin-unicorn 81.0.2.

const ucars_messages = {
	'useExplicitReturn': 'Use an explicit return for a multiline arrow function body.'
	'useImplicitReturn': 'Use an implicit return for a single-line return expression.'
}

fn (mut c Checker) lint_unicorn_consistent_arrow_return_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .arrow_function_expression {
			continue
		}
		stats.checked++
		body := t.node(node, .body) or { continue }
		mut message_id := 'useExplicitReturn'
		mut fix := ?Fix(none)
		if t.typ(body) == .block_statement {
			expression := unb_function_return_expression(t, node)
			if expression < 0
				|| unfunctions_is_multiline(c.un_parenthesized_text(t, tokens, expression)) {
				continue
			}
			message_id = 'useImplicitReturn'
			fix = c.ucars_implicit_fix(t, tokens, body, expression)
		} else {
			if !unfunctions_is_multiline(c.un_parenthesized_text(t, tokens, body)) {
				continue
			}
			fix = c.ucars_explicit_fix(t, tokens, body)
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: message_id
		}
		if replacement := fix {
			if !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [], false) {
				finding = Finding{
					...finding
					has_fix: true
					fix:     replacement
				}
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ucars_explicit_fix ports getExplicitReturnFix.
fn (c &Checker) ucars_explicit_fix(t &estree.EsTree, tokens &SourceTokens, body int) ?Fix {
	start, end := c.un_parenthesized_range(t, tokens, body)
	arrow := tokens.before(start, false)?
	first := tokens.after(arrow.end, false)?
	on_arrow_line := t.line_of(first.start) == t.line_of(arrow.start)
	// A string, a template or a JSX text of several lines would change with another indentation.
	if on_arrow_line && unb_node_tokens(t, tokens, body).any(it.kind in [.string_, .template,
		.jsx_text]
		&& t.line_of(it.start) != t.line_of(it.end)) {
		return none
	}
	linebreak := c.unb_linebreak()
	unit := c.un_indent_unit(t, tokens)
	indent := c.un_line_indent(arrow.start)
	mut text := if t.typ(body) == .object_expression {
		c.un_text(t, body)
	} else {
		c.src[start..end]
	}
	if on_arrow_line {
		text = un_reindent_text(text, '', unit)
	}
	return fix_replace_range(arrow.end, end, ' {${linebreak}${indent}${unit}return ${text};${linebreak}${indent}}')
}

// ucars_implicit_fix ports getImplicitReturnFix: none where the next token could go on with the
// expression.
fn (c &Checker) ucars_implicit_fix(t &estree.EsTree, tokens &SourceTokens, body int, expression int) ?Fix {
	if next := tokens.after(t.nodes[body].end, false) {
		if next.kind in [.regular_expression, .template] || c.token_text(next) in ['[', '(', '/',
			'\`', '+', '-', '*', '.', '<'] {
			return none
		}
	}
	return fix_replace_range(t.nodes[body].start, t.nodes[body].end, c.unc_concise_arrow_body_text(t,
		tokens, expression))
}
