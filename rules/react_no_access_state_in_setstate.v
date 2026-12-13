module rules

import time

// Port of the `react/no-access-state-in-setstate` rule of eslint-plugin-react 7.37.5: the first
// argument of `setState` does not read `this.state`.

const rnas_messages = {
	'useCallback': 'Use callback in setState when referencing the previous state.'
}

// RnasMethod is a method that reads the state: its name, '' for undefined, and the node to report.
struct RnasMethod {
	name string
	node int
}

struct RnasVariable {
	name  string
	scope int
	node  int
}

struct RnasState {
	f &ReaFile
mut:
	methods   []RnasMethod
	variables []RnasVariable
	reports   []int
}

// is_first_argument is isFirstArgumentInSetStateCall of a node above `node`.
fn (s &RnasState) is_first_argument(call int, node int) bool {
	t := s.f.t
	if rea_typ(t, call) != .call_expression
		|| !rea_is_this_member(t, rh_child(t, call, .callee), 'setState') {
		return false
	}
	mut at := node
	for at >= 0 && t.nodes[at].parent != call {
		at = t.nodes[at].parent
	}
	arguments := t.list(call, .arguments) or { []int{} }
	return if arguments.len > 0 { arguments[0] == at } else { at < 0 }
}

fn (s &RnasState) is_in_class(node int) bool {
	return s.f.parent_es6_component(node) >= 0 || s.f.parent_es5_component(node) >= 0
}

fn (mut s RnasState) check_call(node int) {
	t := s.f.t
	if !s.is_in_class(node) {
		return
	}
	name := rh_name(t, rh_child(t, node, .callee))
	if name != '' {
		for method in s.methods.clone() {
			if method.name != name {
				continue
			}
			mut at := t.nodes[node].parent
			for rea_typ(t, at) != .program {
				if rea_typ(t, at) == .method_definition {
					s.methods << RnasMethod{rh_name(t, rh_child(t, at, .key)), method.node}
					break
				}
				at = t.nodes[at].parent
			}
		}
	}
	mut at := t.nodes[node].parent
	for rea_typ(t, at) != .program {
		if s.is_first_argument(at, node) {
			for method in s.methods {
				if method.name == name {
					s.reports << method.node
				}
			}
			break
		}
		at = t.nodes[at].parent
	}
}

fn (mut s RnasState) check_member(node int) {
	t := s.f.t
	if !rea_is_this_member(t, node, 'state') || !s.is_in_class(node) {
		return
	}
	mut at := node
	for rea_typ(t, at) != .program {
		if s.is_first_argument(at, node) {
			s.reports << node
			break
		}
		if rea_typ(t, at) == .method_definition {
			s.methods << RnasMethod{rh_name(t, rh_child(t, at, .key)), node}
			break
		}
		if rea_typ(t, at) == .function_expression {
			key := rh_child(t, t.nodes[at].parent, .key)
			if key >= 0 {
				s.methods << RnasMethod{rh_name(t, key), node}
				break
			}
		}
		if rea_typ(t, at) == .variable_declarator {
			s.variables << RnasVariable{rh_name(t, rh_child(t, at, .id)), s.f.scope_of(node), node}
			break
		}
		at = t.nodes[at].parent
	}
}

fn (mut s RnasState) check_identifier(node int) {
	t := s.f.t
	name := rh_name(t, node)
	if !s.variables.any(it.name == name) {
		return
	}
	mut at := node
	for rea_typ(t, t.nodes[at].parent) == .binary_expression {
		at = t.nodes[at].parent
	}
	parent := t.nodes[at].parent
	if rh_child(t, parent, .value) != at && rh_child(t, parent, .object) != at {
		return
	}
	scope := s.f.scope_of(node)
	for rea_typ(t, at) != .program {
		if s.is_first_argument(at, node) {
			for variable in s.variables {
				if variable.name == name && variable.scope == scope {
					s.reports << variable.node
				}
			}
		}
		at = t.nodes[at].parent
	}
}

fn (mut s RnasState) check_pattern(node int) {
	t := s.f.t
	if !rh_is(t, rh_child(t, t.nodes[node].parent, .init), .this_expression) {
		return
	}
	for property in t.list(node, .properties) or { []int{} } {
		key := rh_child(t, property, .key)
		if rh_name(t, key) == 'state' {
			s.variables << RnasVariable{'state', s.f.scope_of(node), key}
		}
	}
}

fn (mut c Checker) lint_react_no_access_state_in_setstate(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut s := RnasState{
		f: f
	}
	for step in f.t.steps() {
		if step.leave {
			continue
		}
		stats.checked++
		match rea_typ(f.t, step.node) {
			.call_expression { s.check_call(step.node) }
			.member_expression { s.check_member(step.node) }
			.identifier { s.check_identifier(step.node) }
			.object_pattern { s.check_pattern(step.node) }
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return s.reports.map(Finding{
		stmt:       c.es_tree_position(f.t, it)
		message_id: 'useCallback'
	})
}
