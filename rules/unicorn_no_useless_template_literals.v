module rules

import estree
import time

// Port of the `unicorn/no-useless-template-literals` rule of eslint-plugin-unicorn 81.0.2, with its
// fix and its suggestion.

const untxtl_messages = {
	'no-useless-template-literals':            'Do not use unnecessary template literal expressions.'
	'no-useless-template-literals/suggestion': 'Use `{{replacement}}` instead.'
}

// UntxtlPart is the static value of an interpolation: as text, and as the raw text of a template.
struct UntxtlPart {
	is_static           bool
	cooked              string
	raw                 string
	incompatible_escape bool
	fixable             bool
}

// untxtl_unary_value ports getStaticUnaryStringValue: a signed number, or a BigInt with a minus.
fn untxtl_unary_value(t &estree.EsTree, node int) ?string {
	if t.typ(node) != .unary_expression {
		return none
	}
	operator := t.string_of(node, .operator) or { return none }
	argument := t.node(node, .argument) or { return none }
	if operator !in ['+', '-'] || t.typ(argument) != .literal {
		return none
	}
	value := t.get(argument, .value)
	if value is f64 {
		return js_number_to_string(if operator == '-' { -value } else { value })
	}
	if operator == '-' && unb_is_bigint_literal(t, argument) {
		digits := t.string_of(argument, .bigint) or { return none }
		return if digits == '0' { '0' } else { '-${digits}' }
	}
	return none
}

// untxtl_static_part ports getStaticInterpolationValue.
fn (c &Checker) untxtl_static_part(t &estree.EsTree, node int, fixable bool) UntxtlPart {
	if text := untxtl_unary_value(t, node) {
		return UntxtlPart{
			is_static: true
			cooked:    text
			raw:       text
			fixable:   fixable
		}
	}
	if t.typ(node) == .literal {
		if un_is_regex_literal(t, node) {
			return UntxtlPart{}
		}
		value := t.get(node, .value)
		if value is string && !unb_is_bigint_literal(t, node) {
			raw := un_raw(t, node)
			inner := raw[1..raw.len - 1]
			return UntxtlPart{
				is_static:           true
				cooked:              value
				raw:                 unc_escape_template_element_raw(inner)
				incompatible_escape: unc_has_template_incompatible_escape(inner)
				fixable:             fixable
			}
		}
		// Numbers, booleans, `null` and BigInts.
		text := if unb_is_bigint_literal(t, node) {
			t.string_of(node, .bigint) or { '' }
		} else if value is f64 {
			js_number_to_string(value)
		} else {
			un_raw(t, node)
		}
		return UntxtlPart{
			is_static: true
			cooked:    text
			raw:       text
			fixable:   fixable
		}
	}
	if t.typ(node) == .template_literal && (t.list(node, .expressions) or { []int{} }).len == 0 {
		quasis := t.list(node, .quasis) or { return UntxtlPart{} }
		value := t.get(quasis[0], .value)
		if value is estree.TemplateValue {
			return UntxtlPart{
				is_static: true
				cooked:    value.cooked
				raw:       c.src[t.nodes[node].start + 1..t.nodes[node].end - 1]
				fixable:   fixable
			}
		}
	}
	return UntxtlPart{}
}

// untxtl_append ports appendTemplateRaw; none when the text would make an octal escape.
fn untxtl_append(raw string, addition string) ?string {
	if untext_at(addition, 0).is_digit() && raw.ends_with('0') && un_is_escaped_at(raw, raw.len - 1) {
		return none
	}
	if addition.starts_with('{') && raw.ends_with('$') && !un_is_escaped_at(raw, raw.len - 1) {
		return raw[..raw.len - 1] + '\\$' + addition
	}
	return raw + addition
}

// untxtl_replacement ports getReplacement: the template with its static interpolations in its text, or
// a string when nothing else is left.
fn (c &Checker) untxtl_replacement(t &estree.EsTree, quasis []int, parts []UntxtlPart) ?string {
	if parts.all(it.is_static) && quasis.all(un_template_raw(t, it) == '') {
		return unb_escape_string(parts.map(it.cooked).join(''), "'")
	}
	if parts.any(it.incompatible_escape) {
		return none
	}
	mut raw := ''
	for i, quasi in quasis {
		raw = untxtl_append(raw, un_template_raw(t, quasi))?
		if i == parts.len {
			break
		}
		if parts[i].is_static {
			raw = untxtl_append(raw, parts[i].raw)?
		} else {
			start, end := untxtl_interpolation_range(t, quasis, i)
			raw += c.src[start..end]
		}
	}
	return '`${raw}`'
}

// untxtl_interpolation_range ports getInterpolationRange: the `${…}` at `index`.
fn untxtl_interpolation_range(t &estree.EsTree, quasis []int, index int) (int, int) {
	return t.nodes[quasis[index]].end - 2, t.nodes[quasis[index + 1]].start + 1
}

// untxtl_should_ignore ports shouldIgnoreTypeScriptTemplate: `string` is not assignable to the type
// the place of the template wants (a template literal type), or there are no types. A .vue or .svelte
// file is not a TypeScript file for it (isTypeScriptFile): none is ignored there.
fn (mut c Checker) untxtl_should_ignore(t &estree.EsTree, node int, abs_path string, mut stats Stats) !bool {
	if !c.is_typescript_file() {
		return false
	}
	if !c.scope_setup.type_information {
		return true
	}
	ts := t.ts_node(node) or { return true }
	c.resolve_node_types([ts], abs_path, mut stats)!
	mut wanted := c.contextual_type(ts)!
	if wanted.is_null() {
		wanted = c.node_type(ts) or { return true }
	}
	return !c.assignable(c.intrinsic('getStringType')!.id, wanted.id)!
}

// untxtl_dynamic_problem is the problem of `${expression}`: a suggestion of `String(expression)`.
fn (mut c Checker) untxtl_dynamic_problem(t &estree.EsTree, tokens &SourceTokens, node int, expression int, has_comments bool) !Finding {
	mut suggestions := []Suggestion{}
	if !has_comments {
		mut replacement := 'String(${c.unb_call_argument_text(t, tokens, expression)})'
		if c.unb_is_in_unparenthesized_new_callee(t, tokens, node) {
			replacement = '(${replacement})'
		}
		mut fixes := [fix_replace_range(t.nodes[node].start, t.nodes[node].end, replacement)]
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
		_, fix := c.merge_fixes(fixes)!
		suggestions << Suggestion{
			message_id: 'no-useless-template-literals/suggestion'
			data:       {
				'replacement': replacement
			}
			fix:        fix
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'no-useless-template-literals'
		suggestions: suggestions
	}
}

fn (mut c Checker) lint_unicorn_no_useless_template_literals(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .template_literal {
			continue
		}
		stats.checked++
		expressions := t.list(node, .expressions) or { continue }
		if expressions.len == 0 || un_is_tagged_template(t, node, []) {
			continue
		}
		quasis := t.list(node, .quasis) or { continue }
		mut parts := []UntxtlPart{cap: expressions.len}
		for i, expression in expressions {
			start, end := untxtl_interpolation_range(t, quasis, i)
			parts << c.untxtl_static_part(t, expression, !un_has_comment_in_range(tokens,
				start, end))
		}
		is_expression_only := expressions.len == 1 && quasis.all(un_template_raw(t, it) == '')
		if parts.all(!it.is_static) {
			if !is_expression_only {
				continue
			}
			parent := t.nodes[node].parent
			if (unb_is_const_assertion(t, parent) && t.node(parent, .expression) or { -1 } == node)
				|| c.untxtl_should_ignore(t, node, abs_path, mut stats)! {
				continue
			}
			start, end := untxtl_interpolation_range(t, quasis, 0)
			findings << c.untxtl_dynamic_problem(t, tokens, node, expressions[0],
				un_has_comment_in_range(tokens, start, end))!
			continue
		}
		mut replacement := ?string(none)
		if parts.all(!it.is_static || it.fixable) {
			replacement = c.untxtl_replacement(t, quasis, parts)
		}
		text := replacement or { '' }
		has_fix := text != '' && (text.starts_with('`') || !unc_is_in_directive_prologue(t, node))
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-useless-template-literals'
			has_fix:    has_fix
			fix:        if has_fix {
				fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
			} else {
				Fix{}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
