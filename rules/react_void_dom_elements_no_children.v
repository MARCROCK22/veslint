module rules

import time

// Port of the `react/void-dom-elements-no-children` rule of eslint-plugin-react 7.37.5 (no options): an
// element like `br` has no children.

const rvde_messages = {
	'noChildrenInVoidEl': 'Void DOM element <{{element}} /> cannot receive children.'
}

const rvde_elements = ['area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'keygen', 'link',
	'menuitem', 'meta', 'param', 'source', 'track', 'wbr']

const rvde_props = ['children', 'dangerouslySetInnerHTML']

fn (mut c Checker) lint_react_void_dom_elements_no_children(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut element := ''
		mut has_children := false
		mut has_prop := false
		if t.typ(node) == .jsx_element {
			element = rea_element_name(t, node)
			if element !in rvde_elements {
				continue
			}
			has_children = rea_children(t, node).len > 0
			has_prop = jau_attributes(t, rh_child(t, node, .opening_element)).any(rh_name(t, rh_child(t,
				it, .name)) in rvde_props)
		} else if t.typ(node) == .call_expression {
			arguments := rea_arguments(t, node)
			if arguments.len < 2 {
				continue
			}
			element = rea_string_value(t, arguments[0]) or { continue }
			if element !in rvde_elements || t.typ(arguments[1]) != .object_expression
				|| !f.is_create_element(node) {
				continue
			}
			has_children = arguments.len > 2
			has_prop = rvde_props.any(rea_find_property(t, arguments[1], it) >= 0)
		} else {
			continue
		}
		stats.checked++
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noChildrenInVoidEl'
			data:       {
				'element': element
			}
		}
		if has_children {
			findings << finding
		}
		if has_prop {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
