module rules

import json2
import time

// Port of the `@stylistic/jsx-first-prop-new-line` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (`always`, `never`, `multiline`, `multiline-multiprop` or `multiprop`) and its fixes: the
// first prop of an element is on a line of its own, or on the one of the name.

const sjfp_messages = {
	'propOnNewLine':  'Property should be placed on a new line'
	'propOnSameLine': 'Property should be placed on the same line as the component declaration'
}

fn sjfp_mode(options []json2.Any) !string {
	return sty_option_string(options, 0, 'multiline-multiprop')
}

fn (mut c Checker) lint_stylistic_jsx_first_prop_new_line(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mode := sjfp_mode(c.rule_options(stylistic_jsx_first_prop_new_line))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		attributes := jau_attributes(t, node)
		multiline := rea_is_multiline(t, node)
		name_end := t.nodes[rh_child(t, node, .name)].end
		if (mode == 'multiline' && multiline)
			|| (mode == 'multiline-multiprop' && multiline && attributes.len > 1)
			|| (mode == 'multiprop' && attributes.len > 1) || mode == 'always' {
			if attributes.len == 0
				|| rea_start_line(t, attributes[0]) != rea_start_line(t, node) {
				continue
			}
			type_arguments := rh_child(t, node, .type_arguments)
			findings << Finding{
				stmt:       c.es_tree_position(t, attributes[0])
				message_id: 'propOnNewLine'
				has_fix:    true
				fix:        fix_replace_range(if type_arguments >= 0 {
					t.nodes[type_arguments].end
				} else {
					name_end
				}, t.nodes[attributes[0]].start, '\n')
			}
		} else if (mode == 'never' && attributes.len > 0)
			|| (mode == 'multiprop' && multiline && attributes.len <= 1) {
			if attributes.len == 0 {
				// ESLint throws: it reads the place of a prop that is not there.
				return []
			}
			if rea_start_line(t, node) < rea_start_line(t, attributes[0]) {
				findings << Finding{
					stmt:       c.es_tree_position(t, attributes[0])
					message_id: 'propOnSameLine'
					has_fix:    true
					fix:        fix_replace_range(name_end, t.nodes[attributes[0]].start, ' ')
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
