module rules

import estree
import json2
import time

// Port of the `accessor-pairs` rule of ESLint 10.17.0.

const acp_messages = {
	'missingGetterInPropertyDescriptor': 'Getter is not present in property descriptor.'
	'missingSetterInPropertyDescriptor': 'Setter is not present in property descriptor.'
	'missingGetterInObjectLiteral':      'Getter is not present for {{ name }}.'
	'missingSetterInObjectLiteral':      'Setter is not present for {{ name }}.'
	'missingGetterInClass':              'Getter is not present for class {{ name }}.'
	'missingSetterInClass':              'Setter is not present for class {{ name }}.'
	'missingGetterInType':               'Getter is not present for type {{ name }}.'
	'missingSetterInType':               'Setter is not present for type {{ name }}.'
}

struct AcpOptions {
	get_without_set           bool
	set_without_get           bool
	enforce_for_class_members bool
	enforce_for_ts_types      bool
}

fn acp_options(options []json2.Any) !AcpOptions {
	o := option_object(accessor_pairs, options, ['getWithoutSet', 'setWithoutGet',
		'enforceForClassMembers', 'enforceForTSTypes'])!
	return AcpOptions{
		get_without_set:           o.bool_value('getWithoutSet')!
		set_without_get:           o.bool_value('setWithoutGet')!
		enforce_for_class_members: o.bool_value('enforceForClassMembers')!
		enforce_for_ts_types:      o.bool_value('enforceForTSTypes')!
	}
}

// AcpAccessor is a key with its getters and setters: its static name or, without one, its tokens.
struct AcpAccessor {
	named  bool
	name   string
	tokens []string
mut:
	getters []int
	setters []int
}

fn (mut c Checker) lint_accessor_pairs(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := acp_options(c.rule_options(accessor_pairs))!
	mut findings := []Finding{}
	if !opts.get_without_set && !opts.set_without_get {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		match t.typ(node) {
			.object_expression {
				stats.checked++
				properties := t.list(node, .properties) or { []int{} }
				c.acp_check_list(t, properties.filter(t.typ(it) == .property), opts, mut findings)
				c.acp_check_descriptor(root, t, node, opts, mut findings)
			}
			.class_body {
				if opts.enforce_for_class_members {
					stats.checked++
					methods := (t.list(node, .body) or { []int{} }).filter(t.typ(it) == .method_definition)
					c.acp_check_list(t, methods.filter(t.flag(it, .static_) or { false }), opts, mut
						findings)
					c.acp_check_list(t, methods.filter(!(t.flag(it, .static_) or { false })), opts, mut
						findings)
				}
			}
			.ts_type_literal, .ts_interface_body {
				if opts.enforce_for_ts_types {
					stats.checked++
					members := if t.typ(node) == .ts_type_literal {
						t.list(node, .members) or { []int{} }
					} else {
						t.list(node, .body) or { []int{} }
					}
					c.acp_check_list(t, members.filter(t.typ(it) == .ts_method_signature), opts, mut
						findings)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// acp_check_list ports checkList: the accessors of each key of the list.
fn (mut c Checker) acp_check_list(t &estree.EsTree, nodes []int, opts AcpOptions, mut findings []Finding) {
	mut accessors := []AcpAccessor{}
	for node in nodes {
		kind := t.string_of(node, .kind) or { '' }
		if kind !in ['get', 'set'] {
			continue
		}
		mut named := true
		name := es_tree_static_property_name(t, node) or {
			named = false
			''
		}
		mut tokens := []string{}
		if !named {
			key := t.node(node, .key) or { continue }
			for token in c.un_tokens(t).inside(t.nodes[key].start, t.nodes[key].end, false) {
				tokens << '${int(token.kind)}:${c.token_text(token)}'
			}
		}
		mut at := -1
		for i, accessor in accessors {
			if accessor.named == named && accessor.name == name && accessor.tokens == tokens {
				at = i
				break
			}
		}
		if at < 0 {
			accessors << AcpAccessor{
				named:  named
				name:   name
				tokens: tokens
			}
			at = accessors.len - 1
		}
		if kind == 'get' {
			accessors[at].getters << node
		} else {
			accessors[at].setters << node
		}
	}
	for accessor in accessors {
		if opts.set_without_get && accessor.getters.len == 0 {
			for setter in accessor.setters {
				findings << c.acp_report(t, setter, 'missingGetter')
			}
		}
		if opts.get_without_set && accessor.setters.len == 0 {
			for getter in accessor.getters {
				findings << c.acp_report(t, getter, 'missingSetter')
			}
		}
	}
}

// acp_report ports report for a Property, a MethodDefinition or a TSMethodSignature.
fn (mut c Checker) acp_report(t &estree.EsTree, node int, message string) Finding {
	function := if t.typ(node) == .ts_method_signature {
		node
	} else {
		t.node(node, .value) or { node }
	}
	place := match t.typ(node) {
		.property { 'InObjectLiteral' }
		.method_definition { 'InClass' }
		else { 'InType' }
	}
	return Finding{
		stmt:       c.es_tree_function_head(t, function)
		message_id: message + place
		data:       {
			'name': c.es_tree_function_name(t, function)
		}
	}
}

// acp_check_descriptor ports checkPropertyDescriptor for an object that is one: a `set` without a
// `get`, or the other way around, among its properties that are not accessors.
fn (mut c Checker) acp_check_descriptor(root C.vt_node, t &estree.EsTree, node int, opts AcpOptions, mut findings []Finding) {
	mut has_getter := false
	mut has_setter := false
	for property in t.list(node, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.string_of(property, .kind) or { '' }) != 'init' {
			continue
		}
		match es_tree_static_property_name(t, property) or { '' } {
			'get' { has_getter = true }
			'set' { has_setter = true }
			else {}
		}
	}
	mut message_id := ''
	if opts.set_without_get && has_setter && !has_getter {
		message_id = 'missingGetterInPropertyDescriptor'
	} else if opts.get_without_set && has_getter && !has_setter {
		message_id = 'missingSetterInPropertyDescriptor'
	} else {
		return
	}
	object := t.ts_node(node) or { return }
	if c.es_is_property_descriptor(root, unwrap_parens(object)) {
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: message_id
		}
	}
}
