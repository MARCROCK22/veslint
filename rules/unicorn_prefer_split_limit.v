module rules

import estree
import time

// Port of the `unicorn/prefer-split-limit` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fixes.

const usplim_messages = {
	'prefer-split-limit': 'Prefer `String#split()` with a limit.'
}

// usplim_split_call ports getSplitCallWithoutLimit: `text.split(separator)`, -1 for anything else.
fn usplim_split_call(t &estree.EsTree, from int) int {
	node := if un_is_type(t, from, .chain_expression) {
		t.node(from, .expression) or { -1 }
	} else {
		from
	}
	if !un_is_method_call(t, node, methods: ['split'], arguments_length: 1) {
		return -1
	}
	separator := upsp_arguments(t, node)[0]
	return if (un_static_string_value(t, separator) or { '' }) != ''
		|| un_is_regex_literal(t, separator) {
		node
	} else {
		-1
	}
}

// usplim_index ports getNonNegativeIntegerValue: the static index, -1 for none.
fn (mut c Checker) usplim_index(mut ctx UnCtx, node int) i64 {
	value := c.un_static_value_if_no_side_effects(mut ctx, node) or { return -1 }
	return if un_is_safe_non_negative_integer(value.value) && value.value.number < 4294967294.0 {
		i64(value.value.number)
	} else {
		-1
	}
}

// usplim_access_problem is the problem of `split[index]` or `split.at(index)`.
fn (mut c Checker) usplim_access_problem(mut ctx UnCtx, node int, object int, index_node int) ?Finding {
	split_call := usplim_split_call(ctx.t, object)
	if split_call < 0 {
		return none
	}
	index := c.usplim_index(mut ctx, index_node)
	return if index < 0 { none } else { c.usplim_finding(ctx, node, split_call, index + 1) }
}

// usplim_finding ports createProblem.
fn (mut c Checker) usplim_finding(ctx &UnCtx, node int, split_call int, limit i64) Finding {
	finding := Finding{
		stmt:       c.es_tree_position(ctx.t, node)
		message_id: 'prefer-split-limit'
	}
	fix := c.un_append_argument(ctx.t, ctx.tokens, split_call, limit.str()) or { return finding }
	return c.unarrays2_with_fixes(finding, [fix])
}

// usplim_destructuring_problem ports getDestructuringProblem: `[a, b] = split`.
fn (mut c Checker) usplim_destructuring_problem(ctx &UnCtx, pattern int, value int) ?Finding {
	t := ctx.t
	if !un_is_type(t, pattern, .array_pattern) {
		return none
	}
	elements := upsp_elements(t, pattern)
	split_call := usplim_split_call(t, value)
	if elements.len == 0 || un_is_type(t, elements.last(), .rest_element) || split_call < 0 {
		return none
	}
	return c.usplim_finding(ctx, pattern, split_call, elements.len)
}

fn (mut c Checker) lint_unicorn_prefer_split_limit(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression {
				stats.checked++
				if (t.flag(node, .computed) or { false }) && !un_is_left_hand_side(t, node) {
					findings << c.usplim_access_problem(mut ctx, node, t.node(node, .object) or {
						-1
					}, t.node(node, .property) or { -1 }) or { continue }
				}
			}
			.call_expression {
				stats.checked++
				if un_is_method_call(t, node, methods: ['at'], arguments_length: 1) {
					findings << c.usplim_access_problem(mut ctx, node, unarrays2_object(t, node),
						upsp_arguments(t, node)[0]) or { continue }
				}
			}
			.variable_declarator {
				stats.checked++
				findings << c.usplim_destructuring_problem(ctx, t.node(node, .id) or { -1 }, t.node(node,
					.init) or { -1 }) or { continue }
			}
			.assignment_expression {
				stats.checked++
				if unc_is_value_not_usable(t, node) {
					findings << c.usplim_destructuring_problem(ctx, t.node(node, .left) or { -1 },
						t.node(node, .right) or { -1 }) or { continue }
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
