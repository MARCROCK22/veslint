module rules

import time

// Port of the `no-ternary` rule of ESLint 10.17.0 (it has no options).

const ntrn_messages = {
	'noTernaryOperator': 'Ternary operator used.'
}

fn (mut c Checker) lint_no_ternary(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .conditional_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noTernaryOperator'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
