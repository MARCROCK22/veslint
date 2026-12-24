module rules

import json2
import time

// Port of the `@stylistic/jsx-wrap-multilines` rule of @stylistic/eslint-plugin 6.1.1, with its
// options and its fixes: the parentheses around an element of several lines.

const sjwm_messages = {
	'missingParens':    'Missing parentheses around multilines JSX'
	'parensOnNewLines': 'Parentheses around JSX should be on separate lines'
}

// SjwmOptions is, for each place of an element, `parens`, `parens-new-line` or '' (off).
struct SjwmOptions {
	declaration    string
	assignment     string
	returned       string
	arrow          string
	condition      string
	logical        string
	prop           string
	property_value string
}

fn sjwm_options(options []json2.Any) !SjwmOptions {
	given := sty_option_object(options, 0)
	return SjwmOptions{
		declaration:    rjwm_option(given, 'declaration', 'parens')
		assignment:     rjwm_option(given, 'assignment', 'parens')
		returned:       rjwm_option(given, 'return', 'parens')
		arrow:          rjwm_option(given, 'arrow', 'parens')
		condition:      rjwm_option(given, 'condition', 'ignore')
		logical:        rjwm_option(given, 'logical', 'ignore')
		prop:           rjwm_option(given, 'prop', 'ignore')
		property_value: rjwm_option(given, 'propertyValue', 'ignore')
	}
}

// option_for ports checkJSXNode: the option of the place an element or a fragment is in, '' when it
// is off or the rule does not look at that place.
fn (o &SjwmOptions) option_for(f &SjxFile, node int) string {
	t := f.t
	parent := t.nodes[node].parent
	match rea_typ(t, parent) {
		.variable_declarator {
			return if rh_child(t, parent, .init) == node { o.declaration } else { '' }
		}
		.assignment_expression {
			return if rh_child(t, parent, .right) == node { o.assignment } else { '' }
		}
		.return_statement {
			return o.returned
		}
		.arrow_function_expression {
			return if rh_child(t, parent, .body) == node { o.arrow } else { '' }
		}
		.conditional_expression {
			if rh_child(t, parent, .test) == node {
				return ''
			}
			if o.condition != '' {
				return o.condition
			}
			outer := t.nodes[parent].parent
			if rh_is(t, outer, .variable_declarator) && rh_child(t, outer, .init) == parent {
				return o.declaration
			}
			if rh_is(t, outer, .assignment_expression) && rh_child(t, outer, .right) == parent {
				return o.assignment
			}
			return ''
		}
		.logical_expression {
			return if rh_child(t, parent, .right) == node { o.logical } else { '' }
		}
		.jsx_expression_container {
			return if rh_is(t, t.nodes[parent].parent, .jsx_attribute) { o.prop } else { '' }
		}
		.property {
			return if t.typ(node) == .jsx_element && rh_child(t, parent, .value) == node
				&& rh_is(t, t.nodes[parent].parent, .object_expression) {
				o.property_value
			} else {
				''
			}
		}
		else {
			return ''
		}
	}
}

// sjwm_wrap is the fix that puts an element without parentheses in lines of its own between them.
fn (f &SjxFile) sjwm_wrap(node int) Fix {
	t := f.t
	start := f.start(node)
	end := f.end(node)
	text := f.text(node)
	in_place := fix_replace_range(start, end, '(\n${text}\n)')
	before := f.tokens.before(start, false) or { return in_place }
	line := rea_start_line(t, node)
	if rea_line_of(t, before.end) >= line {
		return in_place
	}
	// The element starts a line: the parenthesis goes to the end of the one before, and what is
	// between them (comments) inside.
	is_tab := t.src[rea_line_start(t, start)..start].starts_with('\t')
	character := if is_tab { '\t' } else { ' ' }
	column := rea_column_of(t, start)
	indent := character.repeat(column)
	outer := column - if is_tab { 1 } else { 2 }
	mut between := js_trim(t.src[before.end..start])
	if between != '' {
		between = '${between}\n${indent}'
	}
	mut fix_end := end
	if after := f.tokens.after(end, false) {
		if f.value_of(after) in [';', '}'] {
			fix_end = after.start
		}
	}
	value := js_trim(f.value_of(before))
	space := if value in ['{', '['] { '' } else { ' ' }
	closing := character.repeat(if outer > 0 { outer } else { 0 })
	return fix_replace_range(before.start, fix_end,
		'${value}${space}(\n${indent}${between}${text}\n${closing})')
}

fn (mut c Checker) lint_stylistic_jsx_wrap_multilines(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjwm_options(c.rule_options(stylistic_jsx_wrap_multilines))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		stats.checked++
		option := options.option_for(f, node)
		if option == '' || !rea_is_multiline(t, node) {
			continue
		}
		if !f.is_parenthesized(node) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'missingParens'
				has_fix:    true
				fix:        if option == 'parens' {
					fix_replace_range(f.start(node), f.end(node), '(${f.text(node)})')
				} else {
					f.sjwm_wrap(node)
				}
			}
			continue
		}
		if option == 'parens' {
			continue
		}
		opening := f.tokens.before(f.start(node), false) or { continue }
		closing := f.tokens.after(f.end(node), false) or { continue }
		needs_opening := rea_line_of(t, opening.end) == rea_start_line(t, node)
		needs_closing := rea_line_of(t, closing.start) == rea_end_line(t, node)
		if needs_opening || needs_closing {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'parensOnNewLines'
				has_fix:    true
				fix:        f.line_breaks_fix(node, needs_opening, needs_closing)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
