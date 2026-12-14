module rules

import json2
import time

// The default props are in alphabetical order: one rule with two names.

// Port of the `react/sort-default-props` rule of eslint-plugin-react 7.37.5.
const rsdp_messages = {
	'propsNotSorted': 'Default prop types declarations should be sorted alphabetically'
}

fn rsdp_check_options(options []json2.Any) ! {
	option_object(react_sort_default_props, options, ['ignoreCase'])!.bool_value('ignoreCase')!
}

fn (mut c Checker) lint_react_sort_default_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.rea_sort_default_props(react_sort_default_props, root, abs_path, mut stats)!
}

// Port of the `react/jsx-sort-default-props` rule of eslint-plugin-react 7.37.5, the old name.
const rjsd_messages = {
	'propsNotSorted': 'Default prop types declarations should be sorted alphabetically'
}

fn rjsd_check_options(options []json2.Any) ! {
	option_object(react_jsx_sort_default_props, options, ['ignoreCase'])!.bool_value('ignoreCase')!
}

fn (mut c Checker) lint_react_jsx_sort_default_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.rea_sort_default_props(react_jsx_sort_default_props, root, abs_path, mut stats)!
}

fn (mut c Checker) rea_sort_default_props(rule string, root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	ignore_case := option_object(rule, c.rule_options(rule), ['ignoreCase'])!.bool_value('ignoreCase')!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		typ := rea_typ(t, node)
		if step.leave || typ !in [.property_definition, .member_expression] {
			continue
		}
		stats.checked++
		if rea_property_name(t, node) !in ['defaultProps', 'getDefaultProps'] {
			continue
		}
		mut value := if typ == .member_expression {
			rh_child(t, t.nodes[node].parent, .right)
		} else {
			rh_child(t, node, .value)
		}
		if rea_typ(t, value) == .identifier {
			value = f.value_of_variable(value, rh_name(t, value))
		} else if rea_typ(t, value) != .object_expression {
			continue
		}
		declarations := t.list(value, .properties) or { continue }
		if declarations.len == 0 {
			continue
		}
		mut previous := declarations[0]
		for i, current in declarations {
			if rea_typ(t, current) == .spread_element {
				if i + 1 < declarations.len {
					previous = declarations[i + 1]
				}
				continue
			}
			mut a := f.text(rh_child(t, previous, .key))
			mut b := f.text(rh_child(t, current, .key))
			if ignore_case {
				a = vue_js_to_lower(a)
				b = vue_js_to_lower(b)
			}
			if utf16_less(b, a) {
				findings << Finding{
					stmt:       c.es_tree_position(t, current)
					message_id: 'propsNotSorted'
				}
			} else {
				previous = current
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
