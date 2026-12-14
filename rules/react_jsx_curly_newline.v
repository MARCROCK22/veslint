module rules

import time

// Port of the `react/jsx-curly-newline` rule of eslint-plugin-react 7.37.5: the line breaks inside the
// curly braces of an expression.

const rjcn_messages = {
	'expectedBefore':   "Expected newline before '}'."
	'expectedAfter':    "Expected newline after '{'."
	'unexpectedBefore': "Unexpected newline before '}'."
	'unexpectedAfter':  "Unexpected newline after '{'."
}

fn (mut c Checker) lint_react_jsx_curly_newline(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_curly_newline)
	default_mode := if rea_first_text(options, 'consistent') == 'never' {
		'forbid'
	} else {
		'consistent'
	}
	multiline := rea_text_option(rea_options(options), 'multiline', default_mode)
	singleline := rea_text_option(rea_options(options), 'singleline', default_mode)
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_expression_container {
			continue
		}
		stats.checked++
		start := t.nodes[node].start
		end := t.nodes[node].end
		first := f.tokens.after(start + 1, false) or { continue }
		last := f.tokens.before(end - 1, false) or { continue }
		left_break := rea_line_of(t, start + 1) != rea_line_of(t, first.start)
		right_break := rea_line_of(t, last.end) != rea_line_of(t, end - 1)
		mode := if rea_is_multiline(t, rh_child(t, node, .expression)) {
			multiline
		} else {
			singleline
		}
		needed := match mode {
			'forbid' { false }
			'require' { true }
			else { left_break }
		}
		if left_break != needed {
			// A comment next to the brace stays: there is no fix.
			findings << Finding{
				stmt:       c.position_range(start, start + 1)
				message_id: if needed { 'expectedAfter' } else { 'unexpectedAfter' }
				has_fix:    needed || rea_is_blank(t.src[start + 1..first.start])
				fix:        Fix{
					start: start + 1
					end:   if needed { start + 1 } else { first.start }
					text:  if needed { '\n' } else { '' }
				}
			}
		}
		if right_break != needed {
			findings << Finding{
				stmt:       c.position_range(end - 1, end)
				message_id: if needed { 'expectedBefore' } else { 'unexpectedBefore' }
				has_fix:    needed || rea_is_blank(t.src[last.end..end - 1])
				fix:        Fix{
					start: if needed { end - 1 } else { last.end }
					end:   end - 1
					text:  if needed { '\n' } else { '' }
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
