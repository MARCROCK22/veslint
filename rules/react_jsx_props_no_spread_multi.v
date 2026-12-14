module rules

import time

// Port of the `react/jsx-props-no-spread-multi` rule of eslint-plugin-react 7.37.5 (no options): an
// element does not spread the same variable twice.

const rjsm_messages = {
	'noMultiSpreading': 'Spreading the same expression multiple times is forbidden'
}

fn (mut c Checker) lint_react_jsx_props_no_spread_multi(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		mut seen := map[string]bool{}
		for attribute in jau_attributes(t, node) {
			argument := rh_child(t, attribute, .argument)
			if t.typ(attribute) != .jsx_spread_attribute || !rh_is(t, argument, .identifier) {
				continue
			}
			name := rh_name(t, argument)
			if name in seen {
				findings << Finding{
					stmt:       c.es_tree_position(t, attribute)
					message_id: 'noMultiSpreading'
				}
			}
			seen[name] = true
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
