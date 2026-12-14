module rules

import estree
import time

// Port of the `react/no-array-index-key` rule of eslint-plugin-react 7.37.5: the index of an array is no
// key.

const rnak_messages = {
	'noArrayIndex': 'Do not use Array index in keys'
}

// The methods whose callback has the index, and which parameter it is.
const rnak_iterators = {
	'every':       1
	'filter':      1
	'find':        1
	'findIndex':   1
	'flatMap':     1
	'forEach':     1
	'map':         1
	'reduce':      2
	'reduceRight': 2
	'some':        1
}

struct RnakRule {
	f &ReaFile
mut:
	indexes  []string // the names of the indexes of the calls a node is in
	findings []Finding
}

fn (mut r RnakRule) rnak_report(c &Checker, node int) {
	r.findings << Finding{
		stmt:       c.es_tree_position(r.f.t, node)
		message_id: 'noArrayIndex'
	}
}

fn (r &RnakRule) rnak_is_index(node int) bool {
	return rh_is(r.f.t, node, .identifier) && rh_name(r.f.t, node) in r.indexes
}

// rnak_is_create_element is isCreateCloneElement.
fn (f &ReaFile) rnak_is_create_element(callee int) bool {
	t := f.t
	if rh_is(t, callee, .member_expression) {
		return rh_name(t, rh_child(t, callee, .object)) == f.pragma
			&& rh_name(t, rh_child(t, callee, .property)) in ['createElement', 'cloneElement']
	}
	if !rh_is(t, callee, .identifier) {
		return false
	}
	specifier := f.value_of_variable(callee, rh_name(t, callee))
	return rh_is(t, specifier, .import_specifier)
		&& rea_string_value(t, rh_child(t, t.nodes[specifier].parent, .source)) or { '' } == 'react'
}

// rnak_index_name is getMapIndexParamName, '' for none.
fn (f &ReaFile) rnak_index_name(call int) string {
	t := f.t
	callee := rh_child(t, call, .callee)
	property := rh_child(t, callee, .property)
	if !rh_is(t, callee, .member_expression) || !rh_is(t, property, .identifier) {
		return ''
	}
	method := rh_name(t, property)
	position := rnak_iterators[method] or { return '' }
	object := rh_child(t, callee, .object)
	is_children := method in ['map', 'forEach'] && (rh_name(t, object) == 'Children'
		|| rh_name(t, rh_child(t, object, .object)) == f.pragma)
	arguments := rea_arguments(t, call)
	at := if is_children { 1 } else { 0 }
	if at >= arguments.len || !rea_is_function_expression(t, arguments[at]) {
		return ''
	}
	params := t.list(arguments[at], .params) or { []int{} }
	return if position < params.len { rh_name(t, params[position]) } else { '' }
}

// rnak_identifiers is getIdentifiersFromBinaryExpression.
fn rnak_identifiers(t &estree.EsTree, node int) []int {
	if rh_is(t, node, .binary_expression) {
		mut out := rnak_identifiers(t, rh_child(t, node, .left))
		out << rnak_identifiers(t, rh_child(t, node, .right))
		return out
	}
	return if rh_is(t, node, .identifier) { [node] } else { []int{} }
}

// rnak_check_value is checkPropValue.
fn (mut r RnakRule) rnak_check_value(c &Checker, node int) {
	t := r.f.t
	if r.rnak_is_index(node) {
		r.rnak_report(c, node)
		return
	}
	match rea_typ(t, node) {
		.template_literal {
			for expression in t.list(node, .expressions) or { []int{} } {
				if r.rnak_is_index(expression) {
					r.rnak_report(c, node)
				}
			}
		}
		.binary_expression {
			for identifier in rnak_identifiers(t, node) {
				if r.rnak_is_index(identifier) {
					r.rnak_report(c, node)
				}
			}
		}
		.call_expression {
			callee := rh_child(t, node, .callee)
			arguments := rea_arguments(t, node)
			property := rh_child(t, callee, .property)
			if rh_is(t, callee, .member_expression) {
				if r.rnak_is_index(rh_child(t, callee, .object)) && rh_is(t, property, .identifier)
					&& rh_name(t, property) == 'toString' {
					r.rnak_report(c, node)
				}
			} else if rh_is(t, callee, .identifier) && rh_name(t, callee) == 'String'
				&& arguments.len > 0 && r.rnak_is_index(arguments[0]) {
				r.rnak_report(c, arguments[0])
			}
		}
		else {}
	}
}

fn (mut c Checker) lint_react_no_array_index_key(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := RnakRule{
		f: f
	}
	for step in t.steps() {
		node := step.node
		if t.typ(node) == .call_expression {
			name := f.rnak_index_name(node)
			if step.leave {
				if name != '' {
					r.indexes.pop()
				}
				continue
			}
			stats.checked++
			if name != '' {
				r.indexes << name
				continue
			}
			arguments := rea_arguments(t, node)
			if r.indexes.len == 0 || arguments.len < 2 || t.typ(arguments[1]) != .object_expression
				|| !f.rnak_is_create_element(rh_child(t, node, .callee)) {
				continue
			}
			for property in t.list(arguments[1], .properties) or { []int{} } {
				if rh_name(t, rh_child(t, property, .key)) == 'key' {
					r.rnak_check_value(c, rh_child(t, property, .value))
				}
			}
		} else if !step.leave && t.typ(node) == .jsx_attribute && r.indexes.len > 0
			&& rh_name(t, rh_child(t, node, .name)) == 'key' {
			stats.checked++
			value := rh_child(t, node, .value)
			if rh_is(t, value, .jsx_expression_container) {
				r.rnak_check_value(c, rh_child(t, value, .expression))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
