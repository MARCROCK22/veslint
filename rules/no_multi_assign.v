module rules

import estree
import json2
import time

// Port of the `no-multi-assign` rule of ESLint 10.17.0.

const nmas_messages = {
	'unexpectedChain': 'Unexpected chained assignment.'
}

fn nmas_options(options []json2.Any) !bool {
	o := option_object(no_multi_assign, options, ['ignoreNonDeclaration'])!
	return o.bool_value('ignoreNonDeclaration')!
}

fn (mut c Checker) lint_no_multi_assign(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	ignore_non_declaration := nmas_options(c.rule_options(no_multi_assign))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .assignment_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		if nmas_is_chained(t, node, ignore_non_declaration) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'unexpectedChain'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nmas_is_chained ports the selectors `VariableDeclarator > AssignmentExpression.init`,
// `PropertyDefinition > AssignmentExpression.value` and `AssignmentExpression > AssignmentExpression.right`.
fn nmas_is_chained(t &estree.EsTree, node int, ignore_non_declaration bool) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.variable_declarator {
			t.node(parent, .init) or { -1 } == node
		}
		.property_definition {
			t.node(parent, .value) or { -1 } == node
		}
		.assignment_expression {
			!ignore_non_declaration && t.node(parent, .right) or { -1 } == node
		}
		else {
			false
		}
	}
}
