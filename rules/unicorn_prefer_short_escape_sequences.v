module rules

import time

// Port of the `unicorn/prefer-short-escape-sequences` rule of eslint-plugin-unicorn 81.0.2, with its
// fix, for JavaScript strings and templates (its JSON, SOML and TOML handlers are for other languages).

const untxse_messages = {
	'prefer-short-escape-sequences': 'Prefer shorter alternatives to Unicode escape sequences.'
}

// untxse_short ports getReplacement for JavaScript: the short escape of a code point, '' for none.
// `next` is the character after the escape: `\0` before a digit would be an octal escape.
fn untxse_short(code u32, next u8) string {
	return match code {
		0 {
			if next.is_digit() { '' } else { '\\0' }
		}
		8 { '\\b' }
		9 { '\\t' }
		10 { '\\n' }
		11 { '\\v' }
		12 { '\\f' }
		13 { '\\r' }
		else { '' }
	}
}

// untxse_replace ports replaceUnicodeEscapeSequences: the text with the `\uXXXX` that have a short
// escape replaced by it.
fn untxse_replace(content string) string {
	mut out := []u8{cap: content.len}
	mut i := 0
	for i < content.len {
		if content[i] != `\\` {
			out << content[i]
			i++
			continue
		}
		mut end := i
		for end < content.len && content[end] == `\\` {
			end++
		}
		count := end - i
		digits := end + 1
		if untext_at(content, end) == `u` && untext_hex_end(content, digits, 4) == digits + 4 {
			short := untxse_short(untext_hex_value(content, digits, digits + 4), untext_at(content,
				digits + 4))
			if count % 2 == 1 && short != '' {
				out << content[i..end - 1].bytes()
				out << short.bytes()
			} else {
				out << content[i..digits + 4].bytes()
			}
			i = digits + 4
			continue
		}
		out << content[i..end].bytes()
		i = end
	}
	return out.bytestr()
}

fn (mut c Checker) lint_unicorn_prefer_short_escape_sequences(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		is_template := t.typ(node) == .template_element
		if !is_template && t.typ(node) != .literal {
			continue
		}
		stats.checked++
		parent := t.nodes[node].parent
		mut content := ''
		if is_template {
			if un_is_tagged_template(t, parent, []) {
				continue
			}
			content = c.unb_template_element_raw(t, node)
		} else {
			if !un_is_string_literal(t, node) || un_is_type(t, parent, .jsx_attribute) {
				continue
			}
			raw := un_raw(t, node)
			content = raw[1..raw.len - 1]
		}
		fixed := untxse_replace(content)
		if fixed == content {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-short-escape-sequences'
			has_fix:    true
			fix:        if is_template {
				un_replace_template_element(t, node, fixed)
			} else {
				unc_replace_string_raw(t, node, fixed)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
