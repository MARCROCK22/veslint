module rules

import estree
import time

// Port of the `react/no-unused-state` rule of eslint-plugin-react 7.37.5: the fields of the state of a
// component are used.

const rnus_messages = {
	'unusedStateField': "Unused state field: '{{name}}'"
}

const rnus_state_methods = ['shouldComponentUpdate', 'componentWillUpdate',
	'UNSAFE_componentWillUpdate', 'getSnapshotBeforeUpdate', 'componentDidUpdate']

struct RnusState {
	f &ReaFile
	t &estree.EsTree
mut:
	in_class    bool // classInfo is not null
	fields      []int
	used        map[string]bool
	has_aliases bool // aliases is not null
	aliases     map[string]bool
	reports     []int
	failed      bool // ESLint throws an exception
}

fn (mut s RnusState) start() {
	s.in_class = true
	s.fields = []
	s.used = map[string]bool{}
	s.set_aliases(false)
}

// set_aliases gives an empty set of aliases, or none.
fn (mut s RnusState) set_aliases(some bool) {
	s.has_aliases = some
	s.aliases = map[string]bool{}
}

// finish is reportUnusedFields, and the end of the class.
fn (mut s RnusState) finish() {
	for field in s.fields {
		if !s.used[rea_static_name(s.t, rh_child(s.t, field, .key)) or { '' }] {
			s.reports << field
		}
	}
	s.in_class = false
}

// is_state_parameter is isStateParameterReference. Two nodes without a name have the same one.
fn (s &RnusState) is_state_parameter(node int) bool {
	t := s.t
	mut scope := s.f.scope_of(node)
	for scope >= 0 {
		method := t.nodes[s.f.blocks[scope]].parent
		scope = s.f.upper(scope)
		if !rh_is(t, method, .method_definition) {
			continue
		}
		name := rh_name(t, rh_child(t, method, .key))
		value := rh_child(t, method, .value)
		if (name in rnus_state_methods || (name == 'getDerivedStateFromProps'
			&& rea_is_static_member(t, method))) && rea_typ(t, value) == .function_expression {
			params := t.list(value, .params) or { []int{} }
			if params.len > 1 && rh_name(t, params[1]) == rh_name(t, node) {
				return true
			}
		}
	}
	return false
}

fn (s &RnusState) is_state(node int) bool {
	t := s.t
	if node < 0 {
		return false
	}
	return (rea_typ(t, node) == .member_expression && rea_is_this(t, rh_child(t, node, .object))
		&& rh_name(t, rh_child(t, node, .property)) == 'state')
		|| (rea_typ(t, node) == .identifier && s.has_aliases && s.aliases[rh_name(t, node)])
		|| s.is_state_parameter(node)
}

fn (mut s RnusState) add_fields(object int) {
	for property in s.t.list(object, .properties) or { []int{} } {
		if rea_typ(s.t, property) == .property
			&& rea_is_static_key(s.t, property, rh_child(s.t, property, .key)) {
			s.fields << property
		}
	}
}

fn (mut s RnusState) use(node int) {
	if s.in_class {
		s.used[rea_static_name(s.t, node) or { return }] = true
	}
}

fn (mut s RnusState) add_alias(node int) {
	if s.has_aliases {
		s.aliases[rea_static_name(s.t, node) or { return }] = true
	}
}

// destructure is handleStateDestructuring.
fn (mut s RnusState) destructure(pattern int) {
	for property in s.t.list(pattern, .properties) or { []int{} } {
		if rea_typ(s.t, property) == .property {
			s.use(rh_child(s.t, property, .key))
		} else {
			s.add_alias(rh_child(s.t, property, .argument))
		}
	}
}

// assign is handleAssignment.
fn (mut s RnusState) assign(left int, right int) {
	t := s.t
	value := rea_unwrap_as(t, right)
	if rea_typ(t, left) == .identifier {
		if s.is_state(value) {
			s.add_alias(left)
		}
	} else if rea_typ(t, left) == .object_pattern {
		if s.is_state(value) {
			s.destructure(left)
		} else if rea_is_this(t, value) && s.has_aliases {
			for property in t.list(left, .properties) or { []int{} } {
				if rea_typ(t, property) != .property
					|| rea_static_name(t, rh_child(t, property, .key)) or { '' } != 'state' {
					continue
				}
				target := rh_child(t, property, .value)
				if rea_static_name(t, target) or { '' } != '' {
					s.add_alias(target)
				} else if rea_typ(t, target) == .object_pattern {
					s.destructure(target)
				}
			}
		}
	}
}

// is_derived_state is isGDSFP: a static getDerivedStateFromProps that is the value of a field.
fn (s &RnusState) is_derived_state(node int) bool {
	t := s.t
	return rea_is_static_member(t, node)
		&& rea_static_name(t, rh_child(t, node, .key)) or { '' } == 'getDerivedStateFromProps'
		&& (t.list(rh_child(t, node, .value), .params) or { []int{} }).len >= 2
}

// use_derived_state marks what that function reads of its second parameter.
fn (mut s RnusState) use_derived_state(node int) {
	t := s.t
	value := rh_child(t, node, .value)
	params := t.list(value, .params) or { []int{} }
	for scope in s.f.scopes[value] {
		if s.f.tree.scopes[scope].kind != .function {
			continue
		}
		for v in s.f.tree.scopes[scope].variables {
			variable := s.f.tree.variables[v]
			if variable.name != rh_name(t, params[1]) {
				continue
			}
			for reference in variable.references {
				identifier := s.f.node_of(s.f.tree.references[reference].identifier)
				parent := if identifier >= 0 { t.nodes[identifier].parent } else { -1 }
				if rh_is(t, parent, .member_expression) {
					s.use(rh_child(t, parent, .property))
				}
			}
			return
		}
	}
}

fn (mut s RnusState) check_call(node int) {
	t := s.t
	callee := rea_unwrap_as(t, rh_child(t, node, .callee))
	arguments := t.list(node, .arguments) or { []int{} }
	if rea_typ(t, callee) != .member_expression || !rea_is_this(t, rh_child(t, callee, .object))
		|| rea_static_name(t, rh_child(t, callee, .property)) or { '' } != 'setState'
		|| arguments.len == 0 {
		return
	}
	argument := rea_unwrap_as(t, arguments[0])
	if rea_typ(t, argument) == .object_expression {
		s.add_fields(argument)
	} else if rea_typ(t, argument) == .arrow_function_expression {
		body := rea_unwrap_as(t, rh_child(t, argument, .body))
		if rea_typ(t, body) == .object_expression {
			s.add_fields(body)
		}
		params := t.list(argument, .params) or { []int{} }
		if params.len > 0 && s.has_aliases {
			if rea_typ(t, params[0]) == .object_pattern {
				s.destructure(params[0])
			} else {
				s.add_alias(params[0])
			}
		}
	}
}

fn (mut s RnusState) check_function(node int) {
	t := s.t
	parent := t.nodes[node].parent
	if !s.f.is_es5_component(t.nodes[parent].parent) {
		return
	}
	if rh_name(t, rh_child(t, parent, .key)) != 'getInitialState' {
		s.set_aliases(true)
		return
	}
	body := t.list(rh_child(t, node, .body), .body) or { []int{} }
	if body.len == 0 {
		s.failed = true
		return
	}
	if rea_typ(t, body.last()) == .return_statement {
		argument := rh_child(t, body.last(), .argument)
		if argument < 0 {
			s.failed = true
		} else if rea_typ(t, argument) == .object_expression {
			s.add_fields(argument)
		}
	}
}

fn (mut s RnusState) check_assignment(node int) {
	t := s.t
	left := rea_unwrap_as(t, rh_child(t, node, .left))
	right := rea_unwrap_as(t, rh_child(t, node, .right))
	if rea_typ(t, left) != .member_expression || !rea_is_this(t, rh_child(t, left, .object))
		|| rea_static_name(t, rh_child(t, left, .property)) or { '' } != 'state'
		|| rea_typ(t, right) != .object_expression {
		s.assign(left, right)
		return
	}
	mut function := node
	for rea_typ(t, function) != .function_expression && t.nodes[function].parent >= 0 {
		function = t.nodes[function].parent
	}
	method := t.nodes[function].parent
	if rh_is(t, method, .method_definition)
		&& t.string_of(method, .kind) or { '' } == 'constructor' {
		s.add_fields(right)
	}
}

fn (mut s RnusState) enter(node int) {
	t := s.t
	typ := rea_typ(t, node)
	if typ in [.class_declaration, .class_expression, .object_expression] {
		if (typ == .object_expression && s.f.is_es5_component(node))
			|| (typ != .object_expression && s.f.is_es6_component(node)) {
			s.start()
		}
		return
	}
	if !s.in_class {
		return
	}
	match typ {
		.call_expression {
			s.check_call(node)
		}
		.property_definition {
			value := rea_unwrap_as(t, rh_child(t, node, .value))
			if !rea_is_static_member(t, node) {
				if rea_typ(t, value) == .object_expression
					&& rea_static_name(t, rh_child(t, node, .key)) or { '' } == 'state' {
					s.add_fields(value)
				} else if rea_typ(t, value) == .arrow_function_expression {
					s.set_aliases(true)
				}
			}
			if s.is_derived_state(node) {
				s.use_derived_state(node)
			}
		}
		.method_definition {
			s.set_aliases(true)
		}
		.function_expression {
			s.check_function(node)
		}
		.assignment_expression {
			s.check_assignment(node)
		}
		.variable_declarator {
			init := rh_child(t, node, .init)
			if init >= 0 {
				s.assign(rh_child(t, node, .id), init)
			}
		}
		.member_expression {
			property := rh_child(t, node, .property)
			if s.is_state(rea_unwrap_as(t, rh_child(t, node, .object))) {
				if t.flag(node, .computed) or { false } && rea_typ(t, property) != .literal {
					s.in_class = false
				} else {
					s.use(property)
				}
			} else if rea_typ(t, t.nodes[node].parent) == .call_expression && s.is_state(node) {
				s.in_class = false
			}
		}
		.jsx_spread_attribute, .spread_element {
			if s.is_state(rh_child(t, node, .argument)) {
				s.in_class = false
			}
		}
		else {}
	}
}

fn (mut s RnusState) leave(node int) {
	if !s.in_class {
		return
	}
	match rea_typ(s.t, node) {
		.class_declaration, .class_expression {
			s.finish()
		}
		.object_expression {
			if s.f.is_es5_component(node) {
				s.finish()
			}
		}
		.property_definition {
			if !rea_is_static_member(s.t, node)
				&& rh_is(s.t, rh_child(s.t, node, .value), .arrow_function_expression) {
				s.set_aliases(false)
			}
		}
		.method_definition {
			s.set_aliases(false)
		}
		else {}
	}
}

fn (mut c Checker) lint_react_no_unused_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut s := RnusState{
		f: f
		t: t
	}
	for step in t.steps() {
		if step.leave {
			s.leave(step.node)
		} else {
			stats.checked++
			s.enter(step.node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	if s.failed {
		return []
	}
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(t, it)
		message_id: 'unusedStateField'
		data:       {
			'name': rea_static_name(t, rh_child(t, it, .key)) or { 'null' }
		}
	})
}
