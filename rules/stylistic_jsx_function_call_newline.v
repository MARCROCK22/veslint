module rules

import json2
import time

// Port of the `@stylistic/jsx-function-call-newline` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (`always` or `multiline`) and its fixes: the line breaks around an element that is an
// argument of a call.

const sjfc_messages = {
	'missingLineBreak': 'Missing line break around JSX'
}

// sjfc_always tells whether the option is `always`.
fn sjfc_always(options []json2.Any) !bool {
	return sty_option_string(options, 0, 'multiline') == 'always'
}

fn (mut c Checker) lint_stylistic_jsx_function_call_newline(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	always := sjfc_always(c.rule_options(stylistic_jsx_function_call_newline))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || t.typ(step.node) !in [.call_expression, .new_expression] {
			continue
		}
		for node in rea_arguments(t, step.node) {
			if !rea_is_jsx(t, node) {
				continue
			}
			stats.checked++
			if !always && !rea_is_multiline(t, node) {
				continue
			}
			previous := f.tokens.before(f.start(node), false) or { continue }
			next := f.tokens.after(f.end(node), false) or { continue }
			needs_opening := rea_line_of(t, previous.end) == rea_start_line(t, node)
			needs_closing := f.value_of(next) != ','
				&& rea_end_line(t, node) == rea_line_of(t, next.end)
			if needs_opening || needs_closing {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'missingLineBreak'
					has_fix:    true
					fix:        f.line_breaks_fix(node, needs_opening, needs_closing)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
