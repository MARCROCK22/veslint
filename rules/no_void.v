module rules

import json2
import time

// Port of the `no-void` rule of ESLint 10.17.0.

const nvoid_messages = {
	'noVoid': "Expected 'undefined' and instead saw 'void'."
}

fn nvoid_options(options []json2.Any) !bool {
	o := option_object(no_void, options, ['allowAsStatement'])!
	return o.bool_value('allowAsStatement')!
}

fn (mut c Checker) lint_no_void(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow_as_statement := nvoid_options(c.rule_options(no_void))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .unary_expression || !t.visits(node)
			|| (t.string_of(node, .operator) or { '' }) != 'void' {
			continue
		}
		stats.checked++
		if allow_as_statement && cmi_is_type(t, t.nodes[node].parent, .expression_statement) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noVoid'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
