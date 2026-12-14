module rules

import time

// Port of the `react/jsx-no-undef` rule of eslint-plugin-react 7.37.5: the component of an element is
// declared.

const rjud_messages = {
	'undefined': "'{{identifier}}' is not defined."
}

fn (mut c Checker) lint_react_jsx_no_undef(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow_globals := rea_flag(rea_options(c.rule_options(react_jsx_no_undef)), 'allowGlobals', false)
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		mut identifier := rh_child(t, node, .name)
		match t.typ(identifier) {
			.jsx_identifier {
				if rea_is_dom_component(t, node) {
					continue
				}
			}
			.jsx_member_expression {
				for rh_is(t, identifier, .jsx_member_expression) {
					identifier = rh_child(t, identifier, .object)
				}
			}
			else {
				continue
			}
		}

		name := rh_name(t, identifier)
		if name == 'this' || f.rjud_is_declared(identifier, name, allow_globals) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, identifier)
			message_id: 'undefined'
			data:       {
				'identifier': name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rjud_is_declared: a scope up to the one of the module has the variable (up to the global one in a
// script, or with the option), or the first child of the last scope, or the first child of that one.
fn (f &ReaFile) rjud_is_declared(node int, name string, allow_globals bool) bool {
	mut scope := f.scope_of(node)
	for {
		if _ := f.tree.set_get(scope, name) {
			return true
		}
		kind := f.tree.scopes[scope].kind
		if kind == .global || (kind == .esmodule && !allow_globals) {
			break
		}
		scope = f.upper(scope)
	}
	for _ in 0 .. 2 {
		children := f.tree.scopes[scope].children
		if children.len == 0 {
			break
		}
		scope = children[0]
		if _ := f.tree.set_get(scope, name) {
			return true
		}
	}
	return false
}
