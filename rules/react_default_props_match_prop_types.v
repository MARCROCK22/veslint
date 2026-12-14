module rules

import json2
import time

// Port of the `react/default-props-match-prop-types` rule of eslint-plugin-react 7.37.5: each
// default prop has a propType that is not required.

const rdpm_messages = {
	'requiredHasDefault': 'defaultProp "{{name}}" defined for isRequired propType.'
	'defaultHasNoType':   'defaultProp "{{name}}" has no corresponding propTypes declaration.'
}

fn rdpm_check_options(options []json2.Any) ! {
	rdpm_allow_required(options)!
}

fn rdpm_allow_required(options []json2.Any) !bool {
	o := option_object(react_default_props_match_prop_types, options, ['allowRequiredDefaults'])!
	return o.bool_value('allowRequiredDefaults')
}

fn (mut c Checker) lint_react_default_props_match_prop_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow_required := rdpm_allow_required(c.rule_options(react_default_props_match_prop_types))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for component in c.rea_components(root, abs_path, []) or { return [] } {
		stats.checked++
		if component.defaults == unsafe { nil } || component.unresolved_defaults
			|| component.declared == unsafe { nil } || component.declared.items.len == 0 {
			continue
		}
		for name in rea_object_keys(component.defaults.nodes.keys()) {
			prop := component.declared.items[name] or { unsafe { nil } }
			if prop == unsafe { nil } {
				if name in rea_object_members {
					continue
				}
			} else if allow_required || !prop.is_required {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, component.defaults.nodes[name])
				message_id: if prop == unsafe { nil } {
					'defaultHasNoType'
				} else {
					'requiredHasDefault'
				}
				data:       {
					'name': name
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
