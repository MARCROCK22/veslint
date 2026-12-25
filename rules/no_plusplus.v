module rules

import estree
import json2
import time

// Port of the `no-plusplus` rule of ESLint 10.17.0.

const npp_messages = {
	'unexpectedUnaryOp': "Unary operator '{{operator}}' used."
}

fn npp_options(options []json2.Any) !bool {
	o := option_object(no_plusplus, options, ['allowForLoopAfterthoughts'])!
	return o.bool_value('allowForLoopAfterthoughts')!
}

fn (mut c Checker) lint_no_plusplus(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow_afterthoughts := npp_options(c.rule_options(no_plusplus))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .update_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		if allow_afterthoughts && npp_is_for_loop_afterthought(t, node) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'unexpectedUnaryOp'
			data:       {
				'operator': t.string_of(node, .operator) or { '' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// npp_is_for_loop_afterthought ports isForLoopAfterthought: the node is the update of a `for`, or an
// operand of the sequences that are its update.
fn npp_is_for_loop_afterthought(t &estree.EsTree, from int) bool {
	mut node := from
	mut parent := t.nodes[node].parent
	for cmi_is_type(t, parent, .sequence_expression) {
		node = parent
		parent = t.nodes[node].parent
	}
	return cmi_is_type(t, parent, .for_statement) && t.node(parent, .update) or { -1 } == node
}
