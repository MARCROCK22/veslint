module rules

import time
import treesitter { Ident }

// Port of the `react/iframe-missing-sandbox` rule of eslint-plugin-react 7.37.5 (no options): an iframe
// has a `sandbox` with valid values.

const rims_messages = {
	'attributeMissing':   'An iframe element is missing a sandbox attribute'
	'invalidValue':       'An iframe element defines a sandbox attribute with invalid value "{{ value }}"'
	'invalidCombination': 'An iframe element defines a sandbox attribute with both allow-scripts and allow-same-origin which is invalid'
}

const rims_allowed = ['', 'allow-downloads-without-user-activation', 'allow-downloads', 'allow-forms',
	'allow-modals', 'allow-orientation-lock', 'allow-pointer-lock', 'allow-popups',
	'allow-popups-to-escape-sandbox', 'allow-presentation', 'allow-same-origin', 'allow-scripts',
	'allow-storage-access-by-user-activation', 'allow-top-navigation',
	'allow-top-navigation-by-user-activation']

// rims_validate is validateSandboxAttribute, for the values that are texts.
fn rims_validate(stmt Ident, value string, mut findings []Finding) {
	if value == '' {
		return
	}
	values := value.split(' ').map(js_trim(it))
	for item in values {
		if item !in rims_allowed {
			findings << Finding{
				stmt:       stmt
				message_id: 'invalidValue'
				data:       {
					'value': item
				}
			}
		}
	}
	if 'allow-scripts' in values && 'allow-same-origin' in values {
		findings << Finding{
			stmt:       stmt
			message_id: 'invalidCombination'
		}
	}
}

fn (mut c Checker) lint_react_iframe_missing_sandbox(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut sandboxes := []int{} // the values, -1 for none
		if t.typ(node) == .jsx_opening_element {
			if rh_name(t, rh_child(t, node, .name)) != 'iframe' {
				continue
			}
			for attribute in jau_attributes(t, node) {
				if rh_name(t, rh_child(t, attribute, .name)) == 'sandbox' {
					sandboxes << rh_child(t, attribute, .value)
				}
			}
		} else if t.typ(node) == .call_expression {
			arguments := rea_arguments(t, node)
			if arguments.len == 0 || rea_string_value(t, arguments[0]) or { '' } != 'iframe'
				|| !f.is_create_element(node) {
				continue
			}
			if arguments.len > 1 {
				property := rea_find_property(t, arguments[1], 'sandbox')
				if property >= 0 {
					sandboxes << rh_child(t, property, .value)
				}
			}
		} else {
			continue
		}
		stats.checked++
		stmt := c.es_tree_position(t, node)
		for value in sandboxes {
			if rh_is(t, value, .literal) {
				rims_validate(stmt, rea_string_value(t, value) or { '' }, mut findings)
			}
		}
		if sandboxes.len == 0 {
			findings << Finding{
				stmt:       stmt
				message_id: 'attributeMissing'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
