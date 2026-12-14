module tsgo

// strip_jsonc removes the comments and the trailing commas of JSON with comments.
pub fn strip_jsonc(text string) string {
	mut out := []u8{cap: text.len}
	mut i := 0
	for i < text.len {
		c := text[i]
		if c == `"` {
			start := i
			i++
			for i < text.len && text[i] != `"` {
				if text[i] == `\\` {
					i++
				}
				i++
			}
			i++
			out << text[start..if i > text.len { text.len } else { i }].bytes()
			continue
		}
		if c == `/` && i + 1 < text.len && text[i + 1] == `/` {
			for i < text.len && text[i] != `\n` {
				i++
			}
			continue
		}
		if c == `/` && i + 1 < text.len && text[i + 1] == `*` {
			i += 2
			for i + 1 < text.len && !(text[i] == `*` && text[i + 1] == `/`) {
				i++
			}
			i += 2
			continue
		}
		if c == `,` {
			j := after_trivia(text, i + 1)
			if j < text.len && text[j] in [`}`, `]`] {
				i++
				continue
			}
		}
		out << c
		i++
	}
	return out.bytestr()
}

// after_trivia is the offset of the first character from `start` that is not in a space or a comment.
fn after_trivia(text string, start int) int {
	mut i := start
	for i < text.len {
		if text[i] in [` `, `\t`, `\n`, `\r`] {
			i++
		} else if text[i] == `/` && i + 1 < text.len && text[i + 1] == `/` {
			for i < text.len && text[i] != `\n` {
				i++
			}
		} else if text[i] == `/` && i + 1 < text.len && text[i + 1] == `*` {
			end := text.index_after('*/', i + 2) or { return text.len }
			i = end + 2
		} else {
			break
		}
	}
	return i
}
