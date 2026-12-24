module rules

import json2
import time

// Port of the `@stylistic/jsx-closing-bracket-location` rule of @stylistic/eslint-plugin 6.1.1, with
// its options (a location, `location`, or `nonEmpty` and `selfClosing`) and its fixes: where the
// closing bracket of an opening tag is.

const sjcbl_messages = {
	'bracketLocation': 'The closing bracket must be {{location}}{{details}}'
}

const sjcbl_locations = {
	'after-props':   'placed after the last prop'
	'after-tag':     'placed after the opening tag'
	'props-aligned': 'aligned with the last prop'
	'tag-aligned':   'aligned with the opening tag'
	'line-aligned':  'aligned with the line containing the opening tag'
}

// SjcblOptions: a location is '' for `false`.
struct SjcblOptions {
	non_empty    string
	self_closing string
}

fn sjcbl_options(options []json2.Any) !SjcblOptions {
	given := sty_option_object(options, 0)
	both := if value := given['location'] {
		rea_json_string(value)
	} else {
		sty_option_string(options, 0, 'tag-aligned')
	}
	return SjcblOptions{
		non_empty:    rea_json_string(given['nonEmpty'] or { json2.Any(both) })
		self_closing: rea_json_string(given['selfClosing'] or { json2.Any(both) })
	}
}

fn (mut c Checker) lint_stylistic_jsx_closing_bracket_location(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjcbl_options(c.rule_options(stylistic_jsx_closing_bracket_location))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		closes := t.flag(node, .self_closing) or { false }
		mut bracket := f.end(node) - 1
		if closes {
			slash := f.tokens.before(bracket, false) or { continue }
			bracket = slash.start
		}
		name := rh_child(t, node, .name)
		attributes := jau_attributes(t, node)
		last := if attributes.len > 0 { attributes.last() } else { -1 }
		closing_line, closing_column := t.line_column(bracket)
		opening_line, opening_column := t.line_column(f.start(node))
		opening_text := rea_line_text(t, opening_line)
		// getExpectedLocation
		mut location := if last < 0 {
			'after-tag'
		} else if opening_line == rea_end_line(t, last) {
			'after-props'
		} else if closes {
			options.self_closing
		} else {
			options.non_empty
		}
		if location == '' {
			continue
		}
		same_indentation := location != 'tag-aligned'
			|| opening_text.starts_with('\t') == rea_line_text(t, closing_line).starts_with('\t')
		// A comment between the last prop (or the name) and the bracket: what should be next to them
		// is aligned with the line instead.
		content_end := if last < 0 { f.end(name) } else { f.end(last) }
		comments := f.tokens.comments_inside(f.start(node), f.end(node))
		has_trailing_comment := comments.len > 0 && comments.last().start > content_end
		if location in ['after-props', 'after-tag'] {
			line := if last < 0 { rea_start_line(t, name) } else { rea_end_line(t, last) }
			if line == closing_line {
				continue
			}
			if has_trailing_comment {
				location = 'line-aligned'
			}
		}
		// getCorrectColumn
		correct := match location {
			'props-aligned' { rea_column_of(t, f.start(last)) }
			'tag-aligned' { opening_column }
			'line-aligned' { rea_leading_space(opening_text).runes().len }
			else { -1 }
		}
		if correct == closing_column && same_indentation {
			continue
		}
		mut details := ''
		mut fix_start := content_end
		mut text := if closes { '/>' } else { '>' }
		if correct >= 0 {
			next_line := if last >= 0 && rea_end_line(t, last) == closing_line {
				' on the next line'
			} else {
				''
			}
			details = ' (expected column ${correct + 1}${next_line})'
			// getIndentation
			mut indentation := rea_leading_space(if location == 'props-aligned' {
				rea_line_text(t, rea_start_line(t, last))
			} else {
				opening_text
			})
			width := indentation.runes().len
			if width + 1 < correct {
				indentation += rea_spaces(correct - width)
			}
			text = '\n${indentation}${text}'
			if has_trailing_comment {
				fix_start = comments.last().end
			}
		} else if location == 'after-tag' {
			text = ' ${text}'
		}
		findings << Finding{
			stmt:       rea_point(bracket)
			message_id: 'bracketLocation'
			data:       {
				'location': sjcbl_locations[location]
				'details':  details
			}
			has_fix:    true
			fix:        fix_replace_range(fix_start, f.end(node), text)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
