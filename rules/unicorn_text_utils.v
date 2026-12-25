module rules

import estree
import jsregexp

// Helpers of the rules of eslint-plugin-unicorn 81.0.2 on strings, templates and escape sequences
// that no other rule has. The offsets are bytes of the text: what the rules look for (backslashes,
// digits, quotes, brackets) is ASCII, so a byte is the character their sources index.

// UntextMatch is a match of a regular expression, in UTF-16 units.
struct UntextMatch {
	start int
	end   int
}

// untext_regexp_matches ports `text.matchAll(regex)` for a regular expression with the `g` flag: its
// matches, one after the other (an empty one moves the search one character on).
fn untext_regexp_matches(regex &jsregexp.JsRegex, units []u16) []UntextMatch {
	mut out := []UntextMatch{}
	// exec counts code points in the `u` and `v` modes.
	mut unit_of := []int{}
	if regex.unicode {
		mut at := 0
		for point in jsregexp.utf16_code_points(units) {
			unit_of << at
			at += if point > 0xffff { 2 } else { 1 }
		}
		unit_of << at
	}
	limit := if regex.unicode { unit_of.len - 1 } else { units.len }
	mut from := 0
	for from <= limit {
		found, start, end, _ := regex.exec(units, from) or { break }
		if !found {
			break
		}
		out << UntextMatch{
			start: if regex.unicode { unit_of[start] } else { start }
			end:   if regex.unicode { unit_of[end] } else { end }
		}
		from = if end == start { end + 1 } else { end }
	}
	return out
}

// untext_is_well_formed ports `text.isWellFormed()`: no surrogate without its pair.
fn untext_is_well_formed(units []u16) bool {
	mut i := 0
	for i < units.len {
		if units[i] >= 0xd800 && units[i] <= 0xdbff && i + 1 < units.len && units[i + 1] >= 0xdc00
			&& units[i + 1] <= 0xdfff {
			i += 2
			continue
		}
		if units[i] >= 0xd800 && units[i] <= 0xdfff {
			return false
		}
		i++
	}
	return true
}

// untext_at is the character at `i`, 0 past the end (`undefined` in JavaScript, which equals none).
fn untext_at(text string, i int) u8 {
	return if i >= 0 && i < text.len { text[i] } else { 0 }
}

// untext_hex_end is where the run of hexadecimal digits that starts at `from` ends, `most` at most.
fn untext_hex_end(text string, from int, most int) int {
	mut end := from
	for end < text.len && end - from < most && text[end].is_hex_digit() {
		end++
	}
	return end
}

// untext_hex_value is the number of the hexadecimal digits in [start, end); one past every code point
// stays past them.
fn untext_hex_value(text string, start int, end int) u32 {
	mut value := u32(0)
	for i in start .. end {
		if value > 0x10ffff {
			return value
		}
		value = value * 16 + u32(jsregexp.regexp_hex_value(text[i]))
	}
	return value
}

// UntextEscape is a numeric escape: where it ends and its value.
struct UntextEscape {
	end   int
	value u32
}

// untext_numeric_escape is the escape `\x41`, `\u0041` or `\u{41}` that starts at `index`.
fn untext_numeric_escape(text string, index int) ?UntextEscape {
	if untext_at(text, index) != `\\` {
		return none
	}
	kind := untext_at(text, index + 1)
	if kind != `x` && kind != `u` {
		return none
	}
	if kind == `u` && untext_at(text, index + 2) == `{` {
		end := untext_hex_end(text, index + 3, text.len)
		if end == index + 3 || untext_at(text, end) != `}` {
			return none
		}
		return UntextEscape{
			end:   end + 1
			value: untext_hex_value(text, index + 3, end)
		}
	}
	length := if kind == `x` { 2 } else { 4 }
	end := untext_hex_end(text, index + 2, length)
	if end - index - 2 != length {
		return none
	}
	return UntextEscape{
		end:   end
		value: untext_hex_value(text, index + 2, end)
	}
}

// untext_code_point_escape is `\u{A0}`, the escape of a code point.
fn untext_code_point_escape(value u32) string {
	return '\\u{${value.hex().to_upper()}}'
}

// untext_is_declaration_file ports isTypeScriptDeclarationFile (utils/is-typescript-file.js).
fn untext_is_declaration_file(path string) bool {
	if path.ends_with('.d.mts') || path.ends_with('.d.cts') {
		return true
	}
	return path.ends_with('.ts') && path.replace('\\', '/').all_after_last('/').contains('.d.')
}

// untext_declarator_kind is the `kind` of the declaration of a VariableDeclarator (`const`, `let`…), '' for
// another node.
fn untext_declarator_kind(t &estree.EsTree, declarator int) string {
	return t.string_of(t.nodes[declarator].parent, .kind) or { '' }
}

// untext_import_specifier is the specifier of the import declaration that a definition comes from;
// none for another definition (`import fs = require('fs')` is not a declaration with a source).
fn (mut c Checker) untext_import_specifier(t &estree.EsTree, def ScopeDefinition) ?int {
	if def.kind != .import_binding {
		return none
	}
	mut node := c.es_index_of(t, def.name)?
	for t.typ(node) !in [.import_specifier, .import_default_specifier, .import_namespace_specifier] {
		node = t.nodes[node].parent
		if node < 0 {
			return none
		}
	}
	return node
}

// untext_line_endings ports `text.replaceAll(/\r\n?/g, '\n')`.
fn untext_line_endings(text string) string {
	return if text.contains_u8(`\r`) {
		text.replace('\r\n', '\n').replace('\r', '\n')
	} else {
		text
	}
}
