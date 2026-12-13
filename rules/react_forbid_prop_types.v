module rules

import json2
import time

// Port of the `react/forbid-prop-types` rule of eslint-plugin-react 7.37.5: some propTypes, which say
// little, are not used.

const rfpt_messages = {
	'forbiddenPropType': 'Prop type "{{target}}" is forbidden'
}

struct RfptOptions {
	forbid         []string
	contexts       bool
	child_contexts bool
}

@[heap]
struct RfptState {
	f       &ReaFile
	options RfptOptions
mut:
	prop_types string // the local names of the packages, '' for none
	react      string
	foreign    bool // `PropTypes` comes from another package
	reports    []RfptReport
}

struct RfptReport {
	node   int
	target string
}

fn rfpt_check_options(options []json2.Any) ! {
	rfpt_options(options)!
}

fn rfpt_options(options []json2.Any) !RfptOptions {
	o := option_object(react_forbid_prop_types, options, if options.len > 0 {
		options[0].as_map().keys()
	} else {
		[]string{}
	})!
	return RfptOptions{
		forbid:         if 'forbid' in o.values {
			o.string_list('forbid')!
		} else {
			['any', 'array', 'object']
		}
		contexts:       o.bool_value('checkContextTypes')!
		child_contexts: o.bool_value('checkChildContextTypes')!
	}
}

fn (s &RfptState) is_package(node int) bool {
	t := s.f.t
	return match rea_typ(t, node) {
		.identifier {
			!s.foreign || (s.prop_types != '' && rh_name(t, node) == s.prop_types)
		}
		.member_expression {
			!s.foreign || (s.react != '' && rh_name(t, rh_child(t, node, .object)) == s.react)
		}
		else {
			false
		}
	}
}

fn (mut s RfptState) report(target string, node int) {
	if target != '' && target in s.options.forbid {
		s.reports << RfptReport{node, target}
	}
}

// check_properties is checkProperties.
fn (mut s RfptState) check_properties(object int) {
	t := s.f.t
	for declaration in t.list(object, .properties) or { []int{} } {
		if rea_typ(t, declaration) != .property {
			continue
		}
		mut value := rh_child(t, declaration, .value)
		if rea_is_required_type(t, value) {
			value = rh_child(t, value, .object)
		}
		if rea_typ(t, value) == .call_expression {
			callee := rh_child(t, value, .callee)
			if !s.is_package(callee) {
				continue
			}
			for argument in t.list(value, .arguments) or { []int{} } {
				s.report(if rea_typ(t, argument) == .member_expression {
					rh_name(t, rh_child(t, argument, .property))
				} else {
					rh_name(t, argument)
				}, declaration)
			}
			value = callee
		}
		if s.is_package(value) {
			property := rh_child(t, value, .property)
			s.report(rh_name(t, if property >= 0 { property } else { value }), declaration)
		}
	}
}

// check_node is checkNode.
fn (mut s RfptState) check_node(node int) {
	t := s.f.t
	match rea_typ(t, node) {
		.object_expression {
			s.check_properties(node)
		}
		.identifier {
			s.check_properties(s.f.value_of_variable(node, rh_name(t, node)))
		}
		.call_expression {
			arguments := t.list(node, .arguments) or { []int{} }
			if arguments.len > 0
				&& rea_is_prop_wrapper(s.f.prop_wrappers, s.f.text(rh_child(t, node, .callee))) {
				s.check_node(arguments[0])
			}
		}
		else {}
	}
}

// is_declaration tells whether the node declares the props, or a context whose types are checked.
fn (s &RfptState) is_declaration(node int) bool {
	t := s.f.t
	return rea_is_prop_types(t, node) || s.is_package(node)
		|| (s.options.contexts && rea_is_context_types(t, node))
		|| (s.options.child_contexts && rea_property_name(t, node) == 'childContextTypes')
}

fn (mut s RfptState) check_import(node int) {
	t := s.f.t
	specifiers := t.list(node, .specifiers) or { []int{} }
	local := if specifiers.len > 0 { rh_name(t, rh_child(t, specifiers[0], .local)) } else { '' }
	match rea_string_value(t, rh_child(t, node, .source)) or { '' } {
		'prop-types' {
			if local != '' {
				s.prop_types = local
			}
		}
		'react' {
			if local != '' {
				s.react = local
			}
			specifier := rhus_specifier(t, specifiers, 'PropTypes')
			if specifier >= 0 {
				s.prop_types = rh_name(t, rh_child(t, specifier, .local))
			}
		}
		else {
			if specifiers.any(rh_name(t, rh_child(t, it, .local)) == 'PropTypes') {
				s.foreign = true
			}
		}
	}
}

fn (mut s RfptState) enter(node int) {
	t := s.f.t
	match rea_typ(t, node) {
		.import_declaration {
			s.check_import(node)
		}
		.property_definition {
			if s.is_declaration(node) {
				s.check_node(rh_child(t, node, .value))
			}
		}
		.member_expression {
			if s.is_declaration(node) {
				s.check_node(rh_child(t, t.nodes[node].parent, .right))
			}
		}
		.call_expression {
			callee := rh_child(t, node, .callee)
			arguments := t.list(node, .arguments) or { []int{} }
			if rea_typ(t, callee) == .member_expression && !s.is_package(rh_child(t, callee, .object))
				&& !rea_is_prop_types(t, callee) {
				return
			}
			if arguments.len > 0 && 'shape' in [rh_name(t, callee), rea_property_name(t, callee)] {
				s.check_properties(arguments[0])
			}
		}
		.method_definition {
			if s.is_declaration(node) {
				s.check_node(rh_child(t, rea_return_statement(t, node), .argument))
			}
		}
		.object_expression {
			for property in t.list(node, .properties) or { []int{} } {
				value := rh_child(t, property, .value)
				if rh_child(t, property, .key) >= 0 && rea_typ(t, value) == .object_expression
					&& s.is_declaration(property) {
					s.check_properties(value)
				}
			}
		}
		else {}
	}
}

fn (mut c Checker) lint_react_forbid_prop_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rfpt_options(c.rule_options(react_forbid_prop_types))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut s := RfptState{
		f:       f
		options: options
	}
	for step in f.t.steps() {
		if !step.leave {
			stats.checked++
			s.enter(step.node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(f.t, it.node)
		message_id: 'forbiddenPropType'
		data:       {
			'target': it.target
		}
	})
}
