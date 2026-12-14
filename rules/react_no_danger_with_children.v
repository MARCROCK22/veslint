module rules

import time

// Port of the `react/no-danger-with-children` rule of eslint-plugin-react 7.37.5 (no options): an
// element with `dangerouslySetInnerHTML` has no children.

const rndc_messages = {
	'dangerWithChildren': 'Only set one of `children` or `props.dangerouslySetInnerHTML`'
}

// rndc_object_has is findObjectProp: an object literal has a prop, also in the variables it spreads.
fn (f &ReaFile) rndc_object_has(node int, name string, seen []string) bool {
	t := f.t
	for property in t.list(node, .properties) or { return false } {
		if t.typ(property) == .property {
			if rh_name(t, rh_child(t, property, .key)) == name {
				return true
			}
		} else if t.typ(property) == .spread_element {
			spread := rh_name(t, rh_child(t, property, .argument))
			init := rh_child(t, f.first_definition(node, spread), .init)
			if init < 0 || spread in seen {
				continue
			}
			mut next := seen.clone()
			next << spread
			if f.rndc_object_has(init, name, next) {
				return true
			}
		}
	}
	return false
}

// rndc_element_has is findJsxProp.
fn (f &ReaFile) rndc_element_has(element int, name string) bool {
	t := f.t
	for attribute in jau_attributes(t, rh_child(t, element, .opening_element)) {
		if t.typ(attribute) == .jsx_spread_attribute {
			spread := rh_name(t, rh_child(t, attribute, .argument))
			init := rh_child(t, f.first_definition(element, spread), .init)
			if init >= 0 && f.rndc_object_has(init, name, []) {
				return true
			}
		} else if rh_name(t, rh_child(t, attribute, .name)) == name {
			return true
		}
	}
	return false
}

fn (mut c Checker) lint_react_no_danger_with_children(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut found := false
		if t.typ(node) == .jsx_element {
			stats.checked++
			children := rea_children(t, node)
			// A line break is no child.
			has_children := (children.len > 0 && !(rea_is_text(t, children[0])
				&& rea_is_multiline(t, children[0]) && rea_is_blank(rea_child_value(t, children[0]))))
				|| f.rndc_element_has(node, 'children')
			found = has_children && f.rndc_element_has(node, 'dangerouslySetInnerHTML')
		} else if t.typ(node) == .call_expression {
			arguments := rea_arguments(t, node)
			callee := rh_child(t, node, .callee)
			if arguments.len < 2 || !rh_is(t, callee, .member_expression)
				|| rh_name(t, rh_child(t, callee, .property)) != 'createElement' {
				continue
			}
			stats.checked++
			mut props := arguments[1]
			if t.typ(props) == .identifier {
				init := rh_child(t, f.first_definition(node, rh_name(t, props)), .init)
				if init >= 0 {
					props = init
				}
			}
			found = f.rndc_object_has(props, 'dangerouslySetInnerHTML', [])
				&& (arguments.len > 2 || f.rndc_object_has(props, 'children', []))
		}
		if found {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'dangerWithChildren'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
