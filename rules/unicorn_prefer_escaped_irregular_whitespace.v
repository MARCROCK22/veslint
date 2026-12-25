module rules

import estree
import time

// Port of the `unicorn/prefer-escaped-irregular-whitespace` rule of eslint-plugin-unicorn 81.0.2, with
// its fix, for JavaScript strings, regular expressions and templates (its JSON, SOML and TOML handlers
// are for other languages).

const untxiw_messages = {
	'prefer-escaped-irregular-whitespace': 'Prefer escape sequences for irregular whitespace characters.'
}

// untxiw_irregular is the irregular white space character at `i` (IRREGULAR_WHITESPACE) and its length
// in bytes; a length of 0 for another character.
fn untxiw_irregular(text string, i int) (u32, int) {
	b := text[i]
	if b == 0x0b || b == 0x0c {
		return b, 1
	}
	if b == 0xc2 && i + 1 < text.len && text[i + 1] in [0x85, 0xa0] {
		return text[i + 1], 2
	}
	if b < 0xe1 || b > 0xef || i + 2 >= text.len {
		return 0, 0
	}
	code := (u32(b & 0x0f) << 12) | (u32(text[i + 1] & 0x3f) << 6) | u32(text[i + 2] & 0x3f)
	if code in [0x1680, 0x180e, 0x2028, 0x2029, 0x202f, 0x205f, 0x3000, 0xfeff]
		|| (code >= 0x2000 && code <= 0x200b) {
		return code, 3
	}
	return 0, 0
}

// untxiw_fixed ports the replacement of getProblem: every irregular white space character escaped; an
// escaped one loses its backslash, but a line continuation stays.
fn untxiw_fixed(raw string) string {
	mut fixed := []u8{cap: raw.len}
	mut i := 0
	for i < raw.len {
		code, length := untxiw_irregular(raw, i)
		if length == 0 {
			fixed << raw[i]
			i++
			continue
		}
		escaped := un_is_escaped_at(raw, i)
		if escaped && code in [0x2028, 0x2029] {
			fixed << raw[i..i + length].bytes()
		} else {
			if escaped {
				fixed.delete_last()
			}
			fixed << untext_code_point_escape(code).bytes()
		}
		i += length
	}
	return fixed.bytestr()
}

fn (mut c Checker) lint_unicorn_prefer_escaped_irregular_whitespace(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.literal {
				stats.checked++
				mut should_fix := true
				if un_is_string_literal(t, node) {
					// The value of a JSX attribute has no escape sequences.
					if un_is_type(t, t.nodes[node].parent, .jsx_attribute) {
						continue
					}
				} else if un_is_regex_literal(t, node) {
					flags := (t.get(node, .regex) as estree.RegexInfo).flags
					should_fix = flags.contains('u') || flags.contains('v')
				} else {
					continue
				}
				raw := c.un_text(t, node)
				fixed := untxiw_fixed(raw)
				if fixed != raw {
					findings << c.untxiw_finding(t, node, should_fix, fix_replace_range(t.nodes[node].start,
						t.nodes[node].end, fixed))
				}
			}
			.template_element {
				stats.checked++
				if un_is_tagged_template(t, t.nodes[node].parent, []) {
					continue
				}
				raw := c.unb_template_element_raw(t, node)
				fixed := untxiw_fixed(raw)
				if fixed != raw {
					findings << c.untxiw_finding(t, node, true, un_replace_template_element(t, node,
						fixed))
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) untxiw_finding(t &estree.EsTree, node int, should_fix bool, fix Fix) Finding {
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-escaped-irregular-whitespace'
	}
	if !should_fix {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix
	}
}
