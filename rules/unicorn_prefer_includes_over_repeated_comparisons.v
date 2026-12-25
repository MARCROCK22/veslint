module rules

import estree
import math
import time
import x.json2

// Port of the `unicorn/prefer-includes-over-repeated-comparisons` rule of eslint-plugin-unicorn 81.0.2,
// with its option (`minimumComparisons`). It reads types: a check that narrows a union is left, and
// `==` is only reported between two strings or two numbers.

const uincrep_messages = {
	'prefer-includes-over-repeated-comparisons': 'Use `.includes()` instead of repeated equality checks.'
}

// uincrep_options reads the option of the rule: how many comparisons are too many.
fn uincrep_options(options []json2.Any) !int {
	o := option_object(unicorn_prefer_includes_over_repeated_comparisons, options, [
		'minimumComparisons',
	])!
	value := o.values['minimumComparisons'] or { return 3 }
	number := match value {
		int, i64, u64, f64 { value.f64() }
		else { -1.0 }
	}
	if number < 2 || number != math.trunc(number) {
		return error('option `minimumComparisons` of `${o.rule}` must be an integer of 2 or more')
	}
	return int(number)
}

// uincrep_type_name ports getPrimitiveTypeName: 'string' or 'number', '' for any other type.
fn (mut c Checker) uincrep_type_name(ctx &UnCtx, node int) string {
	typ := c.un_ts_type(ctx, node) or { return '' }
	constrained := c.constrained(typ) or { return '' }
	string_type := c.intrinsic('getStringType') or { return '' }
	number_type := c.intrinsic('getNumberType') or { return '' }
	is_string := c.assignable(constrained.id, string_type.id) or { return '' }
	is_number := c.assignable(constrained.id, number_type.id) or { return '' }
	if is_string == is_number {
		return ''
	}
	return if is_string { 'string' } else { 'number' }
}

// uincrep_shared_reference ports getSharedReference: the only reference that every comparison has, -1
// for none.
fn (mut c Checker) uincrep_shared_reference(t &estree.EsTree, comparisons []int) int {
	mut candidates := []int{}
	for side in [t.node(comparisons[0], .left) or { -1 }, t.node(comparisons[0], .right) or { -1 }] {
		if side >= 0 && unarrays2_is_reference(t, side)
			&& !un_is_undefined(t, un_unwrap_ts_expression(t, side)) {
			candidates << side
		}
	}
	for comparison in comparisons[1..] {
		left := t.node(comparison, .left) or { return -1 }
		right := t.node(comparison, .right) or { return -1 }
		candidates = candidates.filter(c.un_is_same_reference(t, it, left)
			|| c.un_is_same_reference(t, it, right))
		if candidates.len == 0 {
			return -1
		}
	}
	return if candidates.len == 1 { candidates[0] } else { -1 }
}

fn (mut c Checker) uincrep_is_nan(mut ctx UnCtx, node int) bool {
	value := c.un_static_value_if_no_side_effects(mut ctx, un_unwrap_ts_expression(ctx.t, node)) or {
		return false
	}
	return value.value.kind == .number_ && math.is_nan(value.value.number)
}

fn (mut c Checker) uincrep_is_problem(mut ctx UnCtx, node int, minimum int) bool {
	t := ctx.t
	operator := t.string_of(node, .operator) or { '' }
	if operator !in ['||', '&&'] || !unc_is_outermost_logical(t, node) {
		return false
	}
	comparisons := unc_logical_equality_comparisons(t, node, operator, if operator == '||' {
		['===', '==']
	} else {
		['!==', '!=']
	})
	if comparisons.len < minimum {
		return false
	}
	mut operands := []int{}
	for comparison in comparisons {
		operands << t.node(comparison, .left) or { return false }
		operands << t.node(comparison, .right) or { return false }
	}
	if operands.any(unuu_contains_optional_chain(t, it) || un_has_side_effect(t, it)) {
		return false
	}
	shared := c.uincrep_shared_reference(t, comparisons)
	if shared < 0 || c.uincrep_is_nan(mut ctx, shared) {
		return false
	}
	for i in 0 .. comparisons.len {
		// getComparedValue
		is_left := c.un_is_same_reference(t, operands[2 * i], shared)
		if is_left == c.un_is_same_reference(t, operands[2 * i + 1], shared) {
			return false
		}
		if c.uincrep_is_nan(mut ctx, if is_left { operands[2 * i + 1] } else { operands[2 * i] }) {
			return false
		}
	}
	// Equality checks can narrow unions, and `.includes()` cannot.
	if typ := c.un_ts_type(ctx, un_unwrap_ts_expression(t, shared)) {
		if constrained := c.constrained(typ) {
			if constrained.flags & type_flag_union != 0 {
				return false
			}
		}
	}
	if comparisons.any((t.string_of(it, .operator) or { '' }) in ['==', '!=']) {
		name := c.uincrep_type_name(ctx, shared)
		if name == '' || operands.any(c.uincrep_type_name(ctx, it) != name) {
			return false
		}
	}
	return true
}

fn (mut c Checker) lint_unicorn_prefer_includes_over_repeated_comparisons(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	minimum := uincrep_options(c.rule_options(unicorn_prefer_includes_over_repeated_comparisons))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .logical_expression {
			continue
		}
		stats.checked++
		if c.uincrep_is_problem(mut ctx, node, minimum) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'prefer-includes-over-repeated-comparisons'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
