module rules

import css
import estree
import time

// Port of the `unicorn/prefer-literal-ascii` rule of eslint-plugin-unicorn 81.0.2, with its fix, for
// JavaScript strings and templates and for CSS (its JSON and SOML handlers are for other languages).

const untxla_messages = {
	'prefer-literal-ascii': 'Prefer literal printable ASCII characters over escape sequences.'
}

// untxla_would_extend_legacy_escape ports wouldExtendLegacyEscape: the digit would become part of the
// octal escape (`\0`, `\12`) the text ends with.
fn untxla_would_extend_legacy_escape(text []u8, character u8) bool {
	if character < `0` || character > `9` {
		return false
	}
	mut digit_start := text.len
	for digit_start > 0 && text[digit_start - 1] >= `0` && text[digit_start - 1] <= `7`
		&& text.len - digit_start < 3 {
		digit_start--
	}
	backslash := digit_start - 1
	if backslash < 0 || text[backslash] != `\\` {
		return false
	}
	mut before := backslash - 1
	for before >= 0 && text[before] == `\\` {
		before--
	}
	if (backslash - 1 - before) % 2 == 1 {
		return false
	}
	length := text.len - digit_start
	if length == 1 && text[digit_start] == `0` {
		return true
	}
	if character > `7` {
		return false
	}
	return length < if length > 0 && text[digit_start] <= `3` { 3 } else { 2 }
}

// untxla_space_run ports getSpaceRun: the spaces, tabs and escaped spaces from `start`, as text.
fn untxla_space_run(text string, start int) (int, string) {
	mut end := start
	mut replacement := ''
	for end < text.len {
		if text[end] == ` ` || text[end] == `\t` {
			replacement += text[end..end + 1]
			end++
			continue
		}
		escape := untext_numeric_escape(text, end) or { break }
		if escape.value != 0x20 {
			break
		}
		replacement += ' '
		end = escape.end
	}
	return end, replacement
}

// untxla_is_line_break: a LF, CR, U+2028 or U+2029 at `i`.
fn untxla_is_line_break(text string, i int) bool {
	return untext_at(text, i) in [`\n`, `\r`]
		|| (i + 2 < text.len && text[i] == 0xe2 && text[i + 1] == 0x80 && text[i + 2] in [
			0xa8,
			0xa9,
		])
}

// untxla_replace_escapes ports replaceEscapes: the text with the escapes of printable ASCII
// characters replaced by them, and whether that keeps its value.
fn untxla_replace_escapes(text string, quote u8) (string, bool) {
	mut fixed := []u8{cap: text.len}
	mut can_fix := true
	mut index := 0
	for index < text.len {
		if text[index] != `\\` {
			fixed << text[index]
			index++
			continue
		}
		if untext_at(text, index + 1) == `\\` {
			fixed << `\\`
			fixed << `\\`
			index += 2
			continue
		}
		escape := untext_numeric_escape(text, index) or {
			fixed << `\\`
			index++
			continue
		}
		if escape.value < 0x20 || escape.value > 0x7e {
			fixed << `\\`
			index++
			continue
		}
		if quote == `\`` && escape.value == 0x20 {
			// White space at the end of a line of a template stays as written.
			end, replacement := untxla_space_run(text, index)
			fixed << if untxla_is_line_break(text, end) {
				text[index..end].bytes()
			} else {
				replacement.bytes()
			}
			index = end
			continue
		}
		character := u8(escape.value)
		if untxla_would_extend_legacy_escape(fixed, character) {
			can_fix = false
		}
		if character == `\\` || character == quote {
			fixed << `\\`
		}
		fixed << character
		index = escape.end
	}
	return fixed.bytestr(), can_fix
}

// uncss_replace_escapes ports replaceCssEscapes: `quote` is the one of a string, 0 for a name.
fn uncss_replace_escapes(text string, quote u8) string {
	mut fixed := []u8{cap: text.len}
	mut index := 0
	for index < text.len {
		if text[index] != `\\` {
			fixed << text[index]
			index++
			continue
		}
		if untext_at(text, index + 1) == `\\` {
			fixed << `\\`
			fixed << `\\`
			index += 2
			continue
		}
		mut end := index + 1
		mut value := 0
		for end < text.len && end < index + 7 && text[end].is_hex_digit() {
			value = value * 16 + wu_hex_value(text[end])
			end++
		}
		if end == index + 1 || value < 0x20 || value > 0x7e {
			fixed << `\\`
			index++
			continue
		}
		// The white space that ends the escape.
		if end + 1 < text.len && text[end] == `\r` && text[end + 1] == `\n` {
			end += 2
		} else if end < text.len && text[end] in [`\t`, `\n`, `\f`, `\r`, ` `] {
			end++
		}
		character := u8(value)
		if character == `\\` || (quote != 0 && character == quote) {
			fixed << `\\`
		}
		fixed << character
		index = end
	}
	return fixed.bytestr()
}

// uncss_is_same_tokens ports isSameCssTokens.
fn uncss_is_same_tokens(original string, fixed string) bool {
	before := css.tokenize(original)
	after := css.tokenize(fixed)
	if before.len != after.len {
		return false
	}
	for i, token in before {
		if token.typ != after[i].typ
			|| css.decode_ident(original[token.start..token.end]) != css.decode_ident(fixed[after[i].start..after[i].end]) {
			return false
		}
	}
	return true
}

// uncss_dimension_number ports getCssDimensionNumericText: the number of a dimension, as it is written.
fn uncss_dimension_number(text string) string {
	value := css.parse_value(text) or { return '' }
	return if value.children.len > 0 { value.children[0].value } else { '' }
}

// uncss_keeps_token tells whether the token, a string or a name, is the same one with its escapes
// replaced.
fn (f &CssFile) uncss_keeps_token(tokens []css.TextToken, index int, fixed string) bool {
	token := tokens[index]
	original := f.src[token.start..token.end]
	if token.typ == .string {
		return css.decode_string(original) == css.decode_string(fixed)
	}
	if token.typ == .hash {
		name := css.tokenize(fixed[1..])
		if name.len == 0 || name[0].typ != .ident {
			return false
		}
	}
	from := if index > 0 { tokens[index - 1].start } else { token.start }
	to := if index + 1 < tokens.len { tokens[index + 1].end } else { token.end }
	if !uncss_is_same_tokens(f.src[from..to], f.src[from..token.start] + fixed + f.src[token.end..to]) {
		return false
	}
	return token.typ != .dimension
		|| uncss_dimension_number(original) == uncss_dimension_number(fixed)
}

// uncss_prefer_literal_ascii is the rule on a .css file: its strings and its names, but those in a URL
// and the @charset the file starts with.
fn (mut f CssFile) uncss_prefer_literal_ascii() {
	if !f.src.contains_u8(`\\`) {
		return
	}
	f.uncss_on_root()
	tokens := f.uncss_tokens()
	has_charset := tokens.len > 0 && tokens[0].typ == .at_keyword && tokens[0].start == 0
		&& css.decode_ident(f.src[..tokens[0].end]) == '@charset'
	mut url_depth := 0
	for index, token in tokens {
		if url_depth > 0 {
			if token.typ in [.function, .left_paren] {
				url_depth++
			} else if token.typ == .right_paren {
				url_depth--
			}
			continue
		}
		if token.typ !in [.string, .ident, .hash, .at_keyword, .function, .dimension] {
			continue
		}
		original := f.src[token.start..token.end]
		if token.typ == .function
			&& unweb_js_lower(css.decode_ident(original[..original.len - 1])) == 'url' {
			url_depth = 1
			continue
		}
		if !original.contains_u8(`\\`)
			|| (has_charset && (index == 0 || (index == 2 && token.typ == .string))) {
			continue
		}
		fixed := uncss_replace_escapes(original, if token.typ == .string {
			original[0]
		} else {
			u8(0)
		})
		if fixed != original && f.uncss_keeps_token(tokens, index, fixed) {
			f.uncss_report_indexes(token.start, token.end, Finding{
				message_id: 'prefer-literal-ascii'
				has_fix:    true
				fix:        fix_replace_range(token.start, token.end, fixed)
			})
		}
	}
}

fn (mut c Checker) lint_unicorn_prefer_literal_ascii(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.literal {
				stats.checked++
				parent := t.nodes[node].parent
				if !un_is_string_literal(t, node) || un_is_type(t, parent, .jsx_attribute) {
					continue
				}
				raw := un_raw(t, node)
				if !raw.contains_u8(`\\`) {
					continue
				}
				fixed, can_fix := untxla_replace_escapes(raw, raw[0])
				if fixed != raw {
					findings << c.untxla_finding(t, node, can_fix && !unc_is_directive(t, parent),
						fix_replace_range(t.nodes[node].start, t.nodes[node].end, fixed))
				}
			}
			.template_element {
				stats.checked++
				parent := t.nodes[node].parent
				if un_is_tagged_template(t, parent, []) {
					continue
				}
				raw := c.unb_template_element_raw(t, node)
				if !raw.contains_u8(`\\`) {
					continue
				}
				fixed, can_fix := untxla_replace_escapes(raw, `\``)
				if fixed != raw {
					// A backslash in a template that is a type.
					value := t.get(node, .value)
					keeps := un_is_type(t, t.nodes[parent].parent, .ts_literal_type)
						&& value is estree.TemplateValue && value.cooked.contains_u8(`\\`)
					findings << c.untxla_finding(t, node, can_fix && !keeps, un_replace_template_element(t,
						node, unc_escape_template_element_raw(fixed)))
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) untxla_finding(t &estree.EsTree, node int, can_fix bool, fix Fix) Finding {
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-literal-ascii'
	}
	if !can_fix {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix
	}
}
