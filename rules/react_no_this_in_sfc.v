module rules

import time

// Port of the `react/no-this-in-sfc` rule of eslint-plugin-react 7.37.5: a function component does not
// use `this`.

const rnts_messages = {
	'noThisInSFC': 'Stateless functional components should not use `this`'
}

fn (mut c Checker) lint_react_no_this_in_sfc(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		if step.leave || rea_typ(t, node) != .member_expression
			|| !rh_is(t, rh_child(t, node, .object), .this_expression) {
			continue
		}
		stats.checked++
		component := d.get(d.parent_stateless_component(node)) or { continue }
		if !rh_is(t, t.nodes[component.node].parent, .property) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'noThisInSFC'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if d.failed { []Finding{} } else { findings }
}
