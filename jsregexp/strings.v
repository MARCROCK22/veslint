module jsregexp

// The case conversions of JavaScript on the strings of veslint, which are UTF-8 with a surrogate
// without its pair as the three bytes of its code point. V's own `to_lower` and `to_upper` are not
// them: they map each code point to one (`İ` to `i`, where JavaScript gives `i̇`; `ß` to `ß`, where it
// gives `SS`), and do not know the final sigma.

// lower_case is `s.toLowerCase()`.
pub fn lower_case(s string) string {
	return if s.is_pure_ascii() {
		s.to_lower_ascii()
	} else {
		string_of_units(js_to_lower(units_of_string(s)))
	}
}

// upper_case is `s.toUpperCase()`.
pub fn upper_case(s string) string {
	return if s.is_pure_ascii() {
		s.to_upper_ascii()
	} else {
		string_of_units(js_to_upper(units_of_string(s)))
	}
}

// upper_first is `s.charAt(0).toUpperCase() + s.slice(1)`: half of a surrogate pair has no case.
pub fn upper_first(s string) string {
	size := first_unit_size(s)
	return if size == 0 { s } else { upper_case(s[..size]) + s[size..] }
}

// lower_first is `s.charAt(0).toLowerCase() + s.slice(1)`.
pub fn lower_first(s string) string {
	size := first_unit_size(s)
	return if size == 0 { s } else { lower_case(s[..size]) + s[size..] }
}

// starts_with_upper_case is `s[0] === s[0].toUpperCase()`, false for an empty string.
pub fn starts_with_upper_case(s string) bool {
	size := first_unit_size(s)
	return if size == 0 { s != '' } else { upper_case(s[..size]) == s[..size] }
}

// first_unit_size is the size of the first character of a string when it is one UTF-16 unit, 0 when it
// is a pair or there is none.
fn first_unit_size(s string) int {
	if s == '' || s[0] >= 0xf0 {
		return 0
	}
	size := if s[0] < 0x80 {
		1
	} else if s[0] >= 0xe0 {
		3
	} else {
		2
	}
	return if size <= s.len { size } else { 0 }
}

// units_of_string are the UTF-16 units of a string.
pub fn units_of_string(s string) []u16 {
	mut out := []u16{cap: s.len}
	mut i := 0
	for i < s.len {
		b := u32(s[i])
		mut code := b
		mut size := 1
		if b >= 0xf0 {
			code = b & 0x07
			size = 4
		} else if b >= 0xe0 {
			code = b & 0x0f
			size = 3
		} else if b >= 0xc0 {
			code = b & 0x1f
			size = 2
		}
		for j in 1 .. size {
			if i + j < s.len {
				code = (code << 6) | (u32(s[i + j]) & 0x3f)
			}
		}
		i += size
		append_utf16(mut out, code)
	}
	return out
}

// characters is `[...s]`: a surrogate without its pair is a character by itself.
pub fn characters(s string) []string {
	return utf16_code_points(units_of_string(s)).map(fn (point u32) string {
		mut units := []u16{cap: 2}
		append_utf16(mut units, point)
		return string_of_units(units)
	})
}

// runes_of_string are the code points of a string as `[...s]` reads them: `s.runes()` gives three
// U+FFFD for half of a surrogate pair.
pub fn runes_of_string(s string) []rune {
	return if has_half(s) {
		utf16_code_points(units_of_string(s)).map(rune(it))
	} else {
		s.runes()
	}
}

// string_of_runes is the string of code points, where two halves next to each other are a pair:
// `points.string()` gives U+FFFD for each.
pub fn string_of_runes(points []rune) string {
	if !points.any(it >= 0xd800 && it <= 0xdfff) {
		return points.string()
	}
	mut units := []u16{cap: points.len + 1}
	for point in points {
		append_utf16(mut units, u32(point))
	}
	return string_of_units(units)
}

// has_half tells whether a string has half of a surrogate pair.
fn has_half(s string) bool {
	mut from := s.index_u8(0xed)
	for from >= 0 && from + 1 < s.len {
		if s[from + 1] >= 0xa0 {
			return true
		}
		next := s[from + 1..].index_u8(0xed)
		from = if next < 0 { -1 } else { from + 1 + next }
	}
	return false
}

// string_of_units is the string of UTF-16 units.
pub fn string_of_units(units []u16) string {
	mut out := []u8{cap: units.len * 3}
	mut i := 0
	for i < units.len {
		mut code := u32(units[i])
		i++
		if code >= 0xd800 && code <= 0xdbff && i < units.len && units[i] >= 0xdc00
			&& units[i] <= 0xdfff {
			code = 0x10000 + ((code - 0xd800) << 10) + (u32(units[i]) - 0xdc00)
			i++
		}
		push_point(mut out, code)
	}
	return out.bytestr()
}

// string_of_point is `String.fromCodePoint(code)`: a surrogate gives a string of it alone.
pub fn string_of_point(code u32) string {
	mut out := []u8{cap: 4}
	push_point(mut out, code)
	return out.bytestr()
}

// push_point appends the bytes of a code point, those of a surrogate as if it was another one.
fn push_point(mut out []u8, code u32) {
	if code < 0x80 {
		out << u8(code)
	} else if code < 0x800 {
		out << u8(0xc0 | (code >> 6))
		out << u8(0x80 | (code & 0x3f))
	} else if code < 0x10000 {
		out << u8(0xe0 | (code >> 12))
		out << u8(0x80 | ((code >> 6) & 0x3f))
		out << u8(0x80 | (code & 0x3f))
	} else {
		out << u8(0xf0 | (code >> 18))
		out << u8(0x80 | ((code >> 12) & 0x3f))
		out << u8(0x80 | ((code >> 6) & 0x3f))
		out << u8(0x80 | (code & 0x3f))
	}
}

// well_formed is `s.toWellFormed()`: each surrogate without its pair as U+FFFD, which is also what Node
// writes for it as UTF-8.
pub fn well_formed(s string) string {
	if s.index_u8(0xed) < 0 {
		return s
	}
	// Two halves next to each other are a pair.
	text := string_of_units(units_of_string(s))
	mut out := []u8{cap: text.len}
	for i := 0; i < text.len; i++ {
		if text[i] == 0xed && i + 2 < text.len && text[i + 1] >= 0xa0 {
			out << [u8(0xef), 0xbf, 0xbd]
			i += 2
			continue
		}
		out << text[i]
	}
	return out.bytestr()
}
