module rules

import estree
import time

// Port of the `react/no-adjacent-inline-elements` rule of eslint-plugin-react 7.37.5 (no options): two
// inline elements next to each other have white space between them.

const rnai_messages = {
	'inlineElement': 'Child elements which render as inline HTML elements should be separated by a space or wrapped in block level elements.'
}

const rnai_inline = ['a', 'b', 'big', 'i', 'small', 'tt', 'abbr', 'acronym', 'cite', 'code', 'dfn',
	'em', 'kbd', 'strong', 'samp', 'time', 'var', 'bdo', 'br', 'img', 'map', 'object', 'q', 'script',
	'span', 'sub', 'sup', 'button', 'input', 'label', 'select', 'textarea']

// rnai_is_inline is isInline; an error is an exception of the rule (a call without arguments, a
// hole of an array).
fn rnai_is_inline(t &estree.EsTree, node int) !bool {
	if node < 0 {
		return error("Cannot read properties of null (reading 'type')")
	}
	match t.typ(node) {
		.literal {
			text := rea_value_or_null(t, node)
			return rea_leading_space(text) == '' && rea_trailing_space(text) == ''
		}
		.jsx_element {
			return rea_element_name(t, node) in rnai_inline
		}
		.call_expression {
			arguments := rea_arguments(t, node)
			if arguments.len == 0 {
				return error("Cannot read properties of undefined (reading 'value')")
			}
			return rea_string_value(t, arguments[0]) or { '' } in rnai_inline
		}
		else {
			return false
		}
	}
}

fn (mut c Checker) lint_react_no_adjacent_inline_elements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut children := []int{}
		if t.typ(node) == .jsx_element {
			children = rea_children(t, node)
		} else if t.typ(node) == .call_expression {
			arguments := rea_arguments(t, node)
			if arguments.len < 3 || !f.is_create_element(node) {
				continue
			}
			children = t.list(arguments[2], .elements) or { continue }
		} else {
			continue
		}
		stats.checked++
		mut previous := false
		for child in children {
			current := rnai_is_inline(t, child) or { return [] }
			if previous && current {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'inlineElement'
				}
				break
			}
			previous = current
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
