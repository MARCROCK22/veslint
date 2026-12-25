module rules

import estree
import time

// Port of the `unicorn/no-array-sort-for-min-max` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unasmm_messages = {
	'no-array-sort-for-min-max/error':      'Use `Math.{{method}}()` instead of sorting to get the {{extreme}} value.'
	'no-array-sort-for-min-max/suggestion': 'Replace with `{{replacement}}`.'
}

// UnasmmSource is what getSortedSource gives: the array that is sorted, and how.
struct UnasmmSource {
	ascending bool
	node      int
}

fn (mut c Checker) lint_unicorn_no_array_sort_for_min_max(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		mut sorted := -1
		mut first := true
		match t.typ(node) {
			.member_expression {
				stats.checked++
				if !unarrays1_flag(t, node, .computed) || unarrays1_flag(t, node, .optional)
					|| !unb_is_number_literal_of(t, t.node(node, .property) or { continue }, 0) {
					continue
				}
				sorted = t.node(node, .object) or { continue }
			}
			.call_expression {
				stats.checked++
				if !un_is_method_call(t, node,
					methods:          ['at']
					arguments_length: 1
					optional_call:    false
					optional_member:  false
				) {
					continue
				}
				index := unarrays1_arguments(t, node)[0]
				if !unb_is_number_literal_of(t, index, 0) {
					if !unc_is_negative_one(t, index) {
						continue
					}
					first = false
				}
				sorted = unarrays1_object(t, node)
			}
			else {
				continue
			}
		}
		// isLoopLeftHandSide is one of the cases of isLeftHandSide.
		if un_is_left_hand_side(t, node) {
			continue
		}
		source := c.unasmm_sorted_source(mut ctx, sorted) or { continue }
		findings << c.unasmm_problem(ctx, node, source, first)
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// unasmm_sorts_ascending ports getSortDirection: `(a, b) => a - b` is ascending, `(a, b) => b - a`
// descending; none for another comparator.
fn (mut c Checker) unasmm_sorts_ascending(t &estree.EsTree, comparator int) ?bool {
	if !unb_is_function(t, comparator) || unarrays1_flag(t, comparator, .async)
		|| unarrays1_flag(t, comparator, .generator) {
		return none
	}
	params := t.list(comparator, .params) or { return none }
	if params.len != 2 || params.any(t.typ(it) != .identifier) {
		return none
	}
	body := un_unwrap_ts_expression(t, un_function_return_expression(t, comparator))
	if !un_is_type(t, body, .binary_expression) || unarrays1_operator(t, body) != '-'
		|| unarrays1_name(t, params[0]) == unarrays1_name(t, params[1]) {
		return none
	}
	left := t.node(body, .left)?
	right := t.node(body, .right)?
	if c.un_is_same_reference(t, left, params[0]) && c.un_is_same_reference(t, right, params[1]) {
		return true
	}
	if c.un_is_same_reference(t, left, params[1]) && c.un_is_same_reference(t, right, params[0]) {
		return false
	}
	return none
}

// unasmm_has_known_non_numeric_elements ports hasKnownNonNumericElements: a subtracting comparator can
// sort strings or other coercible values without converting the returned element.
fn (mut c Checker) unasmm_has_known_non_numeric_elements(mut ctx UnCtx, node int) bool {
	result := c.un_static_value_for_control_flow(mut ctx, node) or { return false }
	// `some` does not call back for a hole.
	return result.value.kind == .array_
		&& js_elements(result.value).any(it.kind !in [.number_, .hole_])
}

// unasmm_sorted_source ports getSortedSource.
fn (mut c Checker) unasmm_sorted_source(mut ctx UnCtx, node int) ?UnasmmSource {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['sort', 'toSorted']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	object := unarrays1_object(t, node)
	if un_has_optional_chain_element(t, object) {
		return none
	}
	comparator := unarrays1_arguments(t, node)[0]
	ascending := c.unasmm_sorts_ascending(t, comparator)?
	// Resolving the receiver type is expensive, so it runs last.
	if c.un_is_known_non_indexed_collection(mut ctx, object)
		|| c.unb_is_target(t, object, unb_bigint_typed_array_options(), mut ctx.types) {
		return none
	}
	for parameter in t.list(comparator, .params) or { []int{} } {
		if c.unb_is_known_non_target(t, parameter, unb_number_options(), mut ctx.types) {
			return none
		}
	}
	if c.unasmm_has_known_non_numeric_elements(mut ctx, object) {
		return none
	}
	return UnasmmSource{
		ascending: ascending
		node:      object
	}
}

// unasmm_problem ports createProblem.
fn (c &Checker) unasmm_problem(ctx &UnCtx, node int, source UnasmmSource, first bool) Finding {
	t := ctx.t
	method := if source.ascending == first { 'min' } else { 'max' }
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'no-array-sort-for-min-max/error'
		data:       {
			'method':  method
			'extreme': if method == 'min' { 'minimum' } else { 'maximum' }
		}
	}
	if t.typ(source.node) == .super || un_would_remove_comments(ctx.tokens, t.nodes[node].start,
		t.nodes[node].end, [un_range(t, source.node)]) {
		return finding
	}
	text := c.un_text(t, source.node)
	source_text := if unc_is_strong_precedence_node(t, source.node) { text } else { '(${text})' }
	replacement := 'Math.${method}(...${source_text})'
	fixed_text := if c.un_is_in_unparenthesized_new_callee(t, ctx.tokens, node) {
		'(${replacement})'
	} else {
		replacement
	}
	mut fixes := [fix_replace_range(t.nodes[node].start, t.nodes[node].end, fixed_text)]
	fixes << c.unb_fix_space_around_keyword(t, ctx.tokens, node)
	_, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'no-array-sort-for-min-max/suggestion'
				data:       {
					'replacement': replacement
				}
				fix:        fix
			},
		]
	}
}
