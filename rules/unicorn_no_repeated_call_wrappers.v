module rules

import estree
import time

// Port of the `unicorn/no-repeated-call-wrappers` rule of eslint-plugin-unicorn 81.0.2.

const unrcw_messages = {
	'no-repeated-call-wrappers': 'Every call wraps the result of this function in `{{wrapper}}`. Consider returning the wrapped value directly.'
}

const unrcw_primitive_conversions = ['String', 'Number', 'Boolean', 'BigInt']

fn (mut c Checker) lint_unicorn_no_repeated_call_wrappers(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	for target in c.unfunctions_local_calls(root, t) {
		stats.checked++
		node := target.node
		if (t.flag(node, .async) or { false }) || (t.flag(node, .generator) or { false })
			|| target.calls.len < 2 {
			continue
		}
		wrappers := target.calls.map(unrcw_wrapper(t, it))
		if wrappers.any(it < 0) || target.calls.any(unrcw_is_descendant(t, it, node)) {
			continue
		}
		first := wrappers[0]
		name := unrcw_callee_name(t, first)
		variable := tree.find_variable(c.unb_scope_of(root, t, first), name, -1)
		type_arguments := c.unc_type_arguments_text(t, first)
		if tree.find_variable(c.unfunctions_scope(root, t, node), name, -1) != variable {
			continue
		}
		mut same := true
		for wrapper in wrappers {
			if t.typ(wrapper) != t.typ(first) || unrcw_callee_name(t, wrapper) != name
				|| tree.find_variable(c.unb_scope_of(root, t, wrapper), name, -1) != variable
				|| c.unc_type_arguments_text(t, wrapper) != type_arguments {
				same = false
				break
			}
		}
		if !same {
			continue
		}
		parent := t.nodes[unb_outermost_ts(t, node)].parent
		reported := t.node(node, .id) or {
			t.node(parent, .id) or { t.node(parent, .key) or { node } }
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, reported)
			message_id: 'no-repeated-call-wrappers'
			data:       {
				'wrapper': if t.typ(first) == .new_expression {
					'new ${name}()'
				} else {
					'${name}()'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn unrcw_callee_name(t &estree.EsTree, call int) string {
	return t.string_of(t.node(call, .callee) or { return '' }, .name) or { '' }
}

// unrcw_wrapper ports getWrapper: the `new Name(…)` or the conversion to a primitive whose only
// argument is the call, -1 for none.
fn unrcw_wrapper(t &estree.EsTree, call int) int {
	wrapper := t.nodes[call].parent
	callee := un_unwrap_ts_expression(t, t.node(call, .callee) or { return -1 })
	if t.typ(call) != .call_expression || (t.flag(call, .optional) or { false })
		|| (t.flag(callee, .optional) or { false })
		|| !unfunctions_is_call_or_new(t, wrapper) {
		return -1
	}
	if t.typ(wrapper) == .call_expression && ((t.flag(wrapper, .optional) or { false })
		|| unrcw_callee_name(t, wrapper) !in unrcw_primitive_conversions) {
		return -1
	}
	arguments := t.list(wrapper, .arguments) or { return -1 }
	return if un_is_type(t, t.node(wrapper, .callee) or { -1 }, .identifier) && arguments == [call] {
		wrapper
	} else {
		-1
	}
}

fn unrcw_is_descendant(t &estree.EsTree, node int, ancestor int) bool {
	for current := t.nodes[node].parent; current >= 0; current = t.nodes[current].parent {
		if current == ancestor {
			return true
		}
	}
	return false
}
