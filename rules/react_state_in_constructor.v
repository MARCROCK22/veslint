module rules

import json2
import time

// Port of the `react/state-in-constructor` rule of eslint-plugin-react 7.37.5: the state of a class
// starts in its constructor, or in a field.

const rsic_messages = {
	'stateInitConstructor': 'State initialization should be in a constructor'
	'stateInitClassProp':   'State initialization should be in a class property'
}

fn rsic_check_options(options []json2.Any) ! {
	if options.len > 0 && rea_json_string(options[0]) !in ['always', 'never'] {
		return error('the option of `${react_state_in_constructor}` must be one of: always, never')
	}
}

fn (mut c Checker) lint_react_state_in_constructor(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_state_in_constructor)
	rsic_check_options(options)!
	never := options.len > 0 && rea_json_string(options[0]) == 'never'
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave
			|| rea_typ(t, node) != (if never {
				.assignment_expression
			} else {
				.property_definition
			}) {
			continue
		}
		stats.checked++
		if never {
			if !rea_is_this_member(t, rh_child(t, node, .left), 'state') || !f.in_constructor(node) {
				continue
			}
		} else if rea_is_static_member(t, node) || rh_name(t, rh_child(t, node, .key)) != 'state' {
			continue
		}
		if f.parent_es6_component(node) >= 0 {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: if never { 'stateInitClassProp' } else { 'stateInitConstructor' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
