module rules

import estree
import time

// Port of the `react/jsx-props-no-multi-spaces` rule of eslint-plugin-react 7.37.5 (no options): one
// space between two props of a line, and no empty line between props.

const rjps_messages = {
	'noLineGap':    'Expected no line gap between “{{prop1}}” and “{{prop2}}”'
	'onlyOneSpace': 'Expected only one space between “{{prop1}}” and “{{prop2}}”'
}

// rjps_name is getPropName, of the name of the element or an attribute.
fn rjps_name(t &estree.EsTree, node int) string {
	return match t.typ(node) {
		.jsx_spread_attribute {
			rh_text(t, rh_child(t, node, .argument))
		}
		.jsx_identifier {
			rh_name(t, node)
		}
		.jsx_member_expression {
			'${rjps_name(t, rh_child(t, node, .object))}.${rh_name(t, rh_child(t, node, .property))}'
		}
		else {
			rea_attribute_name(t, node)
		}
	}
}

fn (mut c Checker) lint_react_jsx_props_no_multi_spaces(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		name := rh_child(t, node, .name)
		mut previous_name := rjps_name(t, name)
		mut previous_end := t.nodes[name].end
		mut previous_line := rea_end_line(t, name)
		type_arguments := rea_type_arguments(t, node)
		if type_arguments >= 0 {
			// The first prop follows the type arguments, in a copy of the element, which ends where the
			// element does.
			previous_name = rea_attribute_name(t, node)
			previous_end = t.nodes[type_arguments].end
			previous_line = rea_end_line(t, node)
		}
		for attribute in jau_attributes(t, node) {
			start := t.nodes[attribute].start
			end_line := rea_end_line(t, attribute)
			data := {
				'prop1': previous_name
				'prop2': rjps_name(t, attribute)
			}
			mut line := previous_line
			mut gap := false
			for comment in f.tokens.comments_before(start) {
				gap = gap || rea_line_of(t, comment.start) - line >= 2
				line = rea_line_of(t, comment.end)
			}
			if gap || rea_start_line(t, attribute) - line >= 2 {
				findings << Finding{
					stmt:       c.es_tree_position(t, attribute)
					message_id: 'noLineGap'
					data:       data
				}
			}
			if previous_line == end_line && t.src[previous_end..start] != ' ' {
				findings << Finding{
					stmt:       c.es_tree_position(t, attribute)
					message_id: 'onlyOneSpace'
					data:       data
					has_fix:    true
					fix:        Fix{
						start: previous_end
						end:   start
						text:  ' '
					}
				}
			}
			previous_name = data['prop2']
			previous_end = t.nodes[attribute].end
			previous_line = end_line
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
