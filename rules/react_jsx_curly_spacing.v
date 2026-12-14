module rules

import json2
import time

// Port of the `react/jsx-curly-spacing` rule of eslint-plugin-react 7.37.5: the spaces inside the curly
// braces of props and children.

const rjcs_messages = {
	'noNewlineAfter':    "There should be no newline after '{{token}}'"
	'noNewlineBefore':   "There should be no newline before '{{token}}'"
	'noSpaceAfter':      "There should be no space after '{{token}}'"
	'noSpaceBefore':     "There should be no space before '{{token}}'"
	'spaceNeededAfter':  "A space is required after '{{token}}'"
	'spaceNeededBefore': "A space is required before '{{token}}'"
}

struct RjcsConfig {
	on              bool = true
	when            string
	allow_multiline bool
	object_literals string // '' until the last pass
}

// rjcs_config is normalizeConfig.
fn rjcs_config(given map[string]json2.Any, defaults RjcsConfig) RjcsConfig {
	spacing := given['spacing'] or { json2.Any('') }
	objects := if spacing is map[string]json2.Any {
		rea_text_option(spacing, 'objectLiterals', defaults.object_literals)
	} else {
		defaults.object_literals
	}
	return RjcsConfig{
		when:            rea_text_option(given, 'when', defaults.when)
		allow_multiline: rea_flag(given, 'allowMultiline', defaults.allow_multiline)
		object_literals: objects
	}
}

// rjcs_part is the configuration of `attributes` or of `children`.
fn rjcs_part(given map[string]json2.Any, key string, default_value bool, defaults RjcsConfig) RjcsConfig {
	value := given[key] or { json2.Any(default_value) }
	if value is bool && !value {
		return RjcsConfig{
			on: false
		}
	}
	own := if value is map[string]json2.Any { value } else { map[string]json2.Any{} }
	config := rjcs_config(own, defaults)
	return RjcsConfig{
		...config
		object_literals: if config.object_literals == '' {
			config.when
		} else {
			config.object_literals
		}
	}
}

fn rjcs_is_line_break(r rune) bool {
	return r in [`\n`, `\r`, rune(0x2028), rune(0x2029)]
}

// rjcs_trim removes the white space lines start with (`/^\s+/gm`) or end with (`/\s+$/gm`).
fn rjcs_trim(text string, at_start bool) string {
	runes := text.runes()
	mut out := []rune{cap: runes.len}
	mut i := 0
	for i < runes.len {
		if !is_js_space(runes[i]) {
			out << runes[i]
			i++
			continue
		}
		mut end := i
		for end < runes.len && is_js_space(runes[end]) {
			end++
		}
		if at_start {
			// From the first line start of the run on.
			for i < end && i > 0 && !rjcs_is_line_break(runes[i - 1]) {
				out << runes[i]
				i++
			}
		} else if end < runes.len {
			// Up to the last line break of the run.
			mut last := end - 1
			for last > i && !rjcs_is_line_break(runes[last]) {
				last--
			}
			out << runes[last..end]
		}
		i = end
	}
	return out.string()
}

struct RjcsRule {
	f &ReaFile
mut:
	findings []Finding
}

fn (mut r RjcsRule) rjcs_report(brace SourceToken, message_id string, start int, end int, text string) {
	r.findings << Finding{
		stmt:       rea_point(brace.start)
		message_id: message_id
		data:       {
			'token': r.f.t.src[brace.start..brace.end]
		}
		has_fix:    true
		fix:        Fix{
			start: start
			end:   end
			text:  text
		}
	}
}

// rjcs_check_start reports the space after the opening brace.
fn (mut r RjcsRule) rjcs_check_start(brace SourceToken, next SourceToken, always bool, allow_multiline bool) {
	f := r.f
	spaced := f.space_between(brace.end, next.start)
	multiline := rea_line_of(f.t, brace.end) != rea_line_of(f.t, next.start)
	token := f.tokens.after(brace.end, false) or { return }
	space := if always { ' ' } else { '' }
	if always && !spaced {
		r.rjcs_report(brace, 'spaceNeededAfter', brace.end, brace.end, ' ')
	} else if multiline {
		if !allow_multiline {
			text := rjcs_trim(f.t.src[brace.end..token.start], true) + space
			r.rjcs_report(brace, 'noNewlineAfter', brace.end, token.start, text)
		}
	} else if !always && spaced {
		// A comment ends what is fixed.
		text := rjcs_trim(f.t.src[brace.end..next.start], true)
		r.rjcs_report(brace, 'noSpaceAfter', brace.end, next.start, text)
	}
}

// rjcs_check_end reports the space before the closing brace.
fn (mut r RjcsRule) rjcs_check_end(brace SourceToken, previous SourceToken, always bool, allow_multiline bool) {
	f := r.f
	spaced := f.space_between(previous.end, brace.start)
	multiline := rea_line_of(f.t, previous.end) != rea_line_of(f.t, brace.start)
	token := f.tokens.before(brace.start, false) or { return }
	space := if always { ' ' } else { '' }
	if always && !spaced {
		r.rjcs_report(brace, 'spaceNeededBefore', brace.start, brace.start, ' ')
	} else if multiline {
		if !allow_multiline {
			text := space + rjcs_trim(f.t.src[token.end..brace.start], false)
			r.rjcs_report(brace, 'noNewlineBefore', token.end, brace.start, text)
		}
	} else if !always && spaced {
		// The fix starts after the first of the comments.
		comments := f.tokens.comments_before(brace.start)
		start := if comments.len > 0 { comments[0].end } else { token.end }
		text := rjcs_trim(f.t.src[start..brace.start], false)
		r.rjcs_report(brace, 'noSpaceBefore', start, brace.start, text)
	}
}

fn (mut c Checker) lint_react_jsx_curly_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_curly_spacing)
	mut given := rea_options(options).clone()
	when := rea_first_text(options, '')
	if when != '' {
		if options.len > 1 {
			given = rea_options(options[1..]).clone()
		}
		if 'when' !in given {
			given['when'] = json2.Any(when)
		}
	}
	defaults := rjcs_config(given, RjcsConfig{
		when:            'never'
		allow_multiline: true
	})
	attributes := rjcs_part(given, 'attributes', true, defaults)
	children := rjcs_part(given, 'children', false, defaults)
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := RjcsRule{
		f: f
	}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.jsx_expression_container, .jsx_spread_attribute] {
			continue
		}
		config := match rea_typ(t, t.nodes[node].parent) {
			.jsx_attribute, .jsx_opening_element { attributes }
			.jsx_element, .jsx_fragment { children }
			else { continue }
		}

		if !config.on {
			continue
		}
		stats.checked++
		first := f.tokens.after(t.nodes[node].start, false) or { continue }
		last := f.tokens.before(t.nodes[node].end, false) or { continue }
		second := f.tokens.after(first.end, true) or { continue }
		penultimate := f.tokens.before(last.start, true) or { continue }
		spacing := if f.token_value(second) == '{' { config.object_literals } else { config.when }
		r.rjcs_check_start(first, second, spacing == 'always', config.allow_multiline)
		r.rjcs_check_end(last, penultimate, spacing == 'always', config.allow_multiline)
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
