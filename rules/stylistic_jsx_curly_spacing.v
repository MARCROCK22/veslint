module rules

import json2
import time

// Port of the `@stylistic/jsx-curly-spacing` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`when`, `allowMultiline`, `spacing`, `attributes` and `children`, or `when` and the others apart)
// and its fixes: the spaces inside the curly braces of props and children.

const sjcs_messages = {
	'noNewlineAfter':    "There should be no newline after '{{token}}'"
	'noNewlineBefore':   "There should be no newline before '{{token}}'"
	'noSpaceAfter':      "There should be no space after '{{token}}'"
	'noSpaceBefore':     "There should be no space before '{{token}}'"
	'spaceNeededAfter':  "A space is required after '{{token}}'"
	'spaceNeededBefore': "A space is required before '{{token}}'"
}

// SjcsConfig is the configuration of the attributes or of the children (normalizeConfig), not `on`
// for null.
struct SjcsConfig {
	on              bool
	when            string
	allow_multiline bool
	object_literals string
}

struct SjcsOptions {
	attributes SjcsConfig
	children   SjcsConfig
}

fn sjcs_options(options []json2.Any) !SjcsOptions {
	when := sty_option_string(options, 0, '')
	given := sty_option_object(options, if when != '' { 1 } else { 0 })
	default_when := if when != '' { when } else { rea_text_option(given, 'when', 'never') }
	return SjcsOptions{
		attributes: sjcs_config(given, 'attributes', true, default_when)
		children:   sjcs_config(given, 'children', false, default_when)
	}
}

// sjcs_config ports normalizeConfig for the option of that name, over the ones it is in.
fn sjcs_config(given map[string]json2.Any, key string, default_value bool, default_when string) SjcsConfig {
	value := given[key] or { json2.Any(default_value) }
	if value is bool && !value {
		return SjcsConfig{}
	}
	own := if value is map[string]json2.Any { value } else { map[string]json2.Any{} }
	when := rea_text_option(own, 'when', default_when)
	spacing := sls_object(own['spacing'] or { given['spacing'] or { json2.Any(json2.null) } })
	return SjcsConfig{
		on:              true
		when:            when
		allow_multiline: rea_flag(own, 'allowMultiline', rea_flag(given, 'allowMultiline', true))
		object_literals: rea_text_option(spacing, 'objectLiterals', when)
	}
}

struct SjcsRule {
	f &SjxFile
mut:
	findings []Finding
}

fn (mut r SjcsRule) report(brace SourceToken, message_id string, start int, end int, text string) {
	r.findings << Finding{
		stmt:       rea_point(brace.start)
		message_id: message_id
		data:       {
			'token': r.f.value_of(brace)
		}
		has_fix:    true
		fix:        fix_replace_range(start, end, text)
	}
}

// check_start reports the space between the opening brace and the token or comment after it.
fn (mut r SjcsRule) check_start(brace SourceToken, second SourceToken, always bool, allow_multiline bool) {
	f := r.f
	src := f.t.src
	spaced := f.tokens.is_space_between(brace.end, second.start)
	multiline := rea_line_of(f.t, brace.end) != rea_line_of(f.t, second.start)
	next := f.tokens.after(brace.end, false) or { return }
	if always && !spaced {
		r.report(brace, 'spaceNeededAfter', brace.end, brace.end, ' ')
	} else if multiline {
		if !allow_multiline {
			space := if always { ' ' } else { '' }
			r.report(brace, 'noNewlineAfter', brace.end, next.start, rjcs_trim(src[brace.end..next.start],
				true) + space)
		}
	} else if !always && spaced {
		// The fix goes up to the first comment, if there is one.
		r.report(brace, 'noSpaceAfter', brace.end, second.start, rjcs_trim(src[brace.end..second.start],
			true))
	}
}

// check_end reports the space between the closing brace and the token or comment before it.
fn (mut r SjcsRule) check_end(brace SourceToken, penultimate SourceToken, always bool, allow_multiline bool) {
	f := r.f
	src := f.t.src
	spaced := f.tokens.is_space_between(penultimate.end, brace.start)
	multiline := rea_line_of(f.t, penultimate.end) != rea_line_of(f.t, brace.start)
	previous := f.tokens.before(brace.start, false) or { return }
	if always && !spaced {
		r.report(brace, 'spaceNeededBefore', brace.start, brace.start, ' ')
	} else if multiline {
		if !allow_multiline {
			space := if always { ' ' } else { '' }
			r.report(brace, 'noNewlineBefore', previous.end, brace.start, space +
				rjcs_trim(src[previous.end..brace.start], false))
		}
	} else if !always && spaced {
		// The fix starts after the first of the comments.
		comments := f.tokens.comments_before(brace.start)
		start := if comments.len > 0 { comments[0].end } else { previous.end }
		r.report(brace, 'noSpaceBefore', start, brace.start, rjcs_trim(src[start..brace.start],
			false))
	}
}

fn (mut c Checker) lint_stylistic_jsx_curly_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjcs_options(c.rule_options(stylistic_jsx_curly_spacing))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := SjcsRule{
		f: f
	}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.jsx_expression_container, .jsx_spread_attribute] {
			continue
		}
		config := match rea_typ(t, t.nodes[node].parent) {
			.jsx_attribute, .jsx_opening_element { options.attributes }
			.jsx_element, .jsx_fragment { options.children }
			else { SjcsConfig{} }
		}
		if !config.on {
			continue
		}
		stats.checked++
		first := f.tokens.after(f.start(node), false) or { continue }
		last := f.tokens.before(f.end(node), false) or { continue }
		second := f.tokens.after(first.end, true) or { continue }
		penultimate := f.tokens.before(last.start, true) or { continue }
		// A comment `/*{*/` has the value of the brace too.
		spacing := if f.value_of(first) == f.value_of(second) {
			config.object_literals
		} else {
			config.when
		}
		r.check_start(first, second, spacing == 'always', config.allow_multiline)
		r.check_end(last, penultimate, spacing == 'always', config.allow_multiline)
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
