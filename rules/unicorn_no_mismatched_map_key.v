module rules

import estree
import time

// Port of the `unicorn/no-mismatched-map-key` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unmismap_messages = {
	'no-mismatched-map-key': 'Do not check a Map key before accessing a different key.'
}

const unmismap_skipped_types = [estree.NodeType.arrow_function_expression, .class_declaration,
	.class_expression, .function_declaration, .function_expression]

fn (mut c Checker) lint_unicorn_no_mismatched_map_key(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	map_options := unc_map_options()
	mut reported := map[int]bool{}
	for node in 0 .. t.nodes.len {
		// In `map.has(a) && map.get(b)` the access is the other operand.
		test := match t.typ(node) {
			.logical_expression { t.node(node, .left) or { continue } }
			.conditional_expression, .if_statement, .while_statement { unmismap_guard_test(t, node) }
			else { continue }
		}
		stats.checked++
		has_call := unmismap_map_has_call(t, test)
		if has_call < 0 {
			continue
		}
		receiver := unmismap_receiver(t, has_call)
		// A receiver that is provably not a `Map` (a custom `has`/`get` cache).
		if receiver < 0 || c.unb_is_known_non_target(t, receiver, map_options, mut ctx.types) {
			continue
		}
		for branch in unmismap_branch_nodes(t, node) {
			mut guarded := []int{}
			c.unmismap_guarded_nodes(ctx, branch, receiver, mut guarded)
			// Receiver writes are looked for before any access counts as reported.
			if guarded.any(c.unmismap_is_receiver_write(ctx, it, receiver)) {
				continue
			}
			for descendant in guarded {
				key := c.unmismap_mismatched_key(mut ctx, descendant, has_call, receiver, reported)
				if key < 0 {
					continue
				}
				reported[key] = true
				findings << Finding{
					stmt:       c.es_tree_position(t, key)
					message_id: 'no-mismatched-map-key'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unmismap_receiver is `unwrapTypeScriptExpression(call).callee.object`.
fn unmismap_receiver(t &estree.EsTree, call int) int {
	callee := t.node(call, .callee) or { return -1 }
	return t.node(callee, .object) or { -1 }
}

// unmismap_is_has_call ports isMapHasCall.
fn unmismap_is_has_call(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, unb_unwrap_ts(t, node),
		methods:          ['has']
		arguments_length: 1
		computed:         false
		optional_call:    false
		optional_member:  false
	)
}

// unmismap_map_has_call ports getMapHasCall: the call of `map.has(key)` or `!map.has(key)`, -1 for none.
fn unmismap_map_has_call(t &estree.EsTree, from int) int {
	node := unb_unwrap_ts(t, from)
	if unmismap_is_has_call(t, node) {
		return node
	}
	if t.typ(node) == .unary_expression && (t.string_of(node, .operator) or { '' }) == '!' {
		argument := t.node(node, .argument) or { return -1 }
		if unmismap_is_has_call(t, argument) {
			return unb_unwrap_ts(t, argument)
		}
	}
	return -1
}

// unmismap_guard_test ports getGuardTest: in `if (condition && map.has(key))` the guard is the last
// `&&` operand.
fn unmismap_guard_test(t &estree.EsTree, node int) int {
	mut test := t.node(node, .test) or { return -1 }
	for t.typ(test) == .logical_expression && (t.string_of(test, .operator) or { '' }) == '&&' {
		test = t.node(test, .right) or { break }
	}
	return test
}

// unmismap_branch_nodes ports getBranchNodes: what the test guards.
fn unmismap_branch_nodes(t &estree.EsTree, node int) []int {
	mut out := []int{}
	match t.typ(node) {
		.conditional_expression {
			out << t.node(node, .consequent) or { -1 }
			out << t.node(node, .alternate) or { -1 }
		}
		.logical_expression {
			out << t.node(node, .right) or { -1 }
		}
		.while_statement {
			out << un_single_statement(t, t.node(node, .body) or { -1 })
		}
		else {
			out << un_single_statement(t, t.node(node, .consequent) or { -1 })
			alternate := t.node(node, .alternate) or { -1 }
			if !un_is_type(t, alternate, .if_statement) {
				out << un_single_statement(t, alternate)
			}
		}
	}
	return out.filter(it >= 0)
}

// unmismap_root_identifier ports getRootIdentifier: -1 for none.
fn unmismap_root_identifier(t &estree.EsTree, from int) int {
	node := unb_unwrap_ts(t, from)
	return match t.typ(node) {
		.identifier { node }
		.member_expression { unmismap_root_identifier(t, t.node(node, .object) or { return -1 }) }
		else { -1 }
	}
}

// unmismap_pattern_has_binding ports patternContainsSameBinding.
fn (mut c Checker) unmismap_pattern_has_binding(ctx &UnCtx, node int, map_root int) bool {
	t := ctx.t
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.identifier {
			return c.unc_is_same_binding(ctx.root, t, node, map_root)
		}
		.array_pattern {
			elements := t.list(node, .elements) or { return false }
			return elements.any(c.unmismap_pattern_has_binding(ctx, it, map_root))
		}
		.object_pattern {
			for property in t.list(node, .properties) or { return false } {
				value := if t.typ(property) == .rest_element {
					t.node(property, .argument) or { -1 }
				} else {
					t.node(property, .value) or { -1 }
				}
				if c.unmismap_pattern_has_binding(ctx, value, map_root) {
					return true
				}
			}
			return false
		}
		.assignment_pattern {
			return c.unmismap_pattern_has_binding(ctx, t.node(node, .left) or { -1 }, map_root)
		}
		.rest_element {
			return c.unmismap_pattern_has_binding(ctx, t.node(node, .argument) or { -1 }, map_root)
		}
		else {
			return false
		}
	}
}

// unmismap_has_call ports hasCallExpression.
fn unmismap_has_call(t &estree.EsTree, from int) bool {
	node := unb_unwrap_ts(t, from)
	return t.typ(node) == .call_expression || (t.typ(node) !in unmismap_skipped_types
		&& t.children(node).any(unmismap_has_call(t, it)))
}

// unmismap_comparable_value ports getComparableStaticValue.
fn (mut c Checker) unmismap_comparable_value(mut ctx UnCtx, node int) ?JsAny {
	result := c.un_static_value_if_no_side_effects(mut ctx, unb_unwrap_ts(ctx.t, node))?
	return if uncollections_is_comparable_static_value(result.value) { result.value } else { none }
}

// unmismap_is_reference ports isReference of utils/comparison.js.
fn unmismap_is_reference(t &estree.EsTree, node int) bool {
	return t.typ(unb_unwrap_ts(t, node)) in [.identifier, .member_expression, .super, .this_expression]
}

// unmismap_are_different_keys ports areDifferentKeys.
fn (mut c Checker) unmismap_are_different_keys(mut ctx UnCtx, left int, right int) bool {
	t := ctx.t
	if unmismap_has_call(t, left) || unmismap_has_call(t, right) {
		return false
	}
	if left_value := c.unmismap_comparable_value(mut ctx, left) {
		if right_value := c.unmismap_comparable_value(mut ctx, right) {
			return !uncollections_same_value_zero(left_value, right_value)
		}
	}
	return unmismap_is_reference(t, left) && unmismap_is_reference(t, right)
		&& !c.unmismap_is_same_reference(ctx, left, right)
}

// unmismap_is_same_reference ports isSameReferenceBinding (and isSameMapReceiver).
fn (mut c Checker) unmismap_is_same_reference(ctx &UnCtx, left int, right int) bool {
	t := ctx.t
	if !c.unb_is_same_reference(t, left, right) {
		return false
	}
	left_root := unmismap_root_identifier(t, left)
	right_root := unmismap_root_identifier(t, right)
	return left_root < 0 || right_root < 0
		|| c.unc_is_same_binding(ctx.root, t, left_root, right_root)
}

// unmismap_mismatched_key ports getMapAccessProblem: the key of `map.get(key)` or `map.set(key, …)`
// when it is not the checked one, -1 for none.
fn (mut c Checker) unmismap_mismatched_key(mut ctx UnCtx, from int, has_call int, receiver int, reported map[int]bool) int {
	t := ctx.t
	node := unb_unwrap_ts(t, from)
	if !un_is_method_call(t, node,
		methods:           ['get', 'set']
		minimum_arguments: 1
		computed:          false
		optional_call:     false
		optional_member:   false
	) {
		return -1
	}
	arguments := t.list(node, .arguments) or { return -1 }
	if arguments.any(t.typ(it) == .spread_element)
		|| !c.unmismap_is_same_reference(ctx, receiver, unmismap_receiver(t, node)) {
		return -1
	}
	has_key := (t.list(has_call, .arguments) or { return -1 })[0]
	access_key := arguments[0]
	if reported[access_key] || !c.unmismap_are_different_keys(mut ctx, has_key, access_key) {
		return -1
	}
	return access_key
}

// unmismap_is_receiver_write ports isMapReceiverWrite: the node gives the receiver of the check, or
// the variable it starts with, another value.
fn (mut c Checker) unmismap_is_receiver_write(ctx &UnCtx, node int, receiver int) bool {
	t := ctx.t
	map_root := unmismap_root_identifier(t, receiver)
	mut target := -1
	match t.typ(node) {
		.variable_declaration {
			if map_root < 0 {
				return false
			}
			for declaration in t.list(node, .declarations) or { return false } {
				if t.node(declaration, .init) != none
					&& c.unmismap_pattern_has_binding(ctx, t.node(declaration, .id) or { -1 }, map_root) {
					return true
				}
			}
			return false
		}
		.assignment_expression {
			target = t.node(node, .left) or { return false }
		}
		.update_expression {
			target = t.node(node, .argument) or { return false }
		}
		.for_in_statement, .for_of_statement {
			target = t.node(node, .left) or { return false }
			if t.typ(target) == .variable_declaration {
				return false
			}
		}
		else {
			return false
		}
	}
	left := unb_unwrap_ts(t, target)
	return c.unmismap_is_same_reference(ctx, receiver, left)
		|| (map_root >= 0 && c.unmismap_pattern_has_binding(ctx, left, map_root))
}

// unmismap_has_same_has_call ports hasSameMapHasCall: a check of the same receiver is in the node.
fn (mut c Checker) unmismap_has_same_has_call(ctx &UnCtx, node int, receiver int) bool {
	t := ctx.t
	nested := unmismap_map_has_call(t, node)
	if nested >= 0 && c.unmismap_is_same_reference(ctx, receiver, unmismap_receiver(t, nested)) {
		return true
	}
	return t.typ(node) !in unmismap_skipped_types
		&& t.children(node).any(c.unmismap_has_same_has_call(ctx, it, receiver))
}

// unmismap_guarded_nodes ports getGuardedNodes: the nodes of the branch, without functions, classes
// and what a nested check of the same receiver guards.
fn (mut c Checker) unmismap_guarded_nodes(ctx &UnCtx, node int, receiver int, mut out []int) {
	t := ctx.t
	if t.typ(node) in unmismap_skipped_types {
		return
	}
	// isNestedMapHasGuard
	if t.typ(node) in [.if_statement, .conditional_expression]
		&& c.unmismap_has_same_has_call(ctx, t.node(node, .test) or { return }, receiver) {
		return
	}
	out << node
	for child in t.children(node) {
		c.unmismap_guarded_nodes(ctx, child, receiver, mut out)
	}
}
