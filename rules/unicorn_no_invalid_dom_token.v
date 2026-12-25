module rules

import time

// Port of the `unicorn/no-invalid-dom-token` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const udit_messages = {
	'no-invalid-dom-token/empty':      'DOM tokens must not be empty.'
	'no-invalid-dom-token/whitespace': 'DOM tokens must not contain ASCII whitespace.'
	'no-invalid-dom-token/suggestion': 'Replace with separate tokens.'
}

const udit_token_list_properties = ['classList', 'relList', 'sandbox', 'part', 'sizes', 'blocking',
	'htmlFor', 'controlsList']

// DOM tokens reject exactly Infra's ASCII whitespace, not all JavaScript whitespace.
const udit_whitespace = '\t\n\f\r '

fn (mut c Checker) lint_unicorn_no_invalid_dom_token(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		is_variadic, arguments := c.udit_token_arguments(mut ctx, node) or { continue }
		for argument in arguments {
			if t.typ(argument) == .spread_element {
				// The length of a spread makes the positions after it unknown.
				if !is_variadic {
					break
				}
				continue
			}
			findings << c.udit_problem(mut ctx, argument, is_variadic) or { continue }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// udit_token_arguments are the arguments of a call that are tokens of a DOMTokenList, and whether the
// method takes any number of them.
fn (mut c Checker) udit_token_arguments(mut ctx UnCtx, node int) ?(bool, []int) {
	t := ctx.t
	callee := unb_unwrap_chain_and_ts(t, t.node(node, .callee)?)
	method := c.undom_static_property_name(t, callee)?
	if method !in ['add', 'remove', 'toggle', 'replace'] {
		return none
	}
	object := t.node(callee, .object)?
	receiver := unb_unwrap_chain_and_ts(t, object)
	name := c.undom_static_property_name(t, receiver) or { '' }
	is_property := name in udit_token_list_properties
		&& !unc_is_node_value_not_dom_node(t, unb_unwrap_chain_and_ts(t, t.node(receiver, .object)?))
	if !is_property && !(c.scope_setup.type_information
		&& c.unb_is_target(t, object, UnbTypeOptions{
			family:                       .builtin
			allow_nullish_in_mixed_union: true
			target_type_names:            ['DOMTokenList']
		}, mut ctx.types)) {
		return none
	}
	arguments := t.list(node, .arguments)?
	count := match method {
		'toggle' { 1 }
		'replace' { 2 }
		else { return true, arguments }
	}

	return false, if arguments.len > count { arguments[..count] } else { arguments }
}

fn (mut c Checker) udit_problem(mut ctx UnCtx, argument int, is_variadic bool) ?Finding {
	t := ctx.t
	token := unb_unwrap_ts(t, argument)
	literal := un_static_string_value(t, token)
	mut value := literal
	if value == none {
		if result := c.unb_static_value_for_control_flow(ctx.root, t, token) {
			if result.value.kind == .string_ {
				value = js_any_string_value(result.value)
			}
		}
	}
	mut has_whitespace := false
	mut is_empty := false
	if text := value {
		has_whitespace = text.contains_any(udit_whitespace)
		is_empty = text == ''
	} else if t.typ(token) == .template_literal {
		has_whitespace = (t.list(token, .quasis)?).any(undom_cooked(t, it).contains_any(udit_whitespace))
	}
	if !is_empty && !has_whitespace {
		return none
	}
	mut suggestions := []Suggestion{}
	if is_variadic && has_whitespace {
		if text := literal {
			tokens := udit_split(text)
			start, end := c.un_parenthesized_range(t, ctx.tokens, argument)
			if tokens.len > 0 && !un_has_comment_in_range(ctx.tokens, start, end) {
				suggestions << Suggestion{
					message_id: 'no-invalid-dom-token/suggestion'
					fix:        fix_replace_range(start, end, tokens.map(unb_escape_string(it, "'")).join(', '))
				}
			}
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, argument)
		message_id:  if is_empty {
			'no-invalid-dom-token/empty'
		} else {
			'no-invalid-dom-token/whitespace'
		}
		suggestions: suggestions
	}
}

// udit_split ports `value.split(/[\t\n\f\r ]+/v).filter(Boolean)`.
fn udit_split(text string) []string {
	mut out := []string{}
	mut start := 0
	for i in 0 .. text.len + 1 {
		if i == text.len || udit_whitespace.contains_u8(text[i]) {
			if i > start {
				out << text[start..i]
			}
			start = i + 1
		}
	}
	return out
}
