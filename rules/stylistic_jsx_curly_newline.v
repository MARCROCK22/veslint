module rules

import json2
import time

// Port of the `@stylistic/jsx-curly-newline` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`consistent`, `never`, or `multiline` and `singleline`) and its fixes: the line breaks inside the
// curly braces of an expression.

const sjcn_messages = {
	'expectedBefore':   "Expected newline before '}'."
	'expectedAfter':    "Expected newline after '{'."
	'unexpectedBefore': "Unexpected newline before '}'."
	'unexpectedAfter':  "Unexpected newline after '{'."
}

// SjcnOptions: `consistent`, `require` or `forbid`.
struct SjcnOptions {
	multiline  string
	singleline string
}

fn sjcn_options(options []json2.Any) !SjcnOptions {
	given := sty_option_object(options, 0)
	both := if sty_option_string(options, 0, 'consistent') == 'never' {
		'forbid'
	} else {
		'consistent'
	}
	return SjcnOptions{
		multiline:  rea_text_option(given, 'multiline', both)
		singleline: rea_text_option(given, 'singleline', both)
	}
}

fn (mut c Checker) lint_stylistic_jsx_curly_newline(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjcn_options(c.rule_options(stylistic_jsx_curly_newline))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_expression_container {
			continue
		}
		stats.checked++
		// The two braces, and the tokens next to them inside.
		left := f.start(node) + 1
		right := f.end(node) - 1
		first := f.tokens.after(left, false) or { continue }
		last := f.tokens.before(right, false) or { continue }
		left_break := rea_line_of(t, left) != rea_line_of(t, first.start)
		right_break := rea_line_of(t, last.end) != rea_line_of(t, right)
		mode := if rea_is_multiline(t, rh_child(t, node, .expression)) {
			options.multiline
		} else {
			options.singleline
		}
		needed := match mode {
			'forbid' { false }
			'require' { true }
			else { left_break }
		}
		if left_break != needed {
			findings << Finding{
				stmt:       c.position_range(left - 1, left)
				message_id: if needed { 'expectedAfter' } else { 'unexpectedAfter' }
				has_fix:    needed || !f.tokens.comments_exist_between(left, first.start)
				fix:        if needed {
					fix_replace_range(left, left, '\n')
				} else {
					fix_replace_range(left, first.start, '')
				}
			}
		}
		if right_break != needed {
			findings << Finding{
				stmt:       c.position_range(right, right + 1)
				message_id: if needed { 'expectedBefore' } else { 'unexpectedBefore' }
				has_fix:    needed || !f.tokens.comments_exist_between(last.end, right)
				fix:        if needed {
					fix_replace_range(right, right, '\n')
				} else {
					fix_replace_range(last.end, right, '')
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
