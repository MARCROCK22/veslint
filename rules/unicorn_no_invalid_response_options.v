module rules

import estree
import math
import time

// Port of the `unicorn/no-invalid-response-options` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const uniro_messages = {
	'invalid-status':             'Response status must be in the range 200 to 599.'
	'body-with-null-body-status': 'A response with status {{status}} cannot have a body.'
	'invalid-redirect-status':    '`Response.redirect()` status must be 301, 302, 303, 307, or 308.'
	'remove-body':                'Replace the response body with `undefined`.'
}

fn (mut c Checker) lint_unicorn_no_invalid_response_options(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.new_expression, .call_expression] {
			continue
		}
		stats.checked++
		is_target := if typ == .new_expression {
			un_is_new(t, node, names: ['Response'], minimum_arguments: 2)
		} else {
			un_is_method_call(t, node,
				objects:           ['Response']
				methods:           ['json', 'redirect']
				minimum_arguments: 2
				optional_call:     false
				optional_member:   false
			)
		}
		if !is_target {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		if arguments[..2].any(t.typ(it) == .spread_element) {
			continue
		}
		if typ == .call_expression {
			callee := t.node(node, .callee) or { continue }
			if (t.string_of(t.node(callee, .property) or { continue }, .name) or { '' }) == 'redirect' {
				status := c.uniro_status(mut ctx, arguments[1], 302) or { continue }
				if status !in [301, 302, 303, 307, 308] {
					findings << Finding{
						stmt:       c.es_tree_position(t, arguments[1])
						message_id: 'invalid-redirect-status'
					}
				}
				continue
			}
		}
		if f := c.uniro_response_problem(mut ctx, node, arguments) {
			findings << f
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn uniro_is_primitive_literal(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return un_is_type(t, node, .literal) && t.get(node, .regex) !is estree.RegexInfo
}

fn uniro_is_primitive_global(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return un_is_type(t, node, .identifier)
		&& (t.string_of(node, .name) or { '' }) in ['undefined', 'NaN', 'Infinity']
}

// uniro_static_value ports the rule's own getStaticValue: a simple static value, without trusting the
// coercion of objects in compound expressions or in the initializer of a constant.
fn (mut c Checker) uniro_static_value(mut ctx UnCtx, from int) ?StaticValue {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	expression := un_unwrap_ts_expression(t, c.un_const_initializer(ctx.root, t, node) or { node })
	is_simple := match t.typ(expression) {
		.literal, .object_expression, .array_expression {
			true
		}
		.unary_expression {
			argument := t.node(expression, .argument)?
			uniro_is_primitive_literal(t, argument) || uniro_is_primitive_global(t, argument)
		}
		.template_literal {
			(t.list(expression, .expressions) or { []int{} }).all(uniro_is_primitive_literal(t, it))
		}
		else {
			uniro_is_primitive_global(t, expression)
		}
	}
	if !is_simple {
		return none
	}
	return c.un_static_value_for_control_flow(mut ctx, node)
}

// uniro_status_property ports getStatusProperty: the effective `status` of an inline options object,
// unless a later property could override it.
fn (mut c Checker) uniro_status_property(mut ctx UnCtx, from int) ?int {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) != .object_expression {
		return none
	}
	for property in (t.list(node, .properties)?).reverse() {
		if t.typ(property) != .property {
			return none
		}
		mut name := ''
		if t.flag(property, .computed) or { false } {
			key := c.uniro_static_value(mut ctx, t.node(property, .key)?)?
			if key.value.kind == .number_ {
				continue
			}
			if key.value.kind != .string_ {
				return none
			}
			name = stv_units_string(key.value.units)
		} else {
			name = c.un_property_name_in(t, property) or { continue }
		}
		if name == 'status' {
			is_value := (t.string_of(property, .kind) or { '' }) == 'init'
				&& !(t.flag(property, .method) or { false })
			return if is_value { property } else { none }
		}
	}
	return none
}

// uniro_status ports getStatus: a known primitive status after the conversion of Web IDL to an unsigned
// short, without invoking a coercion of the user.
fn (mut c Checker) uniro_status(mut ctx UnCtx, from int, default_status int) ?int {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .unary_expression && (t.string_of(node, .operator) or { '' }) == 'void' {
		return default_status
	}
	value := c.uniro_static_value(mut ctx, node)?.value
	if value.kind in [.undefined_, .hole_] {
		return default_status
	}
	if value.kind !in [.null_, .number_, .string_, .boolean_] {
		return none
	}
	number := stv_to_number(value)?
	if math.is_nan(number) || math.is_inf(number, 0) {
		return 0
	}
	// Web IDL truncates fractions and wraps unsigned short values modulo 2 ** 16.
	return int(math.fmod(math.fmod(math.trunc(number), 65536) + 65536, 65536))
}

// uniro_response_problem ports getResponseProblem.
fn (mut c Checker) uniro_response_problem(mut ctx UnCtx, node int, arguments []int) ?Finding {
	t := ctx.t
	property := c.uniro_status_property(mut ctx, arguments[1])?
	value := t.node(property, .value)?
	status := c.uniro_status(mut ctx, value, 200)?
	if status < 200 || status > 599 {
		return Finding{
			stmt:       c.es_tree_position(t, value)
			message_id: 'invalid-status'
		}
	}
	if status !in [204, 205, 304] {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, value)
		message_id: 'body-with-null-body-status'
		data:       {
			'status': status.str()
		}
	}
	if t.typ(node) != .new_expression {
		return finding
	}
	return c.uniro_body_problem(mut ctx, arguments[0], finding)
}

// uniro_body_problem ports getBodyProblem: the problem of a body that is proven not to be nullish, with a
// suggestion when its evaluation can be removed.
fn (mut c Checker) uniro_body_problem(mut ctx UnCtx, node int, of_status Finding) ?Finding {
	t := ctx.t
	body := un_unwrap_ts_expression(t, node)
	result := c.uniro_static_value(mut ctx, body) or { StaticValue{} }
	if t.typ(body) !in [.template_literal, .object_expression, .array_expression, .new_expression]
		&& (!result.found || result.value.kind in [.null_, .undefined_, .hole_]) {
		return none
	}
	finding := Finding{
		...of_status
		stmt: c.es_tree_position(t, node)
	}
	// Only simple primitive values avoid user-defined string conversion during body extraction.
	if !result.found || result.value.kind !in [.string_, .number_, .boolean_, .bigint_]
		|| ctx.tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
		return finding
	}
	undefined := if c.unc_is_global_name_available(ctx.root, t, 'undefined', node) {
		'undefined'
	} else {
		'void 0'
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'remove-body'
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, undefined)
			},
		]
	}
}
