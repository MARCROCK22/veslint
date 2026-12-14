module rules

import time

// Port of the `react/react-in-jsx-scope` rule of eslint-plugin-react 7.37.5 (no options): where there
// is JSX, the pragma (React) is in scope.

const rrjs_messages = {
	'notInScope': "'{{name}}' must be in scope when using JSX"
}

fn (mut c Checker) lint_react_react_in_jsx_scope(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.jsx_opening_element, .jsx_opening_fragment] {
			continue
		}
		stats.checked++
		if f.variable_named(node, f.pragma) >= 0 {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'notInScope'
			data:       {
				'name': f.pragma
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
