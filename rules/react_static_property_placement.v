module rules

import estree
import json2
import time

// Port of the `react/static-property-placement` rule of eslint-plugin-react 7.37.5: where the static
// properties of a class component are declared.

const rspp_messages = {
	'notStaticClassProp':  "'{{name}}' should be declared as a static class property."
	'notGetterClassFunc':  "'{{name}}' should be declared as a static getter class function."
	'declareOutsideClass': "'{{name}}' should be declared outside the class body."
}

const rspp_positions = {
	'static public field': 'notStaticClassProp'
	'static getter':       'notGetterClassFunc'
	'property assignment': 'declareOutsideClass'
}
const rspp_properties = ['propTypes', 'defaultProps', 'childContextTypes', 'contextTypes', 'contextType',
	'displayName']

fn rspp_check_options(options []json2.Any) ! {
	rspp_options(options)!
}

// rspp_options is the position of each property.
fn rspp_options(options []json2.Any) !map[string]string {
	mut position := 'static public field'
	if options.len > 0 {
		position = options[0] as string
		if position !in rspp_positions {
			return error('the first option of `${react_static_property_placement}` must be one of: ${rspp_positions.keys().join(', ')}')
		}
	}
	o := option_object(react_static_property_placement, if options.len > 1 {
		options[1..]
	} else {
		[]
	},
		rspp_properties)!
	mut out := map[string]string{}
	for property in rspp_properties {
		given := o.string_value(property, rspp_positions.keys())!
		out[property] = if given == '' { position } else { given }
	}
	return out
}

// rspp_property is the static property of React a node declares, '' for none.
fn rspp_property(t &estree.EsTree, node int) string {
	name := rea_property_name(t, node)
	return if rea_is_prop_types(t, node) {
		'propTypes'
	} else if rea_is_default_props(t, node) {
		'defaultProps'
	} else if name == 'childContextTypes' {
		'childContextTypes'
	} else if rea_is_context_types(t, node) {
		'contextTypes'
	} else if name == 'contextType' {
		'contextType'
	} else if rea_is_display_name(t, rea_name_node(t, node)) {
		'displayName'
	} else {
		''
	}
}

fn (mut c Checker) lint_react_static_property_placement(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	positions := rspp_options(c.rule_options(react_static_property_placement))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		if step.leave {
			continue
		}
		node := step.node
		is_static := t.flag(node, .static_) or { false }
		mut expected := ''
		match rea_typ(t, node) {
			.property_definition {
				if f.parent_es6_component(node) >= 0 {
					expected = 'static public field'
				}
			}
			.member_expression {
				if rh_child(t, t.nodes[node].parent, .right) >= 0 && !f.in_class_declaration(node) {
					component := d.related_component(node) or { continue }
					if f.is_es6_component(component.node) {
						expected = 'property assignment'
					}
				}
			}
			.method_definition {
				if is_static && t.string_of(node, .kind) or { '' } == 'get'
					&& f.parent_es6_component(node) >= 0 {
					expected = 'static getter'
				}
			}
			else {}
		}

		if expected == '' {
			continue
		}
		stats.checked++
		name := rspp_property(t, node)
		if name == '' {
			continue
		}
		position := positions[name]
		if position != expected || (!is_static && position != 'property assignment') {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: rspp_positions[position]
				data:       {
					'name': name
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if d.failed { []Finding{} } else { findings }
}
