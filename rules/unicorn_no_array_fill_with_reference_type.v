module rules

import estree
import time

// Port of the `unicorn/no-array-fill-with-reference-type` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options).

const unafrt_messages = {
	'no-array-fill-with-reference-type': 'Do not use a reference value as the fill value.'
}

fn (mut c Checker) lint_unicorn_no_array_fill_with_reference_type(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if !un_is_method_call(t, node,
			methods:           ['fill']
			minimum_arguments: 1
			optional_call:     false
			optional_member:   false
		) {
			continue
		}
		value := unarrays1_arguments(t, node)[0]
		if !c.unafrt_is_reference_fill_value(mut ctx, value) {
			continue
		}
		// isKnownNonArray on purpose: `TypedArray#fill()` coerces the value to a number, so every
		// slot gets a copy.
		if c.un_is_known_non_array(mut ctx, unarrays1_object(t, node)) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, value)
			message_id: 'no-array-fill-with-reference-type'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unafrt_is_regexp_construction ports isRegExpConstruction: `RegExp(…)` or `new RegExp(…)` of the
// global.
fn (mut c Checker) unafrt_is_regexp_construction(ctx &UnCtx, node int) bool {
	return un_is_call_or_new(ctx.t, node, names: ['RegExp'], optional: false)
		&& c.un_is_global_identifier(ctx, ctx.t.node(node, .callee) or { return false })
}

fn unafrt_has_stateful_flags(flags string) bool {
	return flags.contains_any('gy')
}

// unafrt_is_stateful_literal: a regular expression literal with the `g` or `y` flag.
fn unafrt_is_stateful_literal(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	regex := t.get(node, .regex)
	return regex is estree.RegexInfo && unafrt_has_stateful_flags(regex.flags)
}

// unafrt_is_stateful_construction ports isStatefulRegExpConstruction: the flags of the construction,
// or those of the pattern it copies when it is given none.
fn (mut c Checker) unafrt_is_stateful_construction(mut ctx UnCtx, from int) bool {
	t := ctx.t
	mut visited := map[int]bool{}
	mut node := from
	for {
		visited[node] = true
		arguments := unarrays1_arguments(t, node)
		pattern_argument := if arguments.len > 0 { arguments[0] } else { -1 }
		flags_argument := if arguments.len > 1 { arguments[1] } else { -1 }
		if un_is_type(t, pattern_argument, .spread_element)
			|| un_is_type(t, flags_argument, .spread_element) {
			return false
		}
		flags := un_unwrap_ts_expression(t, flags_argument)
		if flags >= 0
			&& !(t.typ(flags) == .unary_expression && unarrays1_operator(t, flags) == 'void') {
			result := c.un_static_value_for_control_flow(mut ctx, flags) or { return false }
			if result.value.kind != .undefined_ {
				return result.value.kind == .string_
					&& unafrt_has_stateful_flags(js_any_string_value(result.value) or { '' })
			}
		}
		// A copied RegExp inherits its pattern's flags when no flags are supplied.
		pattern := un_unwrap_ts_expression(t, pattern_argument)
		node = pattern
		if un_is_type(t, pattern, .identifier) {
			node = un_unwrap_ts_expression(t, c.un_const_initializer(ctx.root, t, pattern) or { -1 })
		}
		if node < 0 || node in visited || !c.unafrt_is_regexp_construction(ctx, node) {
			break
		}
	}
	return unafrt_is_stateful_literal(t, node)
}

// unafrt_is_reference_expression ports isReferenceExpression.
fn (mut c Checker) unafrt_is_reference_expression(mut ctx UnCtx, from int) bool {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) in [.object_expression, .array_expression, .class_expression] {
		return true
	}
	if c.unafrt_is_regexp_construction(ctx, node) {
		return c.unafrt_is_stateful_construction(mut ctx, node)
	}
	return t.typ(node) == .new_expression || unafrt_is_stateful_literal(t, node)
}

// unafrt_is_reference_fill_value ports isReferenceFillValue: such an expression, or a `const`
// initialized with one.
fn (mut c Checker) unafrt_is_reference_fill_value(mut ctx UnCtx, node int) bool {
	if c.unafrt_is_reference_expression(mut ctx, node) {
		return true
	}
	initializer := c.un_const_initializer(ctx.root, ctx.t, un_unwrap_ts_expression(ctx.t, node)) or {
		return false
	}
	return c.unafrt_is_reference_expression(mut ctx, initializer)
}
