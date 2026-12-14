module rules

import estree
import time

// Port of the `react/no-unused-class-component-methods` rule of eslint-plugin-react 7.37.5: the
// methods and properties of a class component are used.

const rnuc_messages = {
	'unused':          'Unused method or property "{{name}}"'
	'unusedWithClass': 'Unused method or property "{{name}}" of class "{{className}}"'
}

const rnuc_lifecycle = ['constructor', 'componentDidCatch', 'componentDidMount', 'componentDidUpdate',
	'componentWillMount', 'componentWillReceiveProps', 'componentWillUnmount', 'componentWillUpdate',
	'getChildContext', 'getSnapshotBeforeUpdate', 'render', 'shouldComponentUpdate',
	'UNSAFE_componentWillMount', 'UNSAFE_componentWillReceiveProps', 'UNSAFE_componentWillUpdate']

struct RnucState {
	f &ReaFile
	t &estree.EsTree
mut:
	class      int = -1 // the component the rule is in
	properties []int
	used       map[string]bool
	in_static  bool
	reports    []RnucReport
}

struct RnucReport {
	node       int
	name       string
	class_name string
}

fn (mut s RnucState) start(node int) {
	s.class = node
	s.properties = []
	s.used = map[string]bool{}
	s.in_static = false
}

// finish is reportUnusedProperties, and the end of the class.
fn (mut s RnucState) finish() {
	class_name := rh_name(s.t, rh_child(s.t, s.class, .id))
	others := if rea_typ(s.t, s.class) == .object_expression {
		['getInitialState', 'getDefaultProps', 'mixins']
	} else {
		['state']
	}
	for node in s.properties {
		name := rea_static_name(s.t, node) or { 'null' }
		if !s.used[name] && name !in rnuc_lifecycle && name !in others {
			s.reports << RnucReport{node, name, class_name}
		}
	}
	s.class = -1
}

fn (mut s RnucState) use(node int) {
	name := rea_static_name(s.t, node) or { '' }
	if name != '' {
		s.used[name] = true
	}
}

fn (mut s RnucState) enter(node int) {
	t := s.t
	typ := rea_typ(t, node)
	if typ == .class_declaration || typ == .object_expression {
		if (typ == .class_declaration && s.f.is_es6_component(node))
			|| (typ == .object_expression && s.f.is_es5_component(node)) {
			s.start(node)
		}
		return
	}
	if s.class < 0 {
		return
	}
	match typ {
		.property {
			key := rh_child(t, node, .key)
			if t.nodes[node].parent == s.class && rea_is_static_key(t, node, key) {
				s.properties << key
			}
		}
		.method_definition, .property_definition {
			key := rh_child(t, node, .key)
			if rea_is_static_member(t, node) {
				s.in_static = true
			} else if rea_is_static_key(t, node, key) {
				s.properties << key
			}
		}
		.member_expression {
			property := rh_child(t, node, .property)
			if s.in_static || !rh_is(t, rh_child(t, node, .object), .this_expression)
				|| !rea_is_static_key(t, node, property) {
				return
			}
			if rea_is_assignment_left(t, node) {
				s.properties << property
			} else {
				s.use(property)
			}
		}
		.variable_declarator {
			id := rh_child(t, node, .id)
			if s.in_static || !rh_is(t, rh_child(t, node, .init), .this_expression)
				|| rea_typ(t, id) != .object_pattern {
				return
			}
			for property in t.list(id, .properties) or { []int{} } {
				key := rh_child(t, property, .key)
				if rea_typ(t, property) == .property && rea_is_static_key(t, property, key) {
					s.use(key)
				}
			}
		}
		else {}
	}
}

fn (mut c Checker) lint_react_no_unused_class_component_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut s := RnucState{
		f: f
		t: t
	}
	for step in t.steps() {
		if !step.leave {
			stats.checked++
			s.enter(step.node)
			continue
		}
		typ := rea_typ(t, step.node)
		if typ in [.method_definition, .property_definition] {
			s.in_static = false
		} else if s.class >= 0 && (typ == .class_declaration || step.node == s.class) {
			s.finish()
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(t, it.node)
		message_id: if it.class_name == '' { 'unused' } else { 'unusedWithClass' }
		data:       {
			'name':      it.name
			'className': it.class_name
		}
	})
}
