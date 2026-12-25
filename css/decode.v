module css

import strings

// css-tree's lib/utils: the texts of identifiers, strings and URLs from their source, and back.

// decode_escapes appends the text between two offsets with its escapes decoded. A backslash at
// `last`, the last character of the token before its closing one, gives `rest` instead.
fn decode_escapes(source string, start int, last int, ending bool) string {
	if source.index_u8(`\\`) == -1 {
		return slice(source, start, last + 1)
	}
	mut b := strings.new_builder(source.len)
	for i := start; i <= last; i++ {
		if source[i] != `\\` {
			b.write_u8(source[i])
			continue
		}
		if i == last {
			if ending && i != source.len - 1 {
				return slice(source, i + 1, source.len)
			}
			break
		}
		i++
		code := source[i]
		if is_valid_escape(`\\`, code) {
			end := consume_escaped(source, i - 1)
			b.write_string(decode_escaped(slice(source, i, end)))
			i = end - 1
		} else if code == `\r` && char_at(source, i + 1) == `\n` {
			i++
		}
	}
	return b.str()
}

// decode_ident is the name an identifier stands for.
pub fn decode_ident(source string) string {
	return decode_escapes(source, 0, source.len - 1, false)
}

// decode_string is the text of a string with its quotes, or without them.
pub fn decode_string(source string) string {
	first := char_at(source, 0)
	quoted := first == `"` || first == `'`
	start := if quoted { 1 } else { 0 }
	last := if quoted && source.len > 1 && source[source.len - 1] == first {
		source.len - 2
	} else {
		source.len - 1
	}
	return decode_escapes(source, start, last, true)
}

// decode_url is the address of a `url(…)` token.
pub fn decode_url(source string) string {
	mut start := 4
	mut last := if char_at(source, source.len - 1) == `)` { source.len - 2 } else { source.len - 1 }
	for start < last && is_white_space(source[start]) {
		start++
	}
	for start < last && is_white_space(source[last]) {
		last--
	}
	return decode_escapes(source, start, last, true)
}

// encode_ident is the source of an identifier.
pub fn encode_ident(name string) string {
	if name == '-' {
		return '\\-'
	}
	mut b := strings.new_builder(name.len + 4)
	for i, c in name {
		if c == 0 {
			b.write_string('\uFFFD')
		} else if c <= 0x1F || c == 0x7F
			|| (is_digit(c) && (i == 0 || (i == 1 && name[0] == `-`))) {
			b.write_string('\\${short_hex(c)} ')
		} else {
			if !is_name(c) {
				b.write_u8(`\\`)
			}
			b.write_u8(c)
		}
	}
	return b.str()
}

// encode_string is the source of a string, with double quotes.
pub fn encode_string(text string) string {
	mut b := strings.new_builder(text.len + 4)
	b.write_u8(`"`)
	mut after_hex := false
	for c in text {
		if c == 0 {
			b.write_string('\uFFFD')
			continue
		}
		if c <= 0x1F || c == 0x7F {
			b.write_u8(`\\`)
			b.write_string(short_hex(c))
			after_hex = true
			continue
		}
		if c == `"` || c == `\\` {
			b.write_u8(`\\`)
		} else if after_hex && (is_hex_digit(c) || is_white_space(c)) {
			b.write_u8(` `)
		}
		b.write_u8(c)
		after_hex = false
	}
	b.write_u8(`"`)
	return b.str()
}

// encode_url is the source of a URL, `url(` and all.
pub fn encode_url(text string) string {
	mut b := strings.new_builder(text.len + 8)
	b.write_string('url(')
	mut after_hex := false
	for c in text {
		if c == 0 {
			b.write_string('\uFFFD')
			continue
		}
		if c <= 0x1F || c == 0x7F {
			b.write_u8(`\\`)
			b.write_string(short_hex(c))
			after_hex = true
			continue
		}
		if c in [` `, `\\`, `"`, `'`, `(`, `)`] {
			b.write_u8(`\\`)
		} else if after_hex && is_hex_digit(c) {
			b.write_u8(` `)
		}
		b.write_u8(c)
		after_hex = false
	}
	b.write_u8(`)`)
	return b.str()
}

// short_hex is a code in base 16 without zeros before it.
fn short_hex(c u8) string {
	return int(c).hex()
}
