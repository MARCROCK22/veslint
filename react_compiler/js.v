module react_compiler

import math
import regexpp
import strconv
import strings

// js_number_string is `String(x)`.
pub fn js_number_string(x f64) string {
	if math.is_nan(x) {
		return 'NaN'
	}
	if x == 0 {
		return '0'
	}
	if x < 0 {
		return '-' + js_number_string(-x)
	}
	if math.is_inf(x, 1) {
		return 'Infinity'
	}
	sci := strconv.ftoa_64(x)
	mantissa, exponent := sci.split_once('e') or { return sci }
	digits := mantissa.replace('.', '')
	k := digits.len
	n := exponent.int() + 1
	if k <= n && n <= 21 {
		return digits + '0'.repeat(n - k)
	}
	if 0 < n && n <= 21 {
		return '${digits[..n]}.${digits[n..]}'
	}
	if -6 < n && n <= 0 {
		return '0.${'0'.repeat(-n)}${digits}'
	}
	sign := if n - 1 < 0 { '-' } else { '+' }
	e := math.abs(n - 1)
	if k == 1 {
		return '${digits}e${sign}${e}'
	}
	return '${digits[..1]}.${digits[1..]}e${sign}${e}'
}

// json_string is JSON.stringify of a string. A surrogate alone is in the string as WTF-8 has it.
pub fn json_string(s string) string {
	mut b := strings.new_builder(s.len + 2)
	b.write_u8(`"`)
	for i := 0; i < s.len; i++ {
		c := s[i]
		if c == 0xed && i + 2 < s.len && s[i + 1] >= 0xa0 {
			unit := (u32(c & 0xf) << 12) | (u32(s[i + 1] & 0x3f) << 6) | u32(s[i + 2] & 0x3f)
			b.write_string('\\u${unit.hex()}')
			i += 2
			continue
		}
		match c {
			`"` {
				b.write_string('\\"')
			}
			`\\` {
				b.write_string('\\\\')
			}
			`\n` {
				b.write_string('\\n')
			}
			`\r` {
				b.write_string('\\r')
			}
			`\t` {
				b.write_string('\\t')
			}
			8 {
				b.write_string('\\b')
			}
			12 {
				b.write_string('\\f')
			}
			else {
				if c < 0x20 {
					b.write_string('\\u00${c.hex()}')
				} else {
					b.write_u8(c)
				}
			}
		}
	}
	b.write_u8(`"`)
	return b.str()
}

// json_primitive is JSON.stringify of a primitive other than undefined.
pub fn json_primitive(p PrimitiveValue) string {
	return match p.kind {
		.undefined { 'undefined' }
		.null { 'null' }
		.boolean { p.b.str() }
		.number {
			if math.is_nan(p.num) || math.is_inf(p.num, 0) {
				'null'
			} else {
				js_number_string(p.num)
			}
		}
		.string_ { json_string(p.str) }
	}
}

// is_hook_name is /^use[A-Z0-9]/.
pub fn is_hook_name(name string) bool {
	return name.len > 3 && name.starts_with('use')
		&& ((name[3] >= `A` && name[3] <= `Z`) || (name[3] >= `0` && name[3] <= `9`))
}

// reserved_words are the words of Keyword.ts: the reserved words, the ones strict mode reserves, and
// the ones it restricts.
const reserved_words = ['break', 'case', 'catch', 'class', 'const', 'continue', 'debugger', 'default',
	'delete', 'do', 'else', 'enum', 'export', 'extends', 'false', 'finally', 'for', 'function',
	'if', 'import', 'in', 'instanceof', 'new', 'null', 'return', 'super', 'switch', 'this', 'throw',
	'true', 'try', 'typeof', 'var', 'void', 'while', 'with', 'let', 'static', 'implements', 'interface',
	'package', 'private', 'protected', 'public', 'eval', 'arguments']

pub fn is_reserved_word(name string) bool {
	return name in reserved_words
}

// js_trim_end is trimEnd(): JavaScript's white space and line terminators.
pub fn js_trim_end(s string) string {
	mut end := s.len
	for end > 0 {
		c := s[end - 1]
		if c == ` ` || (c >= 9 && c <= 13) {
			end--
		} else if end >= 2 && c == 0xa0 && s[end - 2] == 0xc2 {
			end -= 2
		} else if end >= 3 && c >= 0x80 && s[end - 3] in [u8(0xe1), 0xe2, 0xe3, 0xef]
			&& s[end - 3..end] in [' ', ' ', ' ', ' ', ' ', ' ', ' ', ' ', ' ',
				' ', ' ', ' ', ' ', ' ', ' ', ' ', '　', '﻿'] {
			end -= 3
		} else {
			break
		}
	}
	return s[..end]
}

// js_trim is trim().
pub fn js_trim(s string) string {
	mut start := 0
	for start < s.len {
		c := s[start]
		if c == ` ` || (c >= 9 && c <= 13) {
			start++
		} else if c == 0xc2 && start + 1 < s.len && s[start + 1] == 0xa0 {
			start += 2
		} else if c >= 0xe1 && start + 3 <= s.len && js_trim_end(s[start..start + 3]) == '' {
			start += 3
		} else {
			break
		}
	}
	return js_trim_end(s[start..])
}

// js_to_uint32 is ToUint32 of ECMAScript.
fn js_to_uint32(x f64) u32 {
	if math.is_nan(x) || math.is_inf(x, 0) {
		return 0
	}
	m := math.fmod(math.trunc(x), 4294967296.0)
	return u32(i64(if m < 0 { m + 4294967296.0 } else { m }))
}

fn js_to_int32(x f64) i32 {
	return i32(js_to_uint32(x))
}

// js_remainder is `x % y`.
fn js_remainder(x f64, y f64) f64 {
	if math.is_nan(x) || math.is_nan(y) || math.is_inf(x, 0) || y == 0 {
		return math.nan()
	}
	if math.is_inf(y, 0) || x == 0 {
		return x
	}
	return math.fmod(x, y)
}

// js_power is `x ** y` as V8 computes it, which is C's pow but with NaN and ±1 ** ±Infinity.
fn js_power(x f64, y f64) f64 {
	if math.is_nan(y) || ((x == 1 || x == -1) && math.is_inf(y, 0)) {
		return math.nan()
	}
	if y == 0 {
		return 1
	}
	if y == 2 {
		return x * x
	}
	if y == 0.5 {
		if math.is_inf(x, 0) {
			return math.inf(1)
		}
		return if x == 0 { f64(0) } else { math.sqrt(x) }
	}
	return math.pow(x, y)
}

// js_string_to_number is `Number(text)`.
fn js_string_to_number(text string) f64 {
	s := js_trim(text)
	if s == '' {
		return 0
	}
	if s.len > 2 && s[0] == `0` && (s[1] | 0x20) in [`x`, `o`, `b`] {
		radix := match s[1] | 0x20 {
			`x` { 16 }
			`o` { 8 }
			else { 2 }
		}
		mut n := f64(0)
		for c in s[2..] {
			digit := if c.is_digit() {
				int(c - `0`)
			} else if c.is_hex_digit() {
				int((c | 0x20) - `a`) + 10
			} else {
				radix
			}
			if digit >= radix {
				return math.nan()
			}
			n = n * radix + digit
		}
		return n
	}
	negative := s[0] == `-`
	body := if s[0] in [`+`, `-`] { s[1..] } else { s }
	if body == 'Infinity' {
		return math.inf(if negative { -1 } else { 1 })
	}
	// Digits, a fraction and an exponent.
	mut i := 0
	mut digits := 0
	for i < body.len && body[i].is_digit() {
		i++
		digits++
	}
	if i < body.len && body[i] == `.` {
		i++
		for i < body.len && body[i].is_digit() {
			i++
			digits++
		}
	}
	if digits == 0 {
		return math.nan()
	}
	if i < body.len && body[i] in [`e`, `E`] {
		i++
		if i < body.len && body[i] in [`+`, `-`] {
			i++
		}
		start := i
		for i < body.len && body[i].is_digit() {
			i++
		}
		if i == start {
			return math.nan()
		}
	}
	if i != body.len {
		return math.nan()
	}
	value := strconv.atof64(body) or {
		if err.msg().ends_with('value out of range') { math.inf(1) } else { math.nan() }
	}
	return if negative { -value } else { value }
}

// is_valid_identifier is isValidIdentifier of @babel/types: an IdentifierName that is not reserved.
fn is_valid_identifier(name string) bool {
	if name in ['await', 'yield'] || (is_reserved_word(name) && name !in ['eval', 'arguments']) {
		return false
	}
	return regexpp.is_identifier_name(name)
}
