module rules

import estree
import time

// Port of the `unicorn/no-optional-chaining-on-undeclared-variable` rule of eslint-plugin-unicorn 81.0.2
// (it has no options).

const unocu_messages = {
	'no-optional-chaining-on-undeclared-variable': 'Optional chaining on undeclared variable `{{name}}` throws a ReferenceError.'
}

fn (mut c Checker) lint_unicorn_no_optional_chaining_on_undeclared_variable(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut reported := map[int]bool{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .chain_expression {
			continue
		}
		stats.checked++
		identifier := unocu_leftmost_base(t, unocu_optional_base(t, unpromises_child(t, node,
			.expression)))
		if identifier < 0 || identifier in reported || !c.unocu_is_unresolved(root, t, identifier) {
			continue
		}
		reported[identifier] = true
		findings << Finding{
			stmt:       c.es_tree_position(t, identifier)
			message_id: 'no-optional-chaining-on-undeclared-variable'
			data:       {
				'name': unpromises_name(t, identifier)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unocu_optional_base ports getOptionalOperationBase: what the first `?.` of the chain is after, -1 for
// none.
fn unocu_optional_base(t &estree.EsTree, from int) int {
	node := un_unwrap_chain_and_ts_expression(t, from)
	if node < 0 || t.typ(node) !in [.member_expression, .call_expression] {
		return -1
	}
	next := unpromises_child(t, node, if t.typ(node) == .member_expression {
		estree.Key.object
	} else {
		estree.Key.callee
	})
	base := unocu_optional_base(t, next)
	return if base < 0 && unpromises_flag(t, node, .optional) { next } else { base }
}

// unocu_leftmost_base ports getLeftmostMemberBase: an identifier, or -1.
fn unocu_leftmost_base(t &estree.EsTree, from int) int {
	mut node := un_unwrap_chain_and_ts_expression(t, from)
	for un_is_type(t, node, .member_expression) {
		node = un_unwrap_chain_and_ts_expression(t, unpromises_child(t, node, .object))
	}
	return if un_is_type(t, node, .identifier) { node } else { -1 }
}

// unocu_is_unresolved ports isUnresolvedRuntimeVariable.
fn (mut c Checker) unocu_is_unresolved(root C.vt_node, t &estree.EsTree, node int) bool {
	tree := c.scope_tree(root)
	name := unpromises_name(t, node)
	mut scope := c.unb_scope_of(root, t, node)
	for scope >= 0 {
		if v := tree.set_get(scope, name) {
			if tree.variables[v].defs.len == 0 {
				return false
			}
			for def in tree.variables[v].defs {
				if !c.unc_is_type_only_definition(t, def) {
					return false
				}
			}
		}
		scope = tree.scopes[scope].upper
	}
	return true
}
