module rules

import time

// Port of the `react/jsx-closing-tag-location` rule of eslint-plugin-react 7.37.5: the closing tag of an
// element of several lines is aligned with the opening one, or with its line.

const rjcl_messages = {
	'onOwnLine':        'Closing tag of a multiline JSX expression must be on its own line.'
	'matchIndent':      'Expected closing tag to match indentation of opening.'
	'alignWithOpening': 'Expected closing tag to be aligned with the line containing the opening tag'
}

fn (mut c Checker) lint_react_jsx_closing_tag_location(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_closing_tag_location)
	location := rea_text_option(rea_options(options), 'location', rea_first_text(options,
		'tag-aligned'))
	line_aligned := location == 'line-aligned'
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.jsx_closing_element, .jsx_closing_fragment] {
			continue
		}
		stats.checked++
		element := t.nodes[node].parent
		mut opening := rh_child(t, element, .opening_element)
		if opening < 0 {
			opening = rh_child(t, element, .opening_fragment)
		}
		opening_line, opening_column := t.line_column(t.nodes[opening].start)
		line, column := t.line_column(t.nodes[node].start)
		if opening_line == line {
			continue
		}
		expected := if line_aligned {
			rea_leading_space(rea_line_text(t, opening_line)).runes().len
		} else {
			opening_column
		}
		if column == expected {
			continue
		}
		first := f.is_first_in_line(node)
		indent := rea_spaces(expected)
		start := t.nodes[node].start
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if !first {
				'onOwnLine'
			} else if line_aligned {
				'alignWithOpening'
			} else {
				'matchIndent'
			}
			has_fix:    true
			fix:        Fix{
				start: if first { t.line_starts[line - 1] } else { start }
				end:   start
				text:  if first { indent } else { '\n${indent}' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
