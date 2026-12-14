module rules

import time

// Port of the `react/no-redundant-should-component-update` rule of eslint-plugin-react 7.37.5: a class
// that extends `PureComponent` has no `shouldComponentUpdate`.

const rnrs_messages = {
	'noShouldCompUpdate': '{{component}} does not need shouldComponentUpdate when extending React.PureComponent.'
}

fn (mut c Checker) lint_react_no_redundant_should_component_update(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_class(t, node) {
			continue
		}
		stats.checked++
		if !f.is_pure_component(node)
			|| !rea_component_properties(t, node).any(rea_property_name(t, it) == 'shouldComponentUpdate') {
			continue
		}
		mut id := rh_child(t, node, .id)
		if id < 0 {
			id = rh_child(t, t.nodes[node].parent, .id)
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noShouldCompUpdate'
			data:       {
				'component': if id >= 0 { rea_name_or_undefined(t, id) } else { '' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
