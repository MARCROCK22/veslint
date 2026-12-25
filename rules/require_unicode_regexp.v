module rules

import estree
import json2
import regexpp
import time

// Port of the `require-unicode-regexp` rule of ESLint 10.17.0, with its suggestions.

const rur_messages = {
	'addUFlag':     "Add the 'u' flag."
	'addVFlag':     "Add the 'v' flag."
	'requireUFlag': "Use the 'u' flag."
	'requireVFlag': "Use the 'v' flag."
}

// rur_options reads `requireFlag`: '' when it is not set.
fn rur_options(options []json2.Any) !string {
	o := option_object(require_unicode_regexp, options, ['requireFlag'])!
	return o.string_value('requireFlag', ['u', 'v'])!
}

fn (mut c Checker) lint_require_unicode_regexp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	require_flag := rur_options(c.rule_options(require_unicode_regexp))!
	message_id := if require_flag == 'v' { 'requireVFlag' } else { 'requireUFlag' }
	suggestion_id := if require_flag == 'v' { 'addVFlag' } else { 'addUFlag' }
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .literal || !t.visits(node) {
			continue
		}
		regex := t.prop(node, .regex) or { continue }
		stats.checked++
		if !rur_is_flag_missing(require_flag, regex.str2) {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  message_id
			suggestions: if c.rur_is_valid(utf16_units(regex.str), require_flag) {
				[
					Suggestion{
						message_id: suggestion_id
						fix:        c.rur_literal_fix(t, node, require_flag)
					},
				]
			} else {
				[]Suggestion{}
			}
		}
	}
	for call in c.cmi_regexp_calls(root, t) {
		stats.checked++
		arguments := t.list(call, .arguments) or { []int{} }
		pattern_node := if arguments.len > 0 { arguments[0] } else { -1 }
		flags_node := if arguments.len > 1 { arguments[1] } else { -1 }
		if cmi_is_type(t, pattern_node, .spread_element) {
			continue
		}
		pattern := c.cmi_string_if_constant(t, pattern_node, false)
		mut is_missing := flags_node < 0
		mut flags := ''
		if units := c.cmi_string_if_constant(t, flags_node, false) {
			flags = stv_units_string(units)
			is_missing = rur_is_flag_missing(require_flag, flags)
		}
		if !is_missing {
			continue
		}
		mut suggestions := []Suggestion{}
		if units := pattern {
			if c.rur_is_valid(units, require_flag) {
				if fix := c.rur_call_fix(t, call, flags_node, flags, require_flag) {
					suggestions << Suggestion{
						message_id: suggestion_id
						fix:        fix
					}
				}
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, call)
			message_id:  message_id
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rur_is_flag_missing ports checkFlags.
fn rur_is_flag_missing(require_flag string, flags string) bool {
	return match require_flag {
		'v' { !flags.contains('v') }
		'u' { !flags.contains('u') }
		else { !flags.contains('u') && !flags.contains('v') }
	}
}

// rur_is_valid ports isValidWithUnicodeFlag, whose flag is `u` by default.
fn (c &Checker) rur_is_valid(pattern []u16, require_flag string) bool {
	is_v := require_flag == 'v'
	if c.ecma_version <= (if is_v { 2023 } else { 5 }) {
		return false
	}
	regexpp.validate_pattern(pattern, 0, pattern.len, regexpp.PatternFlags{
		unicode:      !is_v
		unicode_sets: is_v
	}, regexpp.Options{ ecma_version: if c.ecma_version < 2025 { c.ecma_version } else { 2025 } }) or {
		return false
	}
	return true
}

// rur_other_flag is the flag that `requireFlag` replaces: `v` for `u`, and `u` for `v` or nothing.
fn rur_other_flag(require_flag string) string {
	return if require_flag == 'u' { 'v' } else { 'u' }
}

// rur_literal_fix is the fix of a regular expression literal: the flag it needs instead of the other
// one, or after the ones it has.
fn (c &Checker) rur_literal_fix(t &estree.EsTree, node int, require_flag string) Fix {
	start := t.nodes[node].start
	end := t.nodes[node].end
	if require_flag != '' {
		text := c.un_text(t, node)
		slash := text.last_index('/') or { 0 }
		flags := text[slash..]
		other := rur_other_flag(require_flag)
		if flags.contains(other) {
			return fix_replace_range(start, end, text[..slash] + flags.replace_once(other, require_flag))
		}
	}
	return fix_insert_at(end, if require_flag == '' { 'u' } else { require_flag })
}

// rur_call_fix is the fix of a call or construction of RegExp, none where the flags are not a literal
// it can write.
fn (mut c Checker) rur_call_fix(t &estree.EsTree, call int, flags_node int, flags string, require_flag string) ?Fix {
	replace_flag := if require_flag == '' { 'u' } else { require_flag }
	if flags_node < 0 {
		tokens := c.un_tokens(t)
		// Without the closing parenthesis.
		close := tokens.before(t.nodes[call].end, false)?
		penultimate := tokens.before(close.start, false)?
		return fix_insert_at(penultimate.end, if c.token_is(penultimate, ',') {
			' "${replace_flag}",'
		} else {
			', "${replace_flag}"'
		})
	}
	is_template := t.typ(flags_node) == .template_literal
	is_string := un_is_string_literal(t, flags_node)
	if !is_template && !is_string {
		// Nothing is concatenated to an expression.
		return none
	}
	text := c.un_text(t, flags_node)
	start := t.nodes[flags_node].start
	end := t.nodes[flags_node].end
	other := rur_other_flag(require_flag)
	if flags.contains(other) {
		// Not the `u` of an escape like `\uXXXX`.
		if is_string && text.contains('\\') {
			return none
		}
		// Nor that of an expression like `${regularFlags}g`.
		if is_template && ((t.list(flags_node, .expressions) or { []int{} }).len > 0
			|| (t.list(flags_node, .quasis) or { []int{} }).any(rur_raw(t, it).contains('\\'))) {
			return none
		}
		return fix_replace_range(start, end, text.replace_once(other, replace_flag))
	}
	return fix_replace_range(start, end, text[..text.len - 1] + replace_flag + text[text.len - 1..])
}

// rur_raw is the `value.raw` of a template element.
fn rur_raw(t &estree.EsTree, quasi int) string {
	value := t.get(quasi, .value)
	return if value is estree.TemplateValue { value.raw } else { '' }
}
