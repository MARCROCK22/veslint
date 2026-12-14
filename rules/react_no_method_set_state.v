module rules

import json2
import time

// The three rules of makeNoMethodSetStateRule of eslint-plugin-react 7.37.5: `setState` is not called
// in a life cycle method.

// Port of the `react/no-did-mount-set-state` rule of eslint-plugin-react 7.37.5.
const rnds_messages = {
	'noSetState': 'Do not use setState in {{name}}'
}

fn rnds_check_options(options []json2.Any) ! {
	rea_method_set_state_options(react_no_did_mount_set_state, options)!
}

fn (mut c Checker) lint_react_no_did_mount_set_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.rea_method_set_state(react_no_did_mount_set_state, 'componentDidMount', root,
		abs_path, mut stats)!
}

// Port of the `react/no-did-update-set-state` rule of eslint-plugin-react 7.37.5.
const rndu_messages = {
	'noSetState': 'Do not use setState in {{name}}'
}

fn rndu_check_options(options []json2.Any) ! {
	rea_method_set_state_options(react_no_did_update_set_state, options)!
}

fn (mut c Checker) lint_react_no_did_update_set_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.rea_method_set_state(react_no_did_update_set_state, 'componentDidUpdate', root,
		abs_path, mut stats)!
}

// Port of the `react/no-will-update-set-state` rule of eslint-plugin-react 7.37.5.
const rnwu_messages = {
	'noSetState': 'Do not use setState in {{name}}'
}

fn rnwu_check_options(options []json2.Any) ! {
	rea_method_set_state_options(react_no_will_update_set_state, options)!
}

fn (mut c Checker) lint_react_no_will_update_set_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.rea_method_set_state(react_no_will_update_set_state, 'componentWillUpdate', root,
		abs_path, mut stats)!
}

fn rea_method_set_state_options(rule string, options []json2.Any) ! {
	if options.len > 0 && rea_json_string(options[0]) != 'disallow-in-func' {
		return error('the option of `${rule}` must be disallow-in-func')
	}
}

// rea_method_set_state reports the calls of `this.setState` in a method.
fn (mut c Checker) rea_method_set_state(rule string, method string, root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(rule)
	rea_method_set_state_options(rule, options)!
	in_functions := options.len > 0
	f := c.rea_file(root, abs_path) or { return [] }
	modern := f.version_at_least(16, 3, 0)
	// The call is no problem there since React 16.3: nothing is reported when the version is known.
	if method != 'componentWillUpdate' && modern && f.version != rea_latest_version {
		return []
	}
	mut method_names := [method]
	if method == 'componentWillUpdate' && modern {
		method_names << 'UNSAFE_${method}'
	}
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || rea_typ(t, step.node) != .call_expression {
			continue
		}
		stats.checked++
		callee := rh_child(t, step.node, .callee)
		if !rea_is_this_member(t, callee, 'setState') {
			continue
		}
		mut depth := 0
		mut at := t.nodes[step.node].parent
		for at >= 0 {
			typ := rea_typ(t, at)
			if rea_is_function_type(typ) {
				depth++
			}
			if typ in [.property, .method_definition, .property_definition]
				&& (in_functions || depth <= 1) {
				name := rh_name(t, rh_child(t, at, .key))
				if name in method_names {
					findings << Finding{
						stmt:       c.es_tree_position(t, callee)
						message_id: 'noSetState'
						data:       {
							'name': name
						}
					}
					break
				}
			}
			at = t.nodes[at].parent
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
