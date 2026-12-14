module rules

import time

// Port of the `react/no-is-mounted` rule of eslint-plugin-react 7.37.5: `this.isMounted()` is not called
// in a method.

const rnim_messages = {
	'noIsMounted': 'Do not use isMounted'
}

fn (mut c Checker) lint_react_no_is_mounted(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || rea_typ(t, step.node) != .call_expression {
			continue
		}
		stats.checked++
		callee := rh_child(t, step.node, .callee)
		if !rea_is_this_member(t, callee, 'isMounted') {
			continue
		}
		mut at := t.nodes[step.node].parent
		for at >= 0 && rea_typ(t, at) !in [.property, .method_definition] {
			at = t.nodes[at].parent
		}
		if at >= 0 {
			findings << Finding{
				stmt:       c.es_tree_position(t, callee)
				message_id: 'noIsMounted'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
