module rules

import estree
import time

// Port of the `react/no-object-type-as-default-prop` rule of eslint-plugin-react 7.37.5: the
// default of a destructured prop is not a value that is another one in each render.

const rnot_messages = {
	'forbiddenTypeDefaultParam': '{{propName}} has a/an {{forbiddenType}} as default prop. This could lead to potential infinite render loop in React. Use a variable reference instead of {{forbiddenType}}.'
}

// rnot_forbidden_type is what the value is called in the message, '' for an allowed one.
fn rnot_forbidden_type(t &estree.EsTree, value int) string {
	return match rea_typ(t, value) {
		.literal {
			if t.prop(value, .regex) != none { 'regex literal' } else { '' }
		}
		.call_expression {
			callee := rh_child(t, value, .callee)
			if rea_typ(t, callee) == .identifier && rh_name(t, callee) == 'Symbol' {
				'Symbol literal'
			} else {
				''
			}
		}
		.arrow_function_expression {
			'arrow function'
		}
		.function_expression {
			'function expression'
		}
		.object_expression {
			'object literal'
		}
		.array_expression {
			'array literal'
		}
		.class_expression {
			'class expression'
		}
		.new_expression {
			'construction expression'
		}
		.jsx_element {
			'JSX element'
		}
		else {
			''
		}
	}
}

fn (mut c Checker) lint_react_no_object_type_as_default_prop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for component in c.rea_components(root, abs_path, []) or { return [] } {
		stats.checked++
		params := t.list(component.node, .params) or { continue }
		if params.len == 0 || rea_typ(t, params[0]) != .object_pattern {
			continue
		}
		for prop in t.list(params[0], .properties) or { []int{} } {
			value := rh_child(t, prop, .value)
			if rea_typ(t, prop) != .property || !rh_is(t, value, .assignment_pattern) {
				continue
			}
			forbidden := rnot_forbidden_type(t, rh_child(t, value, .right))
			if forbidden != '' {
				findings << Finding{
					stmt:       c.es_tree_position(t, value)
					message_id: 'forbiddenTypeDefaultParam'
					data:       {
						'propName':      rea_name_or_undefined(t, rh_child(t, prop, .key))
						'forbiddenType': forbidden
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
