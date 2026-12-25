module rules

import json2
import time

// Port of the `@stylistic/jsx-closing-tag-location` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (`tag-aligned` or `line-aligned`) and its fixes: the closing tag of an element of several
// lines is aligned with the opening one, or with its line.

const sjctl_messages = {
	'onOwnLine':        'Closing tag of a multiline JSX expression must be on its own line.'
	'matchIndent':      'Expected closing tag to match indentation of opening.'
	'alignWithOpening': 'Expected closing tag to be aligned with the line containing the opening tag'
}

// sjctl_line_aligned tells whether the option is `line-aligned`.
fn sjctl_line_aligned(options []json2.Any) !bool {
	return sty_option_string(options, 0, 'tag-aligned') == 'line-aligned'
}

fn (mut c Checker) lint_stylistic_jsx_closing_tag_location(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	line_aligned := sjctl_line_aligned(c.rule_options(stylistic_jsx_closing_tag_location))!
	f := c.sjx_file(root, abs_path) or { return [] }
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
		opening := rh_child(t, element, if rh_is(t, element, .jsx_fragment) {
			.opening_fragment
		} else {
			.opening_element
		})
		opening_line, opening_column := t.line_column(f.start(opening))
		line, column := t.line_column(f.start(node))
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
		start := f.start(node)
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
			fix:        if first {
				fix_replace_range(rea_line_start(t, start), start, indent)
			} else {
				fix_replace_range(start, start, '\n${indent}')
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
