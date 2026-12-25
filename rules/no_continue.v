module rules

import time

// Port of the `no-continue` rule of ESLint 10.17.0 (it has no options).

const nocn_messages = {
	'unexpected': 'Unexpected use of continue statement.'
}

fn (mut c Checker) lint_no_continue(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if !step.leave && t.typ(step.node) == .continue_statement {
			stats.checked++
			findings << Finding{
				stmt:       c.es_tree_position(t, step.node)
				message_id: 'unexpected'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
