module acorn

// acorn 8.19.2's identifier.js and whitespace.js.

// code_point_at decodes the character of `s` at byte `i`: its code point and its length in bytes
// (-1, 0 at the end).
fn code_point_at(s string, i int) (int, int) {
	if i < 0 || i >= s.len {
		return -1, 0
	}
	c := int(s[i])
	if c < 0x80 {
		return c, 1
	}
	if c >= 0xf0 && i + 3 < s.len {
		return ((c & 7) << 18) | ((int(s[i + 1]) & 0x3f) << 12) | ((int(s[i + 2]) & 0x3f) << 6) | (int(s[i + 3]) & 0x3f), 4
	}
	if c >= 0xe0 && i + 2 < s.len {
		return ((c & 15) << 12) | ((int(s[i + 1]) & 0x3f) << 6) | (int(s[i + 2]) & 0x3f), 3
	}
	if c >= 0xc0 && i + 1 < s.len {
		return ((c & 31) << 6) | (int(s[i + 1]) & 0x3f), 2
	}
	return c, 1
}

fn in_ranges(code int, ranges []u16) bool {
	mut lo := 0
	mut hi := ranges.len / 2
	for lo < hi {
		mid := (lo + hi) / 2
		if code < int(ranges[2 * mid]) {
			hi = mid
		} else if code > int(ranges[2 * mid + 1]) {
			lo = mid + 1
		} else {
			return true
		}
	}
	return false
}

fn in_astral_set(code int, set []int) bool {
	mut pos := 0x10000
	for i := 0; i < set.len; i += 2 {
		pos += set[i]
		if pos > code {
			return false
		}
		pos += set[i + 1]
		if pos >= code {
			return true
		}
	}
	return false
}

// is_identifier_start is acorn's isIdentifierStart (`astral`: of ECMAScript 6 and later, always so
// here except where acorn leaves the argument out, which takes no character away).
pub fn is_identifier_start(code int) bool {
	if code < 65 {
		return code == 36
	}
	if code < 91 {
		return true
	}
	if code < 97 {
		return code == 95
	}
	if code < 123 {
		return true
	}
	if code <= 0xffff {
		return code >= 0xaa && in_ranges(code, id_start_ranges)
	}
	return in_astral_set(code, astral_id_start_codes)
}

// is_identifier_char is acorn's isIdentifierChar.
pub fn is_identifier_char(code int) bool {
	if code < 48 {
		return code == 36
	}
	if code < 58 {
		return true
	}
	if code < 65 {
		return false
	}
	if code < 91 {
		return true
	}
	if code < 97 {
		return code == 95
	}
	if code < 123 {
		return true
	}
	if code <= 0xffff {
		return code >= 0xaa && in_ranges(code, id_part_ranges)
	}
	return in_astral_set(code, astral_id_start_codes) || in_astral_set(code, astral_id_codes)
}

// is_non_ascii_whitespace: a character of nonASCIIwhitespace.
fn is_non_ascii_whitespace(code int) bool {
	return code == 0x1680 || (code >= 0x2000 && code <= 0x200a)
		|| code in [0x202f, 0x205f, 0x3000, 0xfeff]
}

fn is_new_line(code int) bool {
	return code == 10 || code == 13 || code == 0x2028 || code == 0x2029
}

// new_line_len is the length in bytes of the line terminator at `i` (0: none; `\r\n` counts 1).
@[inline]
fn new_line_len(s string, i int) int {
	c := s[i]
	if c == `\n` || c == `\r` {
		return 1
	}
	if c == 0xe2 && i + 2 < s.len && s[i + 1] == 0x80 && (s[i + 2] == 0xa8 || s[i + 2] == 0xa9) {
		return 3
	}
	return 0
}

// has_line_break is lineBreak.test(input.slice(from, to)).
fn has_line_break(s string, from int, to int) bool {
	end := if to > s.len { s.len } else { to }
	for i := from; i < end; i++ {
		if new_line_len(s, i) > 0 {
			return true
		}
	}
	return false
}

// skip_whitespace is where skipWhitespaceModule's match from `from` ends: past white space and
// comments, before a comment without an end.
fn skip_whitespace(s string, from int) int {
	mut i := from
	for i < s.len {
		c := s[i]
		if c == ` ` || (c >= 9 && c <= 13) {
			i++
		} else if c == `/` && i + 1 < s.len && s[i + 1] == `/` {
			i += 2
			for i < s.len && new_line_len(s, i) == 0 {
				i++
			}
		} else if c == `/` && i + 1 < s.len && s[i + 1] == `*` {
			end := s.index_after('*/', i + 2) or { return i }
			i = end + 2
		} else if c >= 0x80 {
			code, n := code_point_at(s, i)
			if code != 0xa0 && !is_new_line(code) && !is_non_ascii_whitespace(code) {
				return i
			}
			i += n
		} else {
			return i
		}
	}
	return i
}

// starts_at: `word` is in `s` at byte `i`.
@[inline]
fn starts_at(s string, i int, word string) bool {
	return i >= 0 && i + word.len <= s.len && s[i..i + word.len] == word
}
