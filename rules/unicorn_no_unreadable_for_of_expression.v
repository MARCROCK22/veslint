module rules

import estree
import time

// Port of the `unicorn/no-unreadable-for-of-expression` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options). It reads types through the type checkers of utils/type-helpers.js, for the receiver of
// `.map()` and `.filter()`.

const unfoe_messages = {
	'no-unreadable-for-of-expression': 'Move the complex iterable expression out of the `{{loopKind}}` loop header.'
}

fn unfoe_is_simple_member(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .member_expression) && !(t.flag(node, .optional) or { false })
		&& !(t.flag(node, .computed) or { false })
		&& t.typ(t.node(node, .property) or { return false }) in [.identifier, .private_identifier]
		&& unfoe_is_simple_iterable(t, t.node(node, .object) or { return false })
}

// unfoe_is_simple_callee is a name or a simple member of a call without `?.`.
fn unfoe_is_simple_callee(t &estree.EsTree, call int) bool {
	callee := t.node(call, .callee) or { return false }
	return !(t.flag(call, .optional) or { false })
		&& (t.typ(callee) == .identifier || unfoe_is_simple_member(t, callee))
}

fn unfoe_is_simple_argument(t &estree.EsTree, from int) bool {
	if from < 0 {
		return false
	}
	node := unuita_unwrap(t, from)
	return t.typ(node) in [.identifier, .this_expression, .super, .literal, .template_literal]
		|| unfoe_is_simple_member(t, node) || (t.typ(node) == .call_expression
		&& upsp_arguments(t, node).len == 0 && unfoe_is_simple_callee(t, node))
}

fn unfoe_is_simple_call(t &estree.EsTree, node int) bool {
	if t.typ(node) != .call_expression || !unfoe_is_simple_callee(t, node) {
		return false
	}
	return upsp_arguments(t, node).all(unfoe_is_simple_argument(t, it) || (un_is_type(t, unuita_unwrap(t,
		it), .array_expression) && upsp_elements(t, unuita_unwrap(t, it)).all(unfoe_is_simple_argument(t,
		it))))
}

fn unfoe_is_simple_iterable(t &estree.EsTree, from int) bool {
	node := unuita_unwrap(t, from)
	return t.typ(node) in [.identifier, .this_expression, .super, .array_expression, .literal]
		|| un_static_string_value(t, node) != none || unfoe_is_simple_member(t, node)
		|| unfoe_is_simple_call(t, node)
}

fn (mut c Checker) lint_unicorn_no_unreadable_for_of_expression(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .for_of_statement {
			continue
		}
		stats.checked++
		iterable := t.node(node, .right) or { continue }
		right := unuita_unwrap(t, iterable)
		mut visited := map[int]bool{}
		if !c.unuita_is_lazy_iterator_helper_call(mut ctx, right, mut visited)
			&& (unfoe_is_simple_iterable(t, right)
				|| c.unarrays2_is_array_iteration_call(mut ctx, right)) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, iterable)
			message_id: 'no-unreadable-for-of-expression'
			data:       {
				'loopKind': if t.flag(node, .await_) or { false } {
					'for await…of'
				} else {
					'for…of'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
