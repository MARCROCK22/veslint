module rules

import json2
import time

// Port of the `react/require-default-props` rule of eslint-plugin-react 7.37.5: the props that are
// not required have a default.

const rrdp_messages = {
	'noDefaultWithRequired':      'propType "{{name}}" is required and should not have a defaultProps declaration.'
	'shouldHaveDefault':          'propType "{{name}}" is not required, but has no corresponding defaultProps declaration.'
	'noDefaultPropsWithFunction': 'Don’t use defaultProps with function components.'
	'shouldAssignObjectDefault':  'propType "{{name}}" is not required, but has no corresponding default argument value.'
	'destructureInSignature':     'Must destructure props in the function signature to initialize an optional prop.'
}

struct RrdpOptions {
	forbid_for_required bool
	classes             string
	functions           string
}

fn rrdp_check_options(options []json2.Any) ! {
	rrdp_options(options)!
}

fn rrdp_options(options []json2.Any) !RrdpOptions {
	o := option_object(react_require_default_props, options, [
		'forbidDefaultForRequired',
		'classes',
		'functions',
		'ignoreFunctionalComponents',
	])!
	functions := o.string_value('functions', ['defaultArguments', 'defaultProps', 'ignore'])!
	return RrdpOptions{
		forbid_for_required: o.bool_value('forbidDefaultForRequired')!
		classes:             o.string_value('classes', ['defaultProps', 'ignore'])!
		functions:           if o.bool_value('ignoreFunctionalComponents')! {
			'ignore'
		} else {
			functions
		}
	}
}

fn (mut c Checker) lint_react_require_default_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rrdp_options(c.rule_options(react_require_default_props))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for component in c.rea_components(root, abs_path, []) or { return [] } {
		stats.checked++
		is_function := rea_is_function_like(t, component.node)
		if (is_function && options.functions == 'ignore')
			|| (options.classes == 'ignore' && rea_is_class(t, component.node))
			|| component.unresolved_defaults || component.declared == unsafe { nil } {
			continue
		}
		declared := component.declared
		if !is_function || options.functions != 'defaultArguments' {
			for name in declared.names() {
				prop := declared.items[name] or { continue }
				has_default := name in rea_object_members || (component.defaults != unsafe { nil }
					&& name in component.defaults.nodes)
				if prop.node < 0
					|| (if prop.is_required {
						!options.forbid_for_required || !has_default
					} else {
						has_default
					}) {
					continue
				}
				findings << Finding{
					stmt:       c.es_tree_position(t, prop.node)
					message_id: if prop.is_required {
						'noDefaultWithRequired'
					} else {
						'shouldHaveDefault'
					}
					data:       {
						'name': name
					}
				}
			}
			continue
		}
		if component.defaults != unsafe { nil } {
			findings << Finding{
				stmt:       c.es_tree_position(t, component.node)
				message_id: 'noDefaultPropsWithFunction'
			}
		}
		params := t.list(component.node, .params) or { []int{} }
		if params.len == 0 {
			continue
		}
		if rea_typ(t, params[0]) == .identifier {
			if declared.values().any(!it.is_required) {
				findings << Finding{
					stmt:       c.es_tree_position(t, params[0])
					message_id: 'destructureInSignature'
				}
			}
		} else if rea_typ(t, params[0]) == .object_pattern {
			// The required props with a default, then those without one that are not required.
			for required in [true, false] {
				for property in t.list(params[0], .properties) or { []int{} } {
					name := rh_name(t, rh_child(t, property, .key))
					has_type := name != '' && (name in declared.items || name in rea_object_members)
					is_required := if prop := declared.items[name] {
						prop.is_required
					} else {
						false
					}
					has_default := rh_is(t, rh_child(t, property, .value), .assignment_pattern)
					if rea_typ(t, property) != .property || !has_type || is_required != required
						|| has_default != required {
						continue
					}
					findings << Finding{
						stmt:       c.es_tree_position(t, property)
						message_id: if required {
							'noDefaultWithRequired'
						} else {
							'shouldAssignObjectDefault'
						}
						data:       {
							'name': name
						}
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
