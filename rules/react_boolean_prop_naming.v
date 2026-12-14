module rules

import estree
import json2
import jsregexp
import time

// Port of the `react/boolean-prop-naming` rule of eslint-plugin-react 7.37.5: the boolean props have
// a name of a pattern. ESLint fills the pattern of the schema in an object of options without one, and
// the rule does nothing without that object.

const rbpn_messages = {
	'patternMismatch': 'Prop name `{{propName}}` doesn’t match rule `{{pattern}}`'
	'error':           '{{message}}'
}

struct RbpnOptions {
	active          bool
	names           []string
	pattern         string
	regex           &jsregexp.JsRegex = unsafe { nil }
	message         string
	validate_nested bool
}

@[heap]
struct RbpnList {
mut:
	props []int
}

struct RbpnState {
	t       &estree.EsTree
	options RbpnOptions
mut:
	d       &ReaDetect
	invalid map[int]&RbpnList // invalidProps of the components, by index
	types   map[string][]int  // the object types of a name
	failed  bool
}

fn rbpn_check_options(options []json2.Any) ! {
	rbpn_options(options)!
}

fn rbpn_options(options []json2.Any) !RbpnOptions {
	if options.len == 0 {
		return RbpnOptions{}
	}
	o := option_object(react_boolean_prop_naming, options, ['propTypeNames', 'rule', 'message',
		'validateNested'])!
	given := o.string_list('propTypeNames')!
	pattern := rea_json_string(o.values['rule'] or {
		json2.Any('^(is|has)[A-Z]([A-Za-z0-9]?)+')
	})
	regex := jsregexp.js_regex_new(pattern, '')!
	return RbpnOptions{
		active:          true
		names:           if 'propTypeNames' in o.values { given } else { ['bool'] }
		pattern:         pattern
		regex:           &regex
		message:         rea_json_string(o.values['message'] or { json2.Any('') })
		validate_nested: o.bool_value('validateNested')!
	}
}

// type_name is getPropKey: the propType of a prop, '' for none.
fn (s &RbpnState) type_name(prop int) string {
	t := s.t
	value := rh_child(t, prop, .value)
	property := rh_child(t, value, .property)
	if property >= 0 {
		name := rh_name(t, property)
		return if name == 'isRequired' {
			rh_name(t, rh_child(t, rh_child(t, value, .object), .property))
		} else {
			name
		}
	}
	return if rea_typ(t, value) == .identifier { rh_name(t, value) } else { '' }
}

// collect is runCheck: the boolean props whose name is not of the pattern.
fn (mut s RbpnState) collect(props []int, mut out RbpnList) {
	t := s.t
	for prop in props {
		typ := rea_typ(t, prop)
		value := rh_child(t, prop, .value)
		if s.options.validate_nested && typ == .property && rea_typ(t, value) == .call_expression {
			arguments := t.list(value, .arguments) or { []int{} }
			if arguments.len == 0 {
				// undefined has no properties
				s.failed = true
				return
			}
			s.collect(t.list(arguments[0], .properties) or { []int{} }, mut out)
			continue
		}
		is_boolean := if typ == .ts_property_signature {
			rh_is(t, rh_child(t, rh_child(t, prop, .type_annotation), .type_annotation),
				.ts_boolean_keyword)
		} else {
			typ != .spread_element && s.type_name(prop) in s.options.names
		}
		if is_boolean && !(s.options.regex.test(utf16_units(rea_name_or_undefined(t, rh_child(t, prop, .key)))) or {
			true
		}) {
			out.props << prop
		}
	}
}

// validate is validatePropNaming. The list of a node that is no component is a new one, which takes
// the place of the one of the component around it.
fn (mut s RbpnState) validate(node int, props []int) {
	mut list := &RbpnList{}
	if component := s.d.get(node) {
		list = s.invalid[component.index] or { list }
	}
	s.collect(props, mut list)
	if component := s.d.closest(node) {
		s.invalid[component.index] = list
	}
}

fn (s &RbpnState) is_wrapped(node int) bool {
	return rea_typ(s.t, node) == .call_expression
		&& rea_is_prop_wrapper(s.d.f.prop_wrappers, s.d.f.text(rh_child(s.t, node, .callee)))
}

fn (mut s RbpnState) validate_arguments(node int, call int) {
	for argument in s.t.list(call, .arguments) or { []int{} } {
		if rea_typ(s.t, argument) == .object_expression {
			s.validate(node, s.t.list(argument, .properties) or { []int{} })
		}
	}
}

// add_types is findAllTypeAnnotations.
fn (mut s RbpnState) add_types(name string, node int) {
	match rea_typ(s.t, node) {
		.ts_type_literal, .ts_interface_body {
			s.types[name] << node
		}
		.ts_intersection_type, .ts_union_type {
			for typ in s.t.list(node, .types) or { []int{} } {
				s.add_types(name, typ)
			}
		}
		else {}
	}
}

// props_type is getComponentTypeAnnotation.
fn (s &RbpnState) props_type(component int) int {
	t := s.t
	if rea_typ(t, component) in [.function_declaration, .arrow_function_expression] {
		params := t.list(component, .params) or { []int{} }
		if params.len > 0 {
			annotation := rh_child(t, params[0], .type_annotation)
			if annotation >= 0 {
				return rh_child(t, annotation, .type_annotation)
			}
		}
	}
	parent := t.nodes[component].parent
	id := rh_child(t, parent, .id)
	if !rh_is(t, parent, .variable_declarator) || rea_typ(t, id) != .identifier {
		return -1
	}
	arguments := rea_type_arguments(t, rh_child(t, rh_child(t, id, .type_annotation),
		.type_annotation))
	if rh_is(t, arguments, .ts_type_parameter_instantiation) {
		for param in t.list(arguments, .params) or { []int{} } {
			if rea_typ(t, param) == .ts_type_reference {
				return param
			}
		}
	}
	return -1
}

fn (s &RbpnState) named_types(reference int) []int {
	name := rh_name(s.t, rh_child(s.t, reference, .type_name))
	return if name == '' { []int{} } else { s.types[name] }
}

fn (mut s RbpnState) enter(node int) {
	t := s.t
	match rea_typ(t, node) {
		.property_definition {
			if !rea_is_prop_types(t, node) {
				return
			}
			value := rh_child(t, node, .value)
			if s.is_wrapped(value) {
				s.validate_arguments(node, value)
			}
			if properties := t.list(value, .properties) {
				s.validate(node, properties)
			}
			if rh_child(t, rh_child(t, node, .type_annotation), .type_annotation) >= 0 {
				// The types of TypeScript have no `properties`.
				s.validate(node, [])
			}
		}
		.member_expression {
			if !rea_is_prop_types(t, node) {
				return
			}
			component := s.d.related_component(node) or { return }
			right := rh_child(t, t.nodes[node].parent, .right)
			if right < 0 {
				return
			}
			if s.is_wrapped(right) {
				s.validate_arguments(component.node, right)
			} else {
				s.validate(component.node, t.list(right, .properties) or { []int{} })
			}
		}
		.object_expression {
			for property in t.list(node, .properties) or { []int{} } {
				if rea_is_prop_types(t, property) {
					s.validate(node, t.list(rh_child(t, property, .value), .properties) or {
						[]int{}
					})
				}
			}
		}
		.ts_type_alias_declaration {
			s.add_types(rh_name(t, rh_child(t, node, .id)), rh_child(t, node, .type_annotation))
		}
		.ts_interface_declaration {
			s.add_types(rh_name(t, rh_child(t, node, .id)), rh_child(t, node, .body))
		}
		else {}
	}
}

fn (mut c Checker) lint_react_boolean_prop_naming(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rbpn_options(c.rule_options(react_boolean_prop_naming))!
	if !options.active {
		return []
	}
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut s := RbpnState{
		t:       t
		options: options
		d:       new_rea_detect(f, [])
	}
	for step in t.steps() {
		s.d.step(step)
		if !step.leave {
			s.enter(step.node)
		}
	}
	mut findings := []Finding{}
	for component in s.d.list() {
		stats.checked++
		annotation := s.props_type(component.node)
		mut types := []int{}
		match rea_typ(t, annotation) {
			.ts_type_literal {
				types << annotation
			}
			.ts_type_reference {
				types << s.named_types(annotation)
			}
			.ts_intersection_type {
				for typ in t.list(annotation, .types) or { []int{} } {
					if rea_typ(t, typ) == .ts_type_reference {
						types << s.named_types(typ)
					} else {
						types << typ
					}
				}
			}
			else {}
		}
		for typ in types {
			s.validate(component.node, t.list(typ, .members) or {
				t.list(typ, .body) or { []int{} }
			})
		}
		list := s.invalid[component.index] or { continue }
		for prop in list.props {
			name := rea_name_or_undefined(t, rh_child(t, prop, .key))
			data := {
				'component': name
				'propName':  name
				'pattern':   options.pattern
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, prop)
				message_id: if options.message != '' { 'error' } else { 'patternMismatch' }
				data:       if options.message != '' {
					{
						'message': interpolate(options.message, data)
					}
				} else {
					data
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if s.d.failed || s.failed { []Finding{} } else { findings }
}
