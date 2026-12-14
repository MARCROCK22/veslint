module rules

import time

// Port of the `react/no-namespace` rule of eslint-plugin-react 7.37.5 (no options): an element has no
// namespace.

const rnns_messages = {
	'noNamespace': 'React component {{name}} must not be in a namespace, as React does not support them'
}

fn (mut c Checker) lint_react_no_namespace(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.jsx_opening_element, .call_expression] {
			continue
		}
		stats.checked++
		mut name := ''
		if t.typ(node) == .jsx_opening_element {
			name = jau_element_type(t, node)
		} else {
			arguments := rea_arguments(t, node)
			if arguments.len > 0 && t.typ(arguments[0]) == .literal && f.is_create_element(node) {
				name = rea_string_value(t, arguments[0]) or { '' }
			}
		}
		if !name.contains(':') {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noNamespace'
			data:       {
				'name': name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
