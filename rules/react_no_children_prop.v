module rules

import time

// Port of the `react/no-children-prop` rule of eslint-plugin-react 7.37.5: the children of an element
// are not a prop.

const rncp_messages = {
	'nestChildren':       'Do not pass children as props. Instead, nest children between the opening and closing tags.'
	'passChildrenAsArgs': 'Do not pass children as props. Instead, pass them as additional arguments to React.createElement.'
	'nestFunction':       'Do not nest a function between the opening and closing tags. Instead, pass it as a prop.'
	'passFunctionAsArgs': 'Do not pass a function as an additional argument to React.createElement. Instead, pass it as a prop.'
}

fn (mut c Checker) lint_react_no_children_prop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	functions := rea_flag(rea_options(c.rule_options(react_no_children_prop)), 'allowFunctions',
		false)
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut message_id := ''
		match t.typ(node) {
			.jsx_attribute {
				stats.checked++
				if rh_name(t, rh_child(t, node, .name)) != 'children' {
					continue
				}
				value := rh_child(t, node, .value)
				if functions && rh_is(t, value, .jsx_expression_container)
					&& rea_is_function_expression(t, rh_child(t, value, .expression)) {
					continue
				}
				message_id = 'nestChildren'
			}
			.call_expression {
				arguments := rea_arguments(t, node)
				if arguments.len < 2 || t.typ(arguments[1]) != .object_expression
					|| !f.is_create_element(node) {
					continue
				}
				stats.checked++
				children := rea_find_property(t, arguments[1], 'children')
				if children >= 0 {
					if functions && rea_is_function_expression(t, rh_child(t, children, .value)) {
						continue
					}
					message_id = 'passChildrenAsArgs'
				} else if functions && arguments.len == 3
					&& rea_is_function_expression(t, arguments[2]) {
					message_id = 'passFunctionAsArgs'
				}
			}
			.jsx_element {
				stats.checked++
				children := rea_children(t, node)
				if functions && children.len == 1
					&& t.typ(children[0]) == .jsx_expression_container
					&& rea_is_function_expression(t, rh_child(t, children[0], .expression)) {
					message_id = 'nestFunction'
				}
			}
			else {}
		}

		if message_id != '' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: message_id
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
