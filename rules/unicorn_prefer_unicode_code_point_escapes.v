module rules

import estree
import jsregexp
import time

// Port of the `unicorn/prefer-unicode-code-point-escapes` rule of eslint-plugin-unicorn 81.0.2, with
// its fix and its suggestion.

const untxcp_messages = {
	'prefer-unicode-code-point-escapes':                  'Prefer Unicode code point escapes.'
	'prefer-unicode-code-point-escapes/add-unicode-flag': 'Use Unicode code point escapes and add the `u` flag.'
}

// untxcp_short_escapes are the code points a string has a shorter escape for.
const untxcp_short_escapes = [u32(0), 8, 9, 10, 11, 12, 13, 34, 39, 47, 92, 96]

// UntxcpMode is what the text is: the pattern of a regular expression (with nested classes with the
// `v` flag), a string (which may have octal escapes) or a template.
struct UntxcpMode {
	is_regex       bool
	nested_classes bool
	allow_octal    bool
}

// UntxcpResult is the text with its escapes replaced, and what it had.
struct UntxcpResult {
	fixed                 string
	has_replacement       bool
	has_code_point_escape bool
}

// untxcp_unicode_escape ports getUnicodeEscape: a `\uXXXX`, or the two of a surrogate pair.
fn untxcp_unicode_escape(text string, index int, is_regex bool, in_class bool) ?UntextEscape {
	if untext_at(text, index + 1) != `u` || untext_at(text, index + 2) == `{` {
		return none
	}
	escape := untext_numeric_escape(text, index)?
	if !is_regex && escape.value in untxcp_short_escapes
		&& (escape.value != 0 || !untext_at(text, escape.end).is_digit()) {
		return none
	}
	is_high := escape.value >= 0xd800 && escape.value <= 0xdbff
	if is_regex && in_class && escape.value >= 0xd800 && escape.value <= 0xdfff {
		return none
	}
	if !in_class && is_high && untext_at(text, escape.end) == `\\`
		&& untext_at(text, escape.end + 1) == `u` && untext_at(text, escape.end + 2) != `{` {
		if low := untext_numeric_escape(text, escape.end) {
			if low.value >= 0xdc00 && low.value <= 0xdfff {
				return UntextEscape{
					end:   low.end
					value: ((escape.value - 0xd800) << 10) + (low.value - 0xdc00) + 0x10000
				}
			}
		}
	}
	return escape
}

// untxcp_octal_escape ports getOctalEscape: `\1` to `\377`, and `\0` before another octal digit.
fn untxcp_octal_escape(text string, index int) ?UntextEscape {
	first := untext_at(text, index + 1)
	is_octal := fn (b u8) bool {
		return b >= `0` && b <= `7`
	}
	if !is_octal(first) || (first == `0` && !is_octal(untext_at(text, index + 2))) {
		return none
	}
	most := if first <= `3` { 3 } else { 2 }
	mut end := index + 1
	mut value := u32(0)
	for end < index + 1 + most && is_octal(untext_at(text, end)) {
		value = value * 8 + u32(text[end] - `0`)
		end++
	}
	return UntextEscape{
		end:   end
		value: value
	}
}

// untxcp_escape ports getEscapeReplacement: the escape at `index` (a backslash) that a code point
// escape can replace.
fn untxcp_escape(text string, index int, mode UntxcpMode, in_class bool) ?UntextEscape {
	mut legacy := untxcp_unicode_escape(text, index, mode.is_regex, in_class)
	if untext_at(text, index + 1) == `x` {
		legacy = untext_numeric_escape(text, index)
	}
	if escape := legacy {
		// A printable ASCII character is another rule's.
		if !mode.is_regex && escape.value >= 0x20 && escape.value <= 0x7e {
			return none
		}
		return escape
	}
	if mode.is_regex {
		letter := untext_at(text, index + 2)
		if untext_at(text, index + 1) != `c` || !letter.is_letter() {
			return none
		}
		return UntextEscape{
			end:   index + 3
			value: u32(letter) % 32
		}
	}
	if !mode.allow_octal {
		return none
	}
	return untxcp_octal_escape(text, index)
}

// untxcp_has_code_point_escape: a `\u{41}` of a code point starts at `index`.
fn untxcp_has_code_point_escape(text string, index int) bool {
	if untext_at(text, index + 1) != `u` || untext_at(text, index + 2) != `{` {
		return false
	}
	escape := untext_numeric_escape(text, index) or { return false }
	return escape.value <= 0x10ffff
}

// untxcp_replace ports replaceEscapeSequences.
fn untxcp_replace(text string, mode UntxcpMode) UntxcpResult {
	mut out := []u8{cap: text.len + 8}
	mut depth := 0
	mut has_replacement := false
	mut has_code_point_escape := false
	mut i := 0
	for i < text.len {
		b := text[i]
		if b == `\\` {
			if mode.is_regex && untxcp_has_code_point_escape(text, i) {
				has_code_point_escape = true
			}
			if escape := untxcp_escape(text, i, mode, depth > 0) {
				out << untext_code_point_escape(escape.value).bytes()
				i = escape.end
				has_replacement = true
				continue
			}
			out << b
			i++
			if i < text.len {
				out << text[i]
				i++
			}
			continue
		}
		if mode.is_regex && b == `[` && (depth == 0 || mode.nested_classes) {
			depth++
		} else if mode.is_regex && b == `]` && depth > 0 {
			depth--
		}
		out << b
		i++
	}
	return UntxcpResult{
		fixed:                 out.bytestr()
		has_replacement:       has_replacement
		has_code_point_escape: has_code_point_escape
	}
}

// untxcp_regex_problem ports getRegexProblem: without the `u` or the `v` flag it is a suggestion that
// adds `u`, when the pattern is valid with it.
fn (c &Checker) untxcp_regex_problem(t &estree.EsTree, node int) ?Finding {
	raw := un_raw(t, node)
	slash := raw.last_index('/') or { return none }
	pattern := raw[1..slash]
	flags := raw[slash + 1..]
	result := untxcp_replace(pattern, UntxcpMode{
		is_regex:       true
		nested_classes: flags.contains('v')
	})
	has_unicode_flag := flags.contains('u') || flags.contains('v')
	if !result.has_replacement && (has_unicode_flag || !result.has_code_point_escape) {
		return none
	}
	fixed_flags := if has_unicode_flag { flags } else { flags + 'u' }
	fix := fix_replace_range(t.nodes[node].start, t.nodes[node].end, '/${result.fixed}/${fixed_flags}')
	mut suggestions := []Suggestion{}
	if !has_unicode_flag
		&& jsregexp.regexp_new(estree.utf16_units(result.fixed), fixed_flags) != none {
		suggestions << Suggestion{
			message_id: 'prefer-unicode-code-point-escapes/add-unicode-flag'
			fix:        fix
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'prefer-unicode-code-point-escapes'
		has_fix:     has_unicode_flag
		fix:         if has_unicode_flag { fix } else { Fix{} }
		suggestions: suggestions
	}
}

fn (mut c Checker) lint_unicorn_prefer_unicode_code_point_escapes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	if c.ecma_version < 2015 {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.literal {
				stats.checked++
				if un_is_regex_literal(t, node) {
					if problem := c.untxcp_regex_problem(t, node) {
						findings << problem
					}
					continue
				}
				if !un_is_string_literal(t, node)
					|| un_is_type(t, t.nodes[node].parent, .jsx_attribute) {
					continue
				}
				result := untxcp_replace(un_raw(t, node), UntxcpMode{
					allow_octal: true
				})
				if result.has_replacement {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'prefer-unicode-code-point-escapes'
						has_fix:    true
						fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end,
							result.fixed)
					}
				}
			}
			.template_element {
				stats.checked++
				if un_is_tagged_template(t, t.nodes[node].parent, []) {
					continue
				}
				result := untxcp_replace(c.unb_template_element_raw(t, node), UntxcpMode{})
				if result.has_replacement {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'prefer-unicode-code-point-escapes'
						has_fix:    true
						fix:        un_replace_template_element(t, node, result.fixed)
					}
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
