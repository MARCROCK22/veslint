module rules

import estree
import offsets
import x.json2

// Helpers of @stylistic/eslint-plugin 6.1.1 (shared/utils of eslint-stylistic) and of ESLint's
// SourceCode that its rules use, on the ESTree and the tokens of typescript-estree.

// sty_same_line ports isTokenOnSameLine(left, right): the end of `left` and the start of `right`
// are on the same line.
fn sty_same_line(t &estree.EsTree, left SourceToken, right SourceToken) bool {
	line_left, _ := t.line_column(left.end)
	line_right, _ := t.line_column(right.start)
	return line_left == line_right
}

// sty_same_line_offsets is isTokenOnSameLine for what ends at `left_end` and starts at
// `right_start`.
fn sty_same_line_offsets(t &estree.EsTree, left_end int, right_start int) bool {
	line_left, _ := t.line_column(left_end)
	line_right, _ := t.line_column(right_start)
	return line_left == line_right
}

// sty_options ports the options of createRule (shared/utils/create-rule.ts): each option given
// replaces the default, an object is merged into an object default (deepMerge).
fn sty_options(options []json2.Any, defaults []json2.Any) []json2.Any {
	count := if options.len > defaults.len { options.len } else { defaults.len }
	mut out := []json2.Any{cap: count}
	for i in 0 .. count {
		if i < options.len && options[i] !is json2.Null {
			given := options[i]
			if i < defaults.len {
				default_value := defaults[i]
				if given is map[string]json2.Any && default_value is map[string]json2.Any {
					out << json2.Any(sty_deep_merge(default_value, given))
					continue
				}
			}
			out << given
			continue
		}
		out << if i < defaults.len { defaults[i] } else { json2.Any(json2.Null{}) }
	}
	return out
}

// sty_deep_merge ports deepMerge of shared/utils/merge.ts: the keys of both, an object merged into
// an object, else the second value.
fn sty_deep_merge(first map[string]json2.Any, second map[string]json2.Any) map[string]json2.Any {
	mut out := map[string]json2.Any{}
	for key, value in first {
		out[key] = value
	}
	for key, value in second {
		if previous := first[key] {
			if previous is map[string]json2.Any && value is map[string]json2.Any {
				out[key] = json2.Any(sty_deep_merge(previous, value))
				continue
			}
		}
		out[key] = value
	}
	return out
}

// sty_option_string is the option at `index` when it is a string, else `fallback`.
fn sty_option_string(options []json2.Any, index int, fallback string) string {
	if index < options.len {
		value := options[index]
		if value is string {
			return value
		}
	}
	return fallback
}

// sty_option_object is the option at `index` when it is an object, else an empty one.
fn sty_option_object(options []json2.Any, index int) map[string]json2.Any {
	if index < options.len {
		value := options[index]
		if value is map[string]json2.Any {
			return value
		}
	}
	return map[string]json2.Any{}
}

// sty_option_bool is `object[key]` when it is a boolean, else none (`undefined` or another value).
fn sty_option_bool(object map[string]json2.Any, key string) ?bool {
	value := object[key] or { return none }
	if value is bool {
		return value
	}
	return none
}

// sty_node_by_range_index ports SourceCode#getNodeByRangeIndex(index): the deepest node whose range
// contains the offset (the first one in traversal order), -1 if none.
fn sty_node_by_range_index(t &estree.EsTree, index int) int {
	if t.root < 0 || !(t.nodes[t.root].start <= index && index < t.nodes[t.root].end) {
		return -1
	}
	mut result := t.root
	outer: for {
		for child in t.children(result) {
			if t.nodes[child].start <= index && index < t.nodes[child].end {
				result = child
				continue outer
			}
		}
		break
	}
	return result
}

// sty_retain_surrounding_remove ports `new FixTracker(fixer, sourceCode)
// .retainSurroundingTokens(nodeOrToken).remove(nodeOrToken)` (shared/utils/fix-tracker.ts) for
// the node or token at `start`..`end`: the fix spans from the token before it to the token after
// it, and keeps their text.
fn (c &Checker) sty_retain_surrounding_remove(tokens &SourceTokens, start int, end int) Fix {
	retained_start := if b := tokens.before(start, false) { b.start } else { start }
	retained_end := if a := tokens.after(end, false) { a.end } else { end }
	fix_start := if retained_start < start { retained_start } else { start }
	fix_end := if retained_end > end { retained_end } else { end }
	return fix_replace_range(fix_start, fix_end, c.src[fix_start..start] + c.src[end..fix_end])
}

// sty_token_value is the `value` of a token of typescript-estree: its text, without the `#` of a
// PrivateIdentifier.
fn (c &Checker) sty_token_value(token SourceToken) string {
	if token.kind == .private_identifier {
		return c.src[token.start + 1..token.end]
	}
	return c.src[token.start..token.end]
}

// sty_to_next_location is a report from the end of a token to its getNextLocation: the next column,
// the start of the next line at the end of a line, or no end at the end of the file. The rule looks the
// line of the token up in sourceCode.lines, which in a .vue file with lines that do not end at a line
// feed is another one (parser_line_starts).
fn (c &Checker) sty_to_next_location(offset int) Finding {
	if c.vue.line_feeds {
		// The lines are those of the file, also when a wrapper rule of eslint-plugin-vue lints a snippet
		// of the template.
		mut text := c.src
		mut at := offset
		if c.vue_wrap_text.snippet != unsafe { nil } {
			text = c.vue_wrap_text.file
			at = c.vue_wrap_text.snippet.file_offset(offset)
		}
		lines := un_source_lines(text)
		counted := offsets.line_feed_starts(text)
		row := counted.line_index(at)
		column := utf16_length_of(text[counted.start_of(row)..at])
		mut end_line := row + 1
		mut end_column := column + 1
		if column >= utf16_length_of(lines[row]) {
			if end_line >= lines.len {
				return Finding{
					stmt: c.position_range(offset, -1)
				}
			}
			end_line++
			end_column = 0
		}
		return Finding{
			stmt:             c.position_range(offset, offset)
			line_loc:         true
			fixed_line:       row + 1
			fixed_column:     column + 1
			fixed_end_line:   end_line
			fixed_end_column: end_column + 1
		}
	}
	return Finding{
		stmt: c.position_range(offset, sty_next_location(c.src, offset))
	}
}

// sty_next_location ports getNextLocation for the position at the byte offset: the offset of the
// next column (one UTF-16 unit: after a character outside the BMP, a byte offset inside it, which
// is its low surrogate, where ESLint's column + 1 is), the start of the next line at the end of a
// line, and -1 (null) at the end of the file.
fn sty_next_location(src string, offset int) int {
	if offset >= src.len {
		return -1
	}
	c := src[offset]
	if c == `\r` {
		return if offset + 1 < src.len && src[offset + 1] == `\n` { offset + 2 } else { offset + 1 }
	}
	if c == `\n` {
		return offset + 1
	}
	if c >= 0xf0 {
		return offset + 1
	}
	if c >= 0xe0 {
		return offset + 3
	}
	return offset + if c >= 0xc0 { 2 } else { 1 }
}

// sty_option_count reads a count of an option: null and Infinity (the largest finite number, as
// veslint gets it from JavaScript) are max_i32.
fn sty_option_count(value json2.Any) int {
	if value is json2.Null {
		return max_i32
	}
	number := value.f64()
	return if number >= f64(max_i32) { max_i32 } else { int(number) }
}
