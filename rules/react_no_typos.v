module rules

import estree
import jsregexp
import time

// Port of the `react/no-typos` rule of eslint-plugin-react 7.37.5: the names of the static properties,
// of the propTypes and of the life cycle methods are written as React has them.

const rnty_messages = {
	'typoPropTypeChain':     'Typo in prop type chain qualifier: {{name}}'
	'typoPropType':          'Typo in declared prop type: {{name}}'
	'typoStaticClassProp':   'Typo in static class property declaration'
	'typoPropDeclaration':   'Typo in property declaration'
	'typoLifecycleMethod':   'Typo in component lifecycle method declaration: {{actual}} should be {{expected}}'
	'staticLifecycleMethod': 'Lifecycle method should be static: {{method}}'
	'noPropTypesBinding':    "`'prop-types'` imported without a local `PropTypes` binding."
	'noReactBinding':        "`'react'` imported without a local `React` binding."
}

// rnty_prop_types are the keys of the package prop-types.
const rnty_prop_types = ['array', 'bigint', 'bool', 'func', 'number', 'object', 'string', 'symbol',
	'any', 'arrayOf', 'element', 'elementType', 'instanceOf', 'node', 'objectOf', 'oneOf', 'oneOfType',
	'shape', 'exact', 'checkPropTypes', 'resetWarningCache', 'PropTypes']
const rnty_static_properties = ['propTypes', 'contextTypes', 'childContextTypes', 'defaultProps']

struct RntyState {
	t &estree.EsTree
mut:
	prop_types string // the local names of the packages, '' for none
	react      string
	reports    []RntyReport
	failed     bool // ESLint throws an exception
}

struct RntyReport {
	node int
	id   string
	data map[string]string
}

fn (mut s RntyState) report(node int, id string, data map[string]string) {
	s.reports << RntyReport{node, id, data}
}

fn (mut s RntyState) check_qualifier(node int) {
	if rh_name(s.t, node) != 'isRequired' {
		s.report(node, 'typoPropTypeChain', {
			'name': rea_name_or_undefined(s.t, node)
		})
	}
}

fn (mut s RntyState) check_prop_type(node int) {
	name := rh_name(s.t, node)
	if name != '' && name !in rnty_prop_types {
		s.report(node, 'typoPropType', {
			'name': name
		})
	}
}

fn (s &RntyState) is_package(node int) bool {
	t := s.t
	if rea_typ(t, node) == .identifier {
		return s.prop_types != '' && rh_name(t, node) == s.prop_types
	}
	return rea_typ(t, node) == .member_expression && s.react != ''
		&& rh_name(t, rh_child(t, node, .property)) == 'PropTypes'
		&& rh_name(t, rh_child(t, node, .object)) == s.react
}

fn (mut s RntyState) check_call(node int) {
	t := s.t
	callee := rh_child(t, node, .callee)
	arguments := t.list(node, .arguments) or { []int{} }
	if rea_typ(t, callee) != .member_expression || arguments.len == 0 {
		return
	}
	name := rh_name(t, rh_child(t, callee, .property))
	if name == 'shape' {
		s.check_prop_object(arguments[0])
	} else if name == 'oneOfType' && rea_typ(t, arguments[0]) == .array_expression {
		for element in t.list(arguments[0], .elements) or { []int{} } {
			s.check_prop(element)
		}
	}
}

// check_prop is checkValidProp.
fn (mut s RntyState) check_prop(node int) {
	t := s.t
	if (s.prop_types == '' && s.react == '') || node < 0 {
		return
	}
	if rea_typ(t, node) == .call_expression {
		s.check_call(node)
		return
	}
	if rea_typ(t, node) != .member_expression {
		return
	}
	object := rh_child(t, node, .object)
	property := rh_child(t, node, .property)
	if rea_typ(t, object) == .member_expression && s.is_package(rh_child(t, object, .object)) {
		s.check_prop_type(rh_child(t, object, .property))
		s.check_qualifier(property)
	} else if s.is_package(object) && rh_name(t, property) != 'isRequired' {
		s.check_prop_type(property)
	} else if rea_typ(t, object) == .call_expression {
		s.check_qualifier(property)
		s.check_call(object)
	}
}

fn (mut s RntyState) check_prop_object(node int) {
	if rea_typ(s.t, node) != .object_expression {
		return
	}
	for property in s.t.list(node, .properties) or { []int{} } {
		s.check_prop(rh_child(s.t, property, .value))
	}
}

// check_property is reportErrorIfPropertyCasingTypo.
fn (mut s RntyState) check_property(value int, key int, is_class bool) {
	name := rh_name(s.t, key)
	if name in ['propTypes', 'contextTypes', 'childContextTypes'] {
		s.check_prop_object(value)
	}
	for property in rnty_static_properties {
		if name != property && jsregexp.lower_case(name) == jsregexp.lower_case(property) {
			s.report(key, if is_class { 'typoStaticClassProp' } else { 'typoPropDeclaration' }, {})
		}
	}
}

// check_method is reportErrorIfLifecycleMethodCasingTypo.
fn (mut s RntyState) check_method(node int) {
	t := s.t
	key := rh_child(t, node, .key)
	mut name := rh_name(t, key)
	if rea_typ(t, key) == .literal {
		name = rea_string_value(t, key) or {
			if !(t.flag(node, .computed) or { false }) && !rea_key_is_falsy(t, node) {
				// a number has no toLowerCase
				s.failed = true
			}
			return
		}
	}
	if name == '' {
		return
	}
	for method in rea_static_methods {
		if !(t.flag(node, .static_) or { false }) && jsregexp.lower_case(name) == jsregexp.lower_case(method) {
			s.report(node, 'staticLifecycleMethod', {
				'method': name
			})
		}
	}
	for methods in [rea_instance_methods, rea_static_methods] {
		for method in methods {
			if name != method && jsregexp.lower_case(name) == jsregexp.lower_case(method) {
				s.report(node, 'typoLifecycleMethod', {
					'actual':   name
					'expected': method
				})
			}
		}
	}
}

// check_import is ImportDeclaration.
fn (mut s RntyState) check_import(node int) {
	t := s.t
	source := rea_string_value(t, rh_child(t, node, .source)) or { '' }
	if source !in ['prop-types', 'react'] {
		return
	}
	specifiers := t.list(node, .specifiers) or { []int{} }
	if specifiers.len == 0 {
		s.report(node, if source == 'react' { 'noReactBinding' } else { 'noPropTypesBinding' }, {})
		return
	}
	local := rh_name(t, rh_child(t, specifiers[0], .local))
	if source == 'prop-types' {
		s.prop_types = local
		return
	}
	s.react = local
	specifier := rhus_specifier(t, specifiers, 'PropTypes')
	if specifier >= 0 {
		s.prop_types = rh_name(t, rh_child(t, specifier, .local))
	}
}

fn (mut c Checker) lint_react_no_typos(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut s := RntyState{
		t: t
	}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		if step.leave {
			continue
		}
		node := step.node
		match rea_typ(t, node) {
			.import_declaration {
				s.check_import(node)
			}
			.property_definition, .method_definition {
				stats.checked++
				if !f.is_es6_component(t.nodes[t.nodes[node].parent].parent) {
					continue
				}
				if rea_typ(t, node) == .method_definition {
					s.check_method(node)
				} else if t.flag(node, .static_) or { false } {
					s.check_property(rh_child(t, node, .value), rh_child(t, node, .key), true)
				}
			}
			.member_expression {
				property := rh_child(t, node, .property)
				name := jsregexp.lower_case(rh_name(t, property))
				if !rnty_static_properties.any(jsregexp.lower_case(it) == name) {
					continue
				}
				stats.checked++
				component := d.related_component(node) or { continue }
				parent := t.nodes[node].parent
				right := rh_child(t, parent, .right)
				if right >= 0 && rea_typ(t, parent) == .assignment_expression
					&& (f.is_es6_component(component.node)
						|| (rea_typ(t, component.node) != .class_declaration
							&& f.is_returning_jsx(component.node, false))) {
					s.check_property(right, property, true)
				}
			}
			.object_expression {
				if !f.is_es5_component(node) {
					continue
				}
				d.get(node) or { continue }
				for property in t.list(node, .properties) or { []int{} } {
					if rea_typ(t, property) != .spread_element {
						stats.checked++
						s.check_property(rh_child(t, property, .value), rh_child(t, property,
							.key), false)
						s.check_method(property)
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	if d.failed || s.failed {
		return []
	}
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(t, it.node)
		message_id: it.id
		data:       it.data
	})
}
