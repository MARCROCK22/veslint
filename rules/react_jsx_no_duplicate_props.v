module rules

import time

// Port of the `react/jsx-no-duplicate-props` rule of eslint-plugin-react 7.37.5: an element does not
// have a prop twice.

const rjdp_messages = {
	'noDuplicateProps': 'No duplicate props allowed'
}

fn (mut c Checker) lint_react_jsx_no_duplicate_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	ignore_case := rea_flag(rea_options(c.rule_options(react_jsx_no_duplicate_props)), 'ignoreCase',
		false)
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
			// The name of `a:b` is not a text.
			mut name := rh_name(t, rh_child(t, attribute, .name))
			if name == '' {
				continue
			}
			if ignore_case {
				name = vue_js_to_lower(name)
			}
			if name in seen {
				findings << Finding{
					stmt:       c.es_tree_position(t, attribute)
					message_id: 'noDuplicateProps'
				}
			}
			seen[name] = true
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
