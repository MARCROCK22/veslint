module rules

import estree
import time

// Port of the `unicorn/no-useless-recursion` rule of eslint-plugin-unicorn 81.0.2.

const unurec_messages = {
	'no-useless-recursion': 'Use a loop instead of this recursive function call.'
}

fn (mut c Checker) lint_unicorn_no_useless_recursion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .return_statement {
			continue
		}
		stats.checked++
		argument := t.node(node, .argument) or { continue }
		if t.typ(argument) != .call_expression || (t.flag(argument, .optional) or { false }) {
			continue
		}
		callee := t.node(argument, .callee) or { continue }
		if t.typ(callee) != .identifier {
			continue
		}
		function := unc_enclosing_function(t, node)
		if function < 0 || (t.flag(function, .generator) or { false }) {
			continue
		}
		id := t.node(function, .id) or { continue }
		if (t.string_of(callee, .name) or { '' }) != (t.string_of(id, .name) or { '' })
			|| unurec_is_inside_try(t, node, function)
			|| unurec_has_using_before(t, node, function)
			|| !c.unurec_is_self_reference(root, t, callee, id) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, callee)
			message_id: 'no-useless-recursion'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unurec_is_self_reference ports isSelfReference.
fn (mut c Checker) unurec_is_self_reference(root C.vt_node, t &estree.EsTree, callee int, id int) bool {
	v := c.unb_find_variable(root, t, callee)
	if v < 0 {
		return false
	}
	key := node_key(t.ts_node(id) or { return false })
	return c.scope_tree(root).variables[v].identifiers.any(node_key(it) == key)
}

// unurec_is_inside_try ports isInsideTryStatement.
fn unurec_is_inside_try(t &estree.EsTree, from int, function int) bool {
	for node := from; node >= 0 && node != function; node = t.nodes[node].parent {
		if t.typ(node) == .try_statement {
			return true
		}
	}
	return false
}

// unurec_has_using_before ports hasUsingDeclarationBefore: a `using` the recursive call would leave
// open.
fn unurec_has_using_before(t &estree.EsTree, from int, function int) bool {
	for node := from; node >= 0 && node != function; node = t.nodes[node].parent {
		if (t.typ(node) == .for_statement && unurec_is_using(t, node, .init))
			|| (t.typ(node) == .for_of_statement && unurec_is_using(t, node, .left)) {
			return true
		}
		block := unfunctions_parent(t, node, .block_statement)
		if block < 0 {
			continue
		}
		for statement in t.list(block, .body) or { []int{} } {
			if statement == node {
				break
			}
			if unc_is_using_declaration(t, statement) {
				return true
			}
		}
	}
	return false
}

fn unurec_is_using(t &estree.EsTree, node int, key estree.Key) bool {
	return unc_is_using_declaration(t, t.node(node, key) or { return false })
}
