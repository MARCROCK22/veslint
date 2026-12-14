module rules

import json2
import time

// Port of the `react/jsx-wrap-multilines` rule of eslint-plugin-react 7.37.5: the parentheses around an
// element of several lines.

const rjwm_messages = {
	'missingParens':    'Missing parentheses around multilines JSX'
	'extraParens':      'Expected no parentheses around multilines JSX'
	'parensOnNewLines': 'Parentheses around JSX should be on separate lines'
}

// rjwm_option is getOption: '' for an option that is off (`ignore` or false); true is `parens`.
fn rjwm_option(options map[string]json2.Any, key string, default_value string) string {
	value := options[key] or { json2.Any(default_value) }
	text := if value is bool {
		if value { 'parens' } else { '' }
	} else {
		rea_json_string(value)
	}
	return if text == 'ignore' { '' } else { text }
}

struct RjwmRule {
	f &ReaFile
mut:
	findings []Finding
}

fn (c &Checker) rjwm_report(mut r RjwmRule, node int, message_id string, fix Fix) {
	r.findings << Finding{
		stmt:       c.es_tree_position(r.f.t, node)
		message_id: message_id
		has_fix:    true
		fix:        fix
	}
}

// rjwm_check is check; an error is an exception of the rule.
fn (c &Checker) rjwm_check(mut r RjwmRule, node int, option string) ! {
	f := r.f
	t := f.t
	if option == '' || !rea_is_jsx(t, node) {
		return
	}
	text := f.text(node)
	start := t.nodes[node].start
	end := t.nodes[node].end
	parenthesized := f.is_parenthesized(node)
	if option == 'never' {
		if parenthesized {
			before := f.tokens.before(start, false) or { return }
			after := f.tokens.after(end, false) or { return }
			c.rjwm_report(mut r, node, 'extraParens', Fix{
				start: before.start
				end:   after.end
				text:  text
			})
		}
		return
	}
	if !rea_is_multiline(t, node) {
		return
	}
	if option == 'parens' {
		if !parenthesized {
			c.rjwm_report(mut r, node, 'missingParens', Fix{
				start: start
				end:   end
				text:  '(${text})'
			})
		}
		return
	}
	// parens-new-line
	if parenthesized {
		before := f.tokens.before(start, false) or { return }
		after := f.tokens.after(end, false) or { return }
		opening := rea_line_of(t, before.end) == rea_start_line(t, node)
		closing := rea_line_of(t, after.end) == rea_end_line(t, node)
		if opening || closing {
			c.rjwm_report(mut r, node, 'parensOnNewLines', Fix{
				start: start
				end:   end
				text:  if opening { '\n' } else { '' } + text + if closing { '\n' } else { '' }
			})
		}
		return
	}
	before := f.tokens.before(start, true) or {
		return error("Cannot read properties of null (reading 'loc')")
	}
	if rea_line_of(t, before.end) >= rea_start_line(t, node) {
		c.rjwm_report(mut r, node, 'missingParens', Fix{
			start: start
			end:   end
			text:  '(\n${text}\n)'
		})
		return
	}
	column := rea_column_of(t, start)
	if column == 1 {
		return error('Invalid count value: -1')
	}
	// The text of a comment loses its delimiters.
	value := f.token_value(before)
	mut fix_end := end
	if after := f.tokens.after(end, true) {
		if f.token_value(after) in [';', '}'] {
			fix_end = after.start
		}
	}
	space := if value in ['{', '['] { '' } else { ' ' }
	c.rjwm_report(mut r, node, 'missingParens', Fix{
		start: before.start
		end:   fix_end
		text:  '${js_trim(value)}${space}(\n${rea_spaces(column)}${text}\n${rea_spaces(column - 2)})'
	})
}

fn (mut c Checker) lint_react_jsx_wrap_multilines(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rea_options(c.rule_options(react_jsx_wrap_multilines))
	declaration := rjwm_option(options, 'declaration', 'parens')
	assignment := rjwm_option(options, 'assignment', 'parens')
	returned := rjwm_option(options, 'return', 'parens')
	arrow := rjwm_option(options, 'arrow', 'parens')
	condition := rjwm_option(options, 'condition', 'ignore')
	logical := rjwm_option(options, 'logical', 'ignore')
	prop := rjwm_option(options, 'prop', 'ignore')
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := RjwmRule{
		f: f
	}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut checked := []int{}
		mut option := ''
		match t.typ(node) {
			.variable_declarator, .assignment_expression {
				is_declaration := t.typ(node) == .variable_declarator
				option = if is_declaration { declaration } else { assignment }
				value := rh_child(t, node, if is_declaration { .init } else { .right })
				if condition == '' && rh_is(t, value, .conditional_expression) {
					checked << rh_child(t, value, .consequent)
					checked << rh_child(t, value, .alternate)
				} else {
					checked << value
				}
			}
			.return_statement {
				option = returned
				checked << rh_child(t, node, .argument)
			}
			.arrow_function_expression {
				option = arrow
				checked << rh_child(t, node, .body)
			}
			.conditional_expression {
				option = condition
				checked << rh_child(t, node, .consequent)
				checked << rh_child(t, node, .alternate)
			}
			.logical_expression {
				option = logical
				checked << rh_child(t, node, .right)
			}
			.jsx_attribute {
				option = prop
				value := rh_child(t, node, .value)
				if rh_is(t, value, .jsx_expression_container) {
					checked << rh_child(t, value, .expression)
				}
			}
			else {
				continue
			}
		}

		stats.checked++
		for item in checked {
			c.rjwm_check(mut r, item, option) or { return [] }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
