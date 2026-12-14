module rules

import json2
import time

// Port of the `react/checked-requires-onchange-or-readonly` rule of eslint-plugin-react 7.37.5: an input
// that is `checked` has `onChange` or `readOnly`, and no `defaultChecked`.

const rcro_messages = {
	'missingProperty':           '`checked` should be used with either `onChange` or `readOnly`.'
	'exclusiveCheckedAttribute': 'Use either `checked` or `defaultChecked`, but not both.'
}

const rcro_option_names = ['ignoreMissingProperties', 'ignoreExclusiveCheckedAttribute']

fn rcro_check_options(options []json2.Any) ! {
	o := rcro_options(options)!
	for name in rcro_option_names {
		o.bool_value(name)!
	}
}

// rcro_options reads the options. The schema takes what is no object too, which says nothing.
fn rcro_options(options []json2.Any) !OptionObject {
	given := if options.len > 0 && options[0] is map[string]json2.Any {
		options
	} else {
		[]json2.Any{}
	}
	return option_object(react_checked_requires_onchange_or_readonly, given, rcro_option_names)!
}

fn (mut c Checker) lint_react_checked_requires_onchange_or_readonly(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	o := rcro_options(c.rule_options(react_checked_requires_onchange_or_readonly))!
	ignore_missing := o.bool_value('ignoreMissingProperties')!
	ignore_exclusive := o.bool_value('ignoreExclusiveCheckedAttribute')!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut attribute_names := []string{}
		typ := rea_typ(t, node)
		if typ == .jsx_opening_element {
			stats.checked++
			if jau_element_type(t, node) != 'input' {
				continue
			}
			attribute_names = (t.list(node, .attributes) or { []int{} }).map(rh_name(t, rh_child(t,
				it, .name)))
		} else if typ == .call_expression {
			stats.checked++
			arguments := t.list(node, .arguments) or { []int{} }
			if arguments.len < 2 || rea_typ(t, arguments[1]) != .object_expression
				|| rea_string_value(t, arguments[0]) or { '' } != 'input'
				|| !f.is_create_element(node) {
				continue
			}
			attribute_names = (t.list(arguments[1], .properties) or { []int{} }).map(rh_name(t, rh_child(t,
				it, .key)))
		}
		if 'checked' !in attribute_names {
			continue
		}
		if !ignore_exclusive && 'defaultChecked' in attribute_names {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'exclusiveCheckedAttribute'
			}
		}
		if !ignore_missing && 'onChange' !in attribute_names && 'readOnly' !in attribute_names {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'missingProperty'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
