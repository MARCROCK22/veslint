module rules

import json2
import time

// Port of the `react/jsx-closing-bracket-location` rule of eslint-plugin-react 7.37.5: where the closing
// bracket of an opening tag is.

const rjcb_messages = {
	'bracketLocation': 'The closing bracket must be {{location}}{{details}}'
}

const rjcb_locations = {
	'after-props':   'placed after the last prop'
	'after-tag':     'placed after the opening tag'
	'props-aligned': 'aligned with the last prop'
	'tag-aligned':   'aligned with the opening tag'
	'line-aligned':  'aligned with the line containing the opening tag'
}

// rjcb_option is the location of an option, '' for false.
fn rjcb_option(options []json2.Any, key string) string {
	given := rea_options(options)
	if location := given['location'] {
		if location is bool && key !in given {
			return '' // `location: undefined` in a comment (js_hidden_defaults)
		}
	}
	default_value := rea_text_option(given, 'location', rea_first_text(options, 'tag-aligned'))
	return rea_json_string(given[key] or { json2.Any(default_value) })
}

fn (mut c Checker) lint_react_jsx_closing_bracket_location(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_closing_bracket_location)
	non_empty := rjcb_option(options, 'nonEmpty')
	self_closing := rjcb_option(options, 'selfClosing')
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
		end := t.nodes[node].end
		closes := t.flag(node, .self_closing) or { false }
		mut bracket := end - 1
		if closes {
			slash := f.tokens.before(bracket, false) or { continue }
			bracket = slash.start
		}
		name := rh_child(t, node, .name)
		attributes := jau_attributes(t, node)
		last := if attributes.len > 0 { attributes.last() } else { -1 }
		line, column := t.line_column(bracket)
		opening_line, opening_column := t.line_column(t.nodes[node].start)
		location := if last < 0 {
			'after-tag'
		} else if opening_line == rea_end_line(t, last) {
			'after-props'
		} else if closes {
			self_closing
		} else {
			non_empty
		}
		opening_text := rea_line_text(t, opening_line)
		mut correct := -1
		match location {
			'after-tag' {
				if rea_start_line(t, name) == line {
					continue
				}
			}
			'after-props' {
				if rea_end_line(t, last) == line {
					continue
				}
			}
			'props-aligned' {
				correct = rea_column_of(t, t.nodes[last].start)
			}
			'tag-aligned' {
				correct = opening_column
			}
			'line-aligned' {
				correct = rea_leading_space(opening_text).runes().len
			}
			else {
				continue
			}
		}

		if correct == column && (location != 'tag-aligned'
			|| opening_text.starts_with('\t') == rea_line_text(t, line).starts_with('\t')) {
			continue
		}
		mut details := ''
		mut text := if closes { '/>' } else { '>' }
		if correct >= 0 {
			next_line := if rea_end_line(t, last) == line { ' on the next line' } else { '' }
			details = ' (expected column ${correct + 1}${next_line})'
			mut indent := rea_leading_space(if location == 'props-aligned' {
				rea_line_text(t, rea_start_line(t, last))
			} else {
				opening_text
			})
			width := indent.runes().len
			if width + 1 < correct {
				indent += rea_spaces(correct - width)
			}
			text = '\n${indent}${text}'
		} else if location == 'after-tag' {
			text = ' ${text}'
		}
		findings << Finding{
			stmt:       rea_point(bracket)
			message_id: 'bracketLocation'
			data:       {
				'location': rjcb_locations[location]
				'details':  details
			}
			has_fix:    true
			fix:        Fix{
				start: if last < 0 { t.nodes[name].end } else { t.nodes[last].end }
				end:   end
				text:  text
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
