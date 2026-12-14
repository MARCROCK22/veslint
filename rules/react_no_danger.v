module rules

import time

// Port of the `react/no-danger` rule of eslint-plugin-react 7.37.5: an element of the DOM, or a
// component of the option, has no `dangerouslySetInnerHTML`.

const rndg_messages = {
	'dangerousProp': "Dangerous property '{{name}}' found"
}

fn (mut c Checker) lint_react_no_danger(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_no_danger, c.rule_options(react_no_danger))
	patterns := rea_globs(options.string_list('customComponentNames')!) or { []ReaGlob{} }
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		element := t.nodes[node].parent
		name := rh_child(t, element, .name)
		if t.typ(name) == .jsx_namespaced_name && patterns.any(!it.comment) {
			// minimatch throws with a name that is a node.
			return []
		}
		if rh_name(t, rh_child(t, node, .name)) != 'dangerouslySetInnerHTML' {
			continue
		}
		text := if t.typ(name) == .jsx_member_expression {
			'${rea_name_or_undefined(t, rh_child(t, name, .object))}.${rh_name(t, rh_child(t, name, .property))}'
		} else {
			rh_name(t, name)
		}
		if !patterns.any(it.matches(text)) && !rea_is_dom_component(t, element) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'dangerousProp'
			data:       {
				'name': 'dangerouslySetInnerHTML'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
