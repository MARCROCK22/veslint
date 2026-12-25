module rules

import estree
import json2
import time

// Port of the `unicorn/escape-case` rule of eslint-plugin-unicorn 81.0.2, with its fix, for
// JavaScript strings, regular expressions and templates, and for CSS (its SOML, TOML and YAML handlers
// are for other languages).

const uec_messages = {
	'escape-uppercase': 'Use uppercase characters for the value of the escape sequence.'
	'escape-lowercase': 'Use lowercase characters for the value of the escape sequence.'
}

fn uec_options(options []json2.Any) !bool {
	if options.len == 0 {
		return false
	}
	value := options[0]
	return value is string && value == 'lowercase'
}

fn uec_is_hex(b u8) bool {
	return b.is_digit() || (b >= `a` && b <= `f`) || (b >= `A` && b <= `F`)
}

// UecSyntax is what the text is: a string or a template (escapeCase), a pattern with the `u` or `v`
// flag (escapePatternCase) or one without them (legacyEscapePatternCase).
enum UecSyntax {
	text
	pattern
	legacy_pattern
}

// uec_match is the length of the escape data that starts at `i` (`x41`, `u0041`, `u{41}` and, in a
// pattern, `cA`), 0 if none. In a legacy pattern `\u{41}` is literal text, whose case matters.
fn uec_match(text string, i int, syntax UecSyntax) int {
	rest := text[i..]
	if rest.len >= 3 && rest[0] == `x` && uec_is_hex(rest[1]) && uec_is_hex(rest[2]) {
		return 3
	}
	if rest.len >= 5 && rest[0] == `u` && rest[1..5].bytes().all(uec_is_hex(it)) {
		return 5
	}
	if syntax != .legacy_pattern && rest.len >= 4 && rest[0] == `u` && rest[1] == `{` && uec_is_hex(rest[2]) {
		mut j := 2
		for j < rest.len && uec_is_hex(rest[j]) {
			j++
		}
		if j < rest.len && rest[j] == `}` {
			return j + 1
		}
	}
	if syntax != .text && rest.len >= 2 && rest[0] == `c` && rest[1].is_letter() {
		return 2
	}
	return 0
}

// uec_fixed is `original.replace(regex, …)`: the escapes after an odd number of backslashes.
fn uec_fixed(original string, syntax UecSyntax, lowercase bool) string {
	mut out := []u8{cap: original.len}
	mut i := 0
	for i < original.len {
		if un_is_escaped_at(original, i) {
			length := uec_match(original, i, syntax)
			if length > 0 {
				data := original[i..i + length]
				out << data[0]
				out << (if lowercase { data[1..].to_lower() } else { data[1..].to_upper() }).bytes()
				i += length
				continue
			}
		}
		out << original[i]
		i++
	}
	return out.bytestr()
}

fn (mut c Checker) lint_unicorn_escape_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	lowercase := uec_options(c.rule_options(unicorn_escape_case))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.literal {
				stats.checked++
				mut syntax := UecSyntax.text
				value := t.get(node, .value)
				if un_is_regex_literal(t, node) {
					regex := t.get(node, .regex)
					flags := if regex is estree.RegexInfo { regex.flags } else { '' }
					syntax = if flags.contains_any('uv') { .pattern } else { .legacy_pattern }
				} else if value !is string
					|| un_is_type(t, t.nodes[node].parent, .jsx_attribute) {
					// In quoted JSX attributes, backslashes are literal characters.
					continue
				}
				raw := un_raw(t, node)
				fixed := uec_fixed(raw, syntax, lowercase)
				if fixed != raw {
					findings << c.uec_finding(t, node, lowercase, fix_replace_range(t.nodes[node].start,
						t.nodes[node].end, fixed))
				}
			}
			.template_element {
				stats.checked++
				// Any tag may read the raw text.
				if un_is_tagged_template(t, t.nodes[node].parent, []) {
					continue
				}
				raw := c.unb_template_element_raw(t, node)
				fixed := uec_fixed(raw, .text, lowercase)
				if fixed != raw {
					findings << c.uec_finding(t, node, lowercase, un_replace_template_element(t,
						node, fixed))
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) uec_finding(t &estree.EsTree, node int, lowercase bool, fix Fix) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: if lowercase { 'escape-lowercase' } else { 'escape-uppercase' }
		has_fix:    true
		fix:        fix
	}
}

// uncss_escape_fixed is uec_fixed with cssEscapeCase, /(\\+)([\da-f]{1,6})?/gi: the escapes of a token of
// CSS after an odd number of backslashes.
fn uncss_escape_fixed(original string, lowercase bool) string {
	mut out := []u8{cap: original.len}
	mut i := 0
	for i < original.len {
		if original[i] != `\\` {
			out << original[i]
			i++
			continue
		}
		start := i
		for i < original.len && original[i] == `\\` {
			out << original[i]
			i++
		}
		odd := (i - start) % 2 == 1
		mut end := i
		for end < original.len && end - i < 6 && uec_is_hex(original[end]) {
			end++
		}
		digits := original[i..end]
		out << (if !odd {
			digits
		} else if lowercase {
			digits.to_lower_ascii()
		} else {
			digits.to_upper_ascii()
		}).bytes()
		i = end
	}
	return out.bytestr()
}

// uncss_escape_case is the rule on a .css file: every token but the comments.
fn (mut f CssFile) uncss_escape_case() ! {
	lowercase := uec_options(f.options)!
	f.uncss_on_root()
	if !f.src.contains('\\') {
		return
	}
	for token in f.uncss_tokens() {
		if token.typ == .comment {
			continue
		}
		original := f.src[token.start..token.end]
		if !original.contains('\\') {
			continue
		}
		fixed := uncss_escape_fixed(original, lowercase)
		if fixed != original {
			f.uncss_report_indexes(token.start, token.end, Finding{
				message_id: if lowercase { 'escape-lowercase' } else { 'escape-uppercase' }
				has_fix:    true
				fix:        fix_replace_range(token.start, token.end, fixed)
			})
		}
	}
}
