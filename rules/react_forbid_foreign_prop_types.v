module rules

import estree
import json2
import time

// Port of the `react/forbid-foreign-prop-types` rule of eslint-plugin-react 7.37.5: the propTypes of
// another component are not read.

const rffp_messages = {
	'forbiddenPropType': 'Using propTypes from another component is not safe because they may be removed in production builds'
}

fn rffp_check_options(options []json2.Any) ! {
	rffp_allow_in_prop_types(options)!
}

fn rffp_allow_in_prop_types(options []json2.Any) !bool {
	o := option_object(react_forbid_foreign_prop_types, options, ['allowInPropTypes'])!
	return o.bool_value('allowInPropTypes')
}

// rffp_is_allowed is isAllowedAssignment: inside an assignment to `propTypes`, or a class property
// of that name.
fn rffp_is_allowed(t &estree.EsTree, node int) bool {
	mut assignment := -1
	mut property := -1
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		if assignment < 0 && rea_typ(t, parent) == .assignment_expression {
			assignment = parent
		}
		if property < 0 && rea_typ(t, parent) == .property_definition {
			property = parent
		}
		parent = t.nodes[parent].parent
	}
	return rh_name(t, rh_child(t, rh_child(t, assignment, .left), .property)) == 'propTypes'
		|| rh_name(t, rh_child(t, property, .key)) == 'propTypes'
}

fn (mut c Checker) lint_react_forbid_foreign_prop_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow_in_prop_types := rffp_allow_in_prop_types(c.rule_options(react_forbid_foreign_prop_types))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		mut reported := -1
		if rea_typ(t, node) == .member_expression {
			property := rh_child(t, node, .property)
			named := if rea_typ(t, property) == .identifier {
				!(t.flag(node, .computed) or { false }) && rh_name(t, property) == 'propTypes'
			} else {
				rea_typ(t, property) == .literal && rea_string_value(t, property) or { '' } == 'propTypes'
			}
			if named && !rea_is_assignment_left(t, node)
				&& !(allow_in_prop_types && rffp_is_allowed(t, node)) {
				reported = property
			}
		} else if rea_typ(t, node) == .object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				if rea_typ(t, property) == .property
					&& rh_name(t, rh_child(t, property, .key)) == 'propTypes' {
					reported = property
					break
				}
			}
		} else {
			continue
		}
		stats.checked++
		if reported >= 0 {
			findings << Finding{
				stmt:       c.es_tree_position(t, reported)
				message_id: 'forbiddenPropType'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
