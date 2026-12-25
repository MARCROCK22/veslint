module rules

import estree
import time
import treesitter { node_end, node_start }

// Port of the `no-alert` rule of ESLint 10.17.0 (it has no options).

const noal_messages = {
	'unexpected': 'Unexpected {{name}}.'
}

const noal_prohibited = ['alert', 'confirm', 'prompt']

fn (mut c Checker) lint_no_alert(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave || t.typ(step.node) != .call_expression {
			continue
		}
		node := step.node
		callee := es_tree_skip_chain(t, t.node(node, .callee) or { continue })
		of_member := t.typ(callee) == .member_expression
		name := if of_member {
			es_tree_static_property_name(t, callee) or { continue }
		} else if t.typ(callee) == .identifier {
			t.string_of(callee, .name) or { continue }
		} else {
			continue
		}
		if name !in noal_prohibited {
			continue
		}
		stats.checked++
		tree := c.scope_tree(root)
		scope := c.unb_scope_of(root, t, node)
		prohibited := if of_member {
			noal_is_global_object(tree, scope, t, t.node(callee, .object) or { continue })
		} else {
			!noal_is_shadowed(tree, scope, t, callee)
		}
		if prohibited {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'unexpected'
				data:       {
					'name': name
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// noal_is_shadowed ports isShadowed: the only reference of the scope at the identifier resolves to a
// variable the code declares. The reference of a call in a decorator is of the scope around the
// class, where the scope of the call is the class: it is not found, as in ESLint.
fn noal_is_shadowed(tree &ScopeTree, scope int, t &estree.EsTree, node int) bool {
	mut found := -1
	for r in tree.scopes[scope].references {
		identifier := tree.references[r].identifier
		if node_start(identifier) == t.nodes[node].start
			&& node_end(identifier) == t.nodes[node].end {
			if found >= 0 {
				return false
			}
			found = r
		}
	}
	if found < 0 {
		return false
	}
	variable := tree.references[found].resolved
	return variable >= 0 && tree.variables[variable].defs.len > 0
}

// noal_is_global_object ports isGlobalThisReferenceOrGlobalWindow: `this` in the global scope, or
// `window` or `globalThis` when the code does not declare them.
fn noal_is_global_object(tree &ScopeTree, scope int, t &estree.EsTree, node int) bool {
	if t.typ(node) == .this_expression {
		return tree.scopes[scope].kind == .global
	}
	if t.typ(node) != .identifier {
		return false
	}
	name := t.string_of(node, .name) or { '' }
	if name == 'window' || (name == 'globalThis' && tree.find_variable(scope, 'globalThis', -1) >= 0) {
		return !noal_is_shadowed(tree, scope, t, node)
	}
	return false
}
