module rules

import estree
import time

// Port of the `unicorn/no-boolean-sort-comparator` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unbsc_messages = {
	'no-boolean-sort-comparator':            'Do not return a boolean from a sort comparator.'
	'no-boolean-sort-comparator/suggestion': 'Replace with `{{replacement}}`.'
}

fn (mut c Checker) lint_unicorn_no_boolean_sort_comparator(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		arguments := unarrays1_arguments(t, node)
		callee := t.node(node, .callee) or { continue }
		if arguments.len == 0 || t.typ(callee) != .member_expression
			|| t.typ(arguments[0]) == .spread_element
			|| (c.un_property_name_in(t, callee) or { '' }) !in ['sort', 'toSorted'] {
			continue
		}
		comparator := arguments[0]
		function := un_unwrap_ts_expression(t, comparator)
		// Resolving the receiver type is expensive, so it runs last.
		if !c.unbsc_is_boolean_comparator(mut ctx, comparator, function)!
			|| c.un_is_known_non_indexed_collection(mut ctx, t.node(callee, .object) or { -1 }) {
			continue
		}
		mut suggestions := []Suggestion{}
		if comparator == function && unb_is_function(t, function) {
			if suggestion := c.unbsc_suggestion(ctx, function) {
				suggestions << suggestion
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, comparator)
			message_id:  'no-boolean-sort-comparator'
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unbsc_is_boolean_comparator is whether getComparatorProblem gives a problem: a function, or a
// reference to one, known to return a boolean.
fn (mut c Checker) unbsc_is_boolean_comparator(mut ctx UnCtx, comparator int, function int) !bool {
	t := ctx.t
	mut visited := map[int]bool{}
	if unb_is_function(t, function) {
		return c.unb_is_boolean_function(t, function, 0, mut ctx.types, mut visited)!
			|| c.unbsc_has_boolean_function_type_assertion(mut ctx, comparator)
	}
	return c.unb_is_boolean_function_reference(t, function, 0, mut ctx.types, mut visited)!
		|| c.unb_is_known_boolean_function_reference(t, function, mut ctx.types)
		|| c.unbsc_has_boolean_function_type_assertion(mut ctx, comparator)
}

// unbsc_has_boolean_function_type_assertion ports hasBooleanFunctionTypeAssertion.
fn (mut c Checker) unbsc_has_boolean_function_type_assertion(mut ctx UnCtx, from int) bool {
	t := ctx.t
	mut node := from
	for un_is_ts_expression_wrapper(t, node) {
		if unb_is_annotated_expression(t, node) {
			mut visited := map[int]bool{}
			if c.unb_is_boolean_function_type_annotation(t, t.node(node, .type_annotation) or { -1 }, mut
				ctx.types, mut visited)
			{
				return true
			}
		}
		node = t.node(node, .expression) or { return false }
	}
	return false
}

// unbsc_is_parameter_mirror ports isParameterMirror: the same path from each of the two parameters.
fn (mut c Checker) unbsc_is_parameter_mirror(t &estree.EsTree, left_node int, right_node int, first string, second string) bool {
	left := un_unwrap_ts_expression(t, left_node)
	right := un_unwrap_ts_expression(t, right_node)
	if un_is_type(t, left, .identifier) && un_is_type(t, right, .identifier) {
		left_name := unarrays1_name(t, left)
		right_name := unarrays1_name(t, right)
		return (left_name == first && right_name == second)
			|| (left_name == second && right_name == first)
	}
	if !un_is_type(t, left, .member_expression) || !un_is_type(t, right, .member_expression)
		|| !c.unarrays1_same_property(t, left, right) {
		return false
	}
	return c.unbsc_is_parameter_mirror(t, t.node(left, .object) or { -1 }, t.node(right, .object) or {
		-1
	}, first, second)
}

// unbsc_suggestion ports getSuggestion.
fn (mut c Checker) unbsc_suggestion(ctx &UnCtx, comparator int) ?Suggestion {
	t := ctx.t
	returned := un_function_return_expression(t, comparator)
	params := t.list(comparator, .params)?
	if returned < 0 || params.len != 2 || t.node(comparator, .type_parameters) != none
		|| t.node(comparator, .return_type) != none
		|| ctx.tokens.comments_inside(t.nodes[comparator].start, t.nodes[comparator].end).len > 0 {
		return none
	}
	for param in params {
		if t.typ(param) != .identifier || t.node(param, .type_annotation) != none
			|| unarrays1_flag(t, param, .optional) {
			return none
		}
	}
	first := unarrays1_name(t, params[0])
	second := unarrays1_name(t, params[1])
	comparison := un_unwrap_ts_expression(t, returned)
	operator := unarrays1_operator(t, comparison)
	if first == second || !un_is_type(t, comparison, .binary_expression)
		|| operator !in ['>', '>=', '<', '<='] {
		return none
	}
	left := t.node(comparison, .left)?
	right := t.node(comparison, .right)?
	if un_is_ts_expression_wrapper(t, left) || un_is_ts_expression_wrapper(t, right)
		|| !c.unbsc_is_parameter_mirror(t, left, right, first, second) {
		return none
	}
	minuend := if operator in ['>', '>='] { left } else { right }
	subtrahend := if operator in ['>', '>='] { right } else { left }
	replacement := '(${first}, ${second}) => ${c.un_text(t, minuend)} - ${c.un_text(t, subtrahend)}'
	return Suggestion{
		message_id: 'no-boolean-sort-comparator/suggestion'
		data:       {
			'replacement': replacement
		}
		fix:        fix_replace_range(t.nodes[comparator].start, t.nodes[comparator].end, replacement)
	}
}
