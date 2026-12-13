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
	o := option_object(react_checked_requires_onchange_or_readonly, options, rcro_option_names)!
	for name in rcro_option_names {
		o.bool_value(name)!
	}
}

fn (mut c Checker) lint_react_checked_requires_onchange_or_readonly(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	o := option_object(react_checked_requires_onchange_or_readonly, c.rule_options(react_checked_requires_onchange_or_readonly),
		rcro_option_names)!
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
		mut names := []string{}
		typ := rea_typ(t, node)
		if typ == .jsx_opening_element {
			stats.checked++
			if jau_element_type(t, node) != 'input' {
				continue
			}
			names = (t.list(node, .attributes) or { []int{} }).map(rh_name(t, rh_child(t,
				it, .name)))
		} else if typ == .call_expression {
			stats.checked++
			arguments := t.list(node, .arguments) or { []int{} }
			if arguments.len < 2 || rea_typ(t, arguments[1]) != .object_expression
				|| rea_string_value(t, arguments[0]) or { '' } != 'input'
				|| !f.is_create_element(node) {
				continue
			}
			names = (t.list(arguments[1], .properties) or { []int{} }).map(rh_name(t, rh_child(t,
				it, .key)))
		}
		if 'checked' !in names {
			continue
		}
		if !ignore_exclusive && 'defaultChecked' in names {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'exclusiveCheckedAttribute'
			}
		}
		if !ignore_missing && 'onChange' !in names && 'readOnly' !in names {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'missingProperty'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
