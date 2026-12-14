module rules

import time

// Port of the `react/jsx-fragments` rule of eslint-plugin-react 7.37.5: fragments are written `<>`, or
// `<React.Fragment>`.

const rjfg_messages = {
	'fragmentsNotSupported': 'Fragments are only supported starting from React v16.2. Please disable the `react/jsx-fragments` rule in `eslint` settings or upgrade your version of React.'
	'preferPragma':          'Prefer {{react}}.{{fragment}} over fragment shorthand'
	'preferFragment':        'Prefer fragment shorthand over {{react}}.{{fragment}}'
}

// rjfg_is_fragment is refersToReactFragment: the variable comes from the pragma, or from
// `require('react')`.
fn (f &ReaFile) rjfg_is_fragment(node int, name string, fragment string) bool {
	t := f.t
	init := f.value_of_variable(node, name)
	if init < 0 {
		return false
	}
	if t.typ(init) == .identifier {
		return rh_name(t, init) == f.pragma
	}
	if t.typ(init) == .member_expression {
		object := rh_child(t, init, .object)
		property := rh_child(t, init, .property)
		return rh_is(t, object, .identifier) && rh_name(t, object) == f.pragma
			&& rh_is(t, property, .identifier) && rh_name(t, property) == fragment
	}
	arguments := rea_arguments(t, init)
	return rh_name(t, rh_child(t, init, .callee)) == 'require' && arguments.len > 0
		&& rea_string_value(t, arguments[0]) or { '' } == 'react'
}

fn (mut c Checker) lint_react_jsx_fragments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	shorthand := rea_first_text(c.rule_options(react_jsx_fragments), 'syntax') == 'syntax'
	fragment := c.rea_fragment_pragma() or { return [] }
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	long_name := '${f.pragma}.${fragment}'
	mut fragment_names := [long_name]
	for statement in t.list(t.root, .body) or { []int{} } {
		if t.typ(statement) != .import_declaration
			|| rea_string_value(t, rh_child(t, statement, .source)) or { '' } != 'react' {
			continue
		}
		for specifier in t.list(statement, .specifiers) or { []int{} } {
			if rh_name(t, rh_child(t, specifier, .imported)) == fragment {
				fragment_names << rh_name(t, rh_child(t, specifier, .local))
			}
		}
	}
	supported := f.version_at_least(16, 2, 0)
	data := {
		'react':    f.pragma
		'fragment': fragment
	}
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		stats.checked++
		is_element := t.typ(node) == .jsx_element
		opening := rh_child(t, node, if is_element { .opening_element } else { .opening_fragment })
		closing := rh_child(t, node, if is_element { .closing_element } else { .closing_fragment })
		if is_element {
			name := jau_element_type(t, opening)
			if name !in fragment_names && !f.rjfg_is_fragment(node, name, fragment) {
				continue
			}
		}
		if !supported {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'fragmentsNotSupported'
			}
			continue
		}
		if is_element != shorthand || (is_element && jau_attributes(t, opening).len > 0) {
			continue
		}
		children := if closing < 0 {
			''
		} else {
			t.src[t.nodes[opening].end..t.nodes[closing].start]
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if is_element { 'preferFragment' } else { 'preferPragma' }
			data:       data
			has_fix:    true
			fix:        Fix{
				start: t.nodes[node].start
				end:   t.nodes[node].end
				text:  if is_element {
					'<>${children}</>'
				} else {
					'<${long_name}>${children}</${long_name}>'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
