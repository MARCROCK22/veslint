module rules

import json2
import time

// Port of the `react/forbid-elements` rule of eslint-plugin-react 7.37.5: some elements are not used.

const rfel_messages = {
	'forbiddenElement':         '<{{element}}> is forbidden'
	'forbiddenElement_message': '<{{element}}> is forbidden, {{message}}'
}

fn (mut c Checker) lint_react_forbid_elements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	forbid := rea_options(c.rule_options(react_forbid_elements))['forbid'] or {
		json2.Any([]json2.Any{})
	}
	mut forbidden := map[string]string{} // the message of each element, '' for none
	for item in forbid.as_array() {
		if item is string {
			forbidden[item] = ''
		} else {
			entry := item.as_map()
			element := rea_json_string(entry['element'] or { json2.Any('') })
			forbidden[element] = rea_json_string(entry['message'] or { json2.Any('') })
		}
	}
	if forbidden.len == 0 {
		return []
	}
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
		mut reported := -1
		mut element := ''
		if t.typ(node) == .jsx_opening_element {
			reported = rh_child(t, node, .name)
			element = f.text(reported)
		} else {
			arguments := rea_arguments(t, node)
			if arguments.len == 0 || !f.is_create_element(node) {
				continue
			}
			reported = arguments[0]
			match t.typ(reported) {
				.identifier {
					element = rh_name(t, reported)
					if !((element[0] >= `A` && element[0] <= `Z`) || element[0] == `_`) {
						continue
					}
				}
				.literal {
					element = rea_value_or_null(t, reported)
					if element == '' || element[0] < `a` || element[0] > `z`
						|| element.contains('.') {
						continue
					}
				}
				.member_expression {
					element = f.text(reported)
				}
				else {
					continue
				}
			}
		}
		message := forbidden[element] or { continue }
		findings << Finding{
			stmt:       c.es_tree_position(t, reported)
			message_id: if message == '' { 'forbiddenElement' } else { 'forbiddenElement_message' }
			data:       {
				'element': element
				'message': message
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
