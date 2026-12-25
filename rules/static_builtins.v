module rules

import jsregexp
import math
import math.big

// What the builtin functions of static_functions.v and static_string.v compute, with their
// exceptions (`none`): the URI functions and escape/unescape (ECMA-262's Encode and Decode, and
// Annex B), Math.f16round, Number.prototype.toString (V8's DoubleToRadixCString for a radix other
// than 10), toFixed, toExponential and toPrecision, parseInt and parseFloat.
// What encodeURIComponent leaves as it is: the ASCII word characters and `-.!~*'()`.
const stv_uri_unreserved = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-.!~*'()"

// What encodeURI also leaves as it is, and what decodeURI does not decode.
const stv_uri_reserved = ';/?:@&=+$,#'

// What escape leaves as it is: the ASCII word characters and `@*+-./`.
const stv_escape_unescaped = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_@*+-./'

const stv_hex_digits = '0123456789ABCDEF'

const stv_radix_digits = '0123456789abcdefghijklmnopqrstuvwxyz'

fn stv_ascii_in(c u16, set string) bool {
	return c < 0x80 && set.contains_u8(u8(c))
}

// stv_hex_value is the value of a hexadecimal digit, or -1.
fn stv_hex_value(c u16) int {
	if c >= u16(`0`) && c <= u16(`9`) {
		return int(c) - int(`0`)
	}
	if c >= u16(`a`) && c <= u16(`f`) {
		return int(c) - int(`a`) + 10
	}
	if c >= u16(`A`) && c <= u16(`F`) {
		return int(c) - int(`A`) + 10
	}
	return -1
}

// stv_append_percent appends `%XX`, the byte in uppercase hexadecimal.
fn stv_append_percent(mut out []u16, b u32) {
	out << u16(`%`)
	out << u16(stv_hex_digits[int((b >> 4) & 0xf)])
	out << u16(stv_hex_digits[int(b & 0xf)])
}

// stv_uri_encode ports Encode: the code points that are not unreserved (nor in `extra`) are
// written as the `%XX` of each byte of their UTF-8 encoding; a lone surrogate is a URIError.
fn stv_uri_encode(s []u16, extra string) ?[]u16 {
	mut out := []u16{cap: s.len}
	mut k := 0
	for k < s.len {
		c := s[k]
		if stv_ascii_in(c, stv_uri_unreserved) || stv_ascii_in(c, extra) {
			out << c
			k++
			continue
		}
		if c >= 0xDC00 && c <= 0xDFFF {
			return none
		}
		mut cp := u32(c)
		if c >= 0xD800 && c <= 0xDBFF {
			if k + 1 >= s.len || s[k + 1] < 0xDC00 || s[k + 1] > 0xDFFF {
				return none
			}
			cp = 0x10000 + ((u32(c) - 0xD800) << 10) + (u32(s[k + 1]) - 0xDC00)
			k++
		}
		k++
		if cp < 0x80 {
			stv_append_percent(mut out, cp)
		} else if cp < 0x800 {
			stv_append_percent(mut out, 0xC0 | (cp >> 6))
			stv_append_percent(mut out, 0x80 | (cp & 0x3f))
		} else if cp < 0x10000 {
			stv_append_percent(mut out, 0xE0 | (cp >> 12))
			stv_append_percent(mut out, 0x80 | ((cp >> 6) & 0x3f))
			stv_append_percent(mut out, 0x80 | (cp & 0x3f))
		} else {
			stv_append_percent(mut out, 0xF0 | (cp >> 18))
			stv_append_percent(mut out, 0x80 | ((cp >> 12) & 0x3f))
			stv_append_percent(mut out, 0x80 | ((cp >> 6) & 0x3f))
			stv_append_percent(mut out, 0x80 | (cp & 0x3f))
		}
	}
	return out
}

// stv_percent_byte is ParseHexOctet(s, k + 1) for the `%` at s[k]: the byte its two hexadecimal
// digits write, or -1 when there are not two.
fn stv_percent_byte(s []u16, k int) int {
	if k + 2 >= s.len {
		return -1
	}
	hi := stv_hex_value(s[k + 1])
	lo := stv_hex_value(s[k + 2])
	if hi < 0 || lo < 0 {
		return -1
	}
	return hi * 16 + lo
}

// stv_uri_decode ports Decode: each run of `%XX` sequences is the UTF-8 encoding of a code point,
// except an ASCII character of `preserve`, whose sequence stays as it is; anything else (a `%`
// without two hexadecimal digits, a byte that cannot start or continue the encoding, an overlong
// form, a surrogate, a code point beyond U+10FFFF) is a URIError.
fn stv_uri_decode(s []u16, preserve string) ?[]u16 {
	mut out := []u16{cap: s.len}
	mut k := 0
	for k < s.len {
		c := s[k]
		if c != u16(`%`) {
			out << c
			k++
			continue
		}
		start := k
		b := stv_percent_byte(s, k)
		if b < 0 {
			return none
		}
		k += 2
		if b < 0x80 {
			if stv_ascii_in(u16(b), preserve) {
				out << s[start..k + 1]
			} else {
				out << u16(b)
			}
			k++
			continue
		}
		mut n := 0
		if b & 0xE0 == 0xC0 {
			n = 2
		} else if b & 0xF0 == 0xE0 {
			n = 3
		} else if b & 0xF8 == 0xF0 {
			n = 4
		} else {
			return none
		}
		mut cp := u32(b) & (u32(0x7f) >> u32(n))
		for _ in 1 .. n {
			k++
			if k >= s.len || s[k] != u16(`%`) {
				return none
			}
			next := stv_percent_byte(s, k)
			if next < 0 || next & 0xC0 != 0x80 {
				return none
			}
			k += 2
			cp = (cp << 6) | u32(next & 0x3f)
		}
		minimum := [u32(0), 0, 0x80, 0x800, 0x10000][n]
		if cp < minimum || (cp >= 0xD800 && cp <= 0xDFFF) || cp > 0x10FFFF {
			return none
		}
		jsregexp.append_utf16(mut out, cp)
		k++
	}
	return out
}

// stv_escape ports escape (Annex B): `%XX` for a code unit below 256, `%uXXXX` for the others.
fn stv_escape(s []u16) []u16 {
	mut out := []u16{cap: s.len}
	for c in s {
		if stv_ascii_in(c, stv_escape_unescaped) {
			out << c
		} else if c < 256 {
			stv_append_percent(mut out, u32(c))
		} else {
			out << u16(`%`)
			out << u16(`u`)
			for shift := 12; shift >= 0; shift -= 4 {
				out << u16(stv_hex_digits[int((u32(c) >> u32(shift)) & 0xf)])
			}
		}
	}
	return out
}

// stv_unescape ports unescape (Annex B): `%uXXXX` when there is room for it after a `%` followed
// by `u` (and nothing else then), `%XX` otherwise; what is not a valid escape stays as it is.
fn stv_unescape(s []u16) []u16 {
	mut out := []u16{cap: s.len}
	mut k := 0
	for k < s.len {
		mut c := s[k]
		if c == u16(`%`) {
			if k + 6 <= s.len && s[k + 1] == u16(`u`) {
				mut value := 0
				mut valid := true
				for j in 2 .. 6 {
					h := stv_hex_value(s[k + j])
					if h < 0 {
						valid = false
						break
					}
					value = value * 16 + h
				}
				if valid {
					c = u16(value)
					k += 5
				}
			} else if k + 3 <= s.len {
				b := stv_percent_byte(s, k)
				if b >= 0 {
					c = u16(b)
					k += 2
				}
			}
		}
		out << c
		k++
	}
	return out
}

// stv_f16round ports Math.f16round: the nearest IEEE 754 binary16 value, ties to even, as a
// double. From 65520 (the largest one, 65504, and half a unit) on, it is an infinity.
fn stv_f16round(x f64) f64 {
	if math.is_nan(x) || math.is_inf(x, 0) || x == 0 {
		return x
	}
	a := math.abs(x)
	if a >= 65520 {
		return if x > 0 { math.inf(1) } else { math.inf(-1) }
	}
	// a = m * 2^e with 0.5 <= m < 1: the binary16 exponent is e - 1, at least -14 (below it the
	// numbers are subnormal), and 10 bits of fraction follow the leading one.
	_, e := math.frexp(a)
	exponent := if e - 1 < -14 { -14 } else { e - 1 }
	quantum := math.ldexp(1.0, exponent - 10)
	scaled := a / quantum
	mut rounded := math.floor(scaled)
	rest := scaled - rounded
	if rest > 0.5 || (rest == 0.5 && math.fmod(rounded, 2) != 0) {
		rounded += 1
	}
	result := rounded * quantum
	return if x < 0 { -result } else { result }
}

// stv_double_exponent ports V8's Double::Exponent: the exponent of the double as an integer
// significand times a power of two (-1074 for zero and the subnormals).
fn stv_double_exponent(d f64) int {
	biased := int((math.f64_bits(d) >> 52) & 0x7ff)
	return if biased == 0 { -1074 } else { biased - 1075 }
}

// stv_number_to_radix ports V8's DoubleToRadixCString: the fraction digits go only as far as the
// precision of the double, the last one rounded to even, with the carry going up through the
// digits already written; the integer digits beyond the precision of the double are zeros.
fn stv_number_to_radix(value f64, radix int) string {
	if math.is_nan(value) {
		return 'NaN'
	}
	if math.is_inf(value, 0) {
		return if value > 0 { 'Infinity' } else { '-Infinity' }
	}
	// V8 answers a one-digit integer, zero included, before DoubleToRadixCString.
	if value == 0 {
		return '0'
	}
	negative := value < 0
	v := if negative { -value } else { value }
	mut integer := math.floor(v)
	mut fraction := v - integer
	mut delta := 0.5 * (math.nextafter(v, math.inf(1)) - v)
	delta = math.max(math.nextafter(0.0, 1.0), delta)
	mut fraction_digits := []u8{}
	if fraction >= delta {
		for {
			fraction *= radix
			delta *= radix
			digit := int(fraction)
			fraction_digits << stv_radix_digits[digit]
			fraction -= digit
			if fraction > 0.5 || (fraction == 0.5 && digit & 1 == 1) {
				if fraction + delta > 1 {
					// Round up, carrying over the digits already written; past the first one, into
					// the integer part.
					for {
						if fraction_digits.len == 0 {
							integer += 1
							break
						}
						last := stv_radix_digits.index_u8(fraction_digits.pop())
						if last + 1 < radix {
							fraction_digits << stv_radix_digits[last + 1]
							break
						}
					}
					break
				}
			}
			if fraction < delta {
				break
			}
		}
	}
	mut integer_digits := []u8{}
	for stv_double_exponent(integer / radix) > 0 {
		integer /= radix
		integer_digits << u8(`0`)
	}
	for {
		remainder := math.fmod(integer, radix)
		integer_digits << stv_radix_digits[int(remainder)]
		integer = (integer - remainder) / radix
		if integer <= 0 {
			break
		}
	}
	mut out := []u8{cap: integer_digits.len + fraction_digits.len + 2}
	if negative {
		out << u8(`-`)
	}
	for i := integer_digits.len - 1; i >= 0; i-- {
		out << integer_digits[i]
	}
	if fraction_digits.len > 0 {
		out << u8(`.`)
		out << fraction_digits
	}
	return out.bytestr()
}

// stv_number_to_string ports Number.prototype.toString(radix) on the number `x`: ToString for 10, a
// RangeError for a radix outside 2..36, and V8's DoubleToRadixCString for the others.
fn stv_number_to_string(x f64, radix f64) ?string {
	if radix == 10 {
		return js_number_to_string(x)
	}
	if !(radix >= 2 && radix <= 36) {
		return none
	}
	return stv_number_to_radix(x, int(radix))
}

// stv_parse_int ports parseInt(string, radix), V8's StringToIntHelper: exact for the radix 10 and
// the powers of 2, and for the others with the rounding of its parts of 32 bits.
fn stv_parse_int(input []u16, radix_number f64) f64 {
	mut i := 0
	for i < input.len && is_js_space(rune(input[i])) {
		i++
	}
	mut negative := false
	if i < input.len && (input[i] == `-` || input[i] == `+`) {
		negative = input[i] == `-`
		i++
	}
	mut radix := int(stv_to_int32(radix_number))
	if radix != 0 && (radix < 2 || radix > 36) {
		return math.nan()
	}
	if (radix == 0 || radix == 16) && i + 1 < input.len && input[i] == `0`
		&& (input[i + 1] == `x` || input[i + 1] == `X`) {
		i += 2
		radix = 16
	}
	if radix == 0 {
		radix = 10
	}
	mut digits := []u8{}
	first := i
	for i < input.len {
		c := input[i]
		digit := if c >= `0` && c <= `9` {
			int(c - `0`)
		} else if c >= `a` && c <= `z` {
			int(c - `a`) + 10
		} else if c >= `A` && c <= `Z` {
			int(c - `A`) + 10
		} else {
			99
		}
		if digit >= radix {
			break
		}
		if digit > 0 || digits.len > 0 {
			digits << u8(digit)
		}
		i++
	}
	if i == first {
		return math.nan()
	}
	mut value := 0.0
	if radix == 10 || radix & (radix - 1) == 0 {
		if digits.len > 1100 {
			value = math.inf(1)
		} else {
			mut n := big.zero_int
			base := big.integer_from_int(radix)
			for d in digits {
				n = n * base + big.integer_from_int(int(d))
			}
			value = integer_to_f64(n)
		}
	} else {
		mut at := 0
		for {
			mut part := u32(0)
			mut multiplier := u32(1)
			for at < digits.len {
				m := multiplier * u32(radix)
				if m > u32(0xffffffff) / 36 {
					break
				}
				part = part * u32(radix) + digits[at]
				multiplier = m
				at++
			}
			value = value * multiplier + part
			if at >= digits.len || math.is_inf(value, 1) {
				break
			}
		}
	}
	return if negative { -value } else { value }
}

// stv_to_fixed ports Number.prototype.toFixed with exact arithmetic; none for the RangeError of a
// number of digits outside 0..100.
fn stv_to_fixed(x f64, digits f64) ?string {
	if math.is_nan(digits) || digits < 0 || digits > 100 {
		return none
	}
	if math.is_nan(x) || math.is_inf(x, 0) || math.abs(x) >= 1e21 {
		return js_number_to_string(x)
	}
	f := int(digits)
	// |x| is mantissa × 2^exponent.
	bits := math.f64_bits(math.abs(x))
	biased := int((bits >> 52) & 0x7ff)
	fraction := bits & 0xfffffffffffff
	mantissa := if biased == 0 { fraction } else { fraction | (u64(1) << 52) }
	exponent := if biased == 0 { -1074 } else { biased - 1075 }
	mut n := big.integer_from_u64(mantissa) * big.integer_from_int(10).pow(u32(f))
	if exponent >= 0 {
		n = n.left_shift(u32(exponent))
	} else {
		divisor := big.one_int.left_shift(u32(-exponent))
		quotient, remainder := n.div_mod(divisor)
		// The integer closest to x × 10^f; of two equally close, the larger one.
		n = if remainder.left_shift(1) >= divisor { quotient + big.one_int } else { quotient }
	}
	mut text := n.str()
	if f > 0 {
		if text.len <= f {
			text = '0'.repeat(f + 1 - text.len) + text
		}
		text = text[..text.len - f] + '.' + text[text.len - f..]
	}
	return if x < 0 { '-' + text } else { text }
}

// stv_significant gives, for a finite x > 0, the integer n of `count` decimal digits and the
// exponent e with n × 10^(e - count + 1) as close to x as possible (of two, the larger one): the
// digits of toExponential and toPrecision, with exact arithmetic.
fn stv_significant(x f64, count int) (string, int) {
	bits := math.f64_bits(x)
	biased := int((bits >> 52) & 0x7ff)
	fraction := bits & 0xfffffffffffff
	mantissa := if biased == 0 { fraction } else { fraction | (u64(1) << 52) }
	exponent := if biased == 0 { -1074 } else { biased - 1075 }
	// x = numerator / denominator
	mut numerator := big.integer_from_u64(mantissa)
	mut denominator := big.one_int
	if exponent >= 0 {
		numerator = numerator.left_shift(u32(exponent))
	} else {
		denominator = denominator.left_shift(u32(-exponent))
	}
	ten := big.integer_from_int(10)
	// e with 10^e <= x < 10^(e + 1), from an estimate corrected exactly.
	mut e := int(math.floor(math.log10(x)))
	for {
		low_ok := if e >= 0 {
			numerator >= ten.pow(u32(e)) * denominator
		} else {
			numerator * ten.pow(u32(-e)) >= denominator
		}
		if !low_ok {
			e--
			continue
		}
		high_ok := if e + 1 >= 0 {
			numerator < ten.pow(u32(e + 1)) * denominator
		} else {
			numerator * ten.pow(u32(-(e + 1))) < denominator
		}
		if !high_ok {
			e++
			continue
		}
		break
	}
	// n = round(x / 10^k), half up.
	k := e - count + 1
	mut dividend := numerator
	mut divisor := denominator
	if k >= 0 {
		divisor = divisor * ten.pow(u32(k))
	} else {
		dividend = dividend * ten.pow(u32(-k))
	}
	quotient, remainder := dividend.div_mod(divisor)
	mut n := if remainder.left_shift(1) >= divisor { quotient + big.one_int } else { quotient }
	if n == ten.pow(u32(count)) {
		n = ten.pow(u32(count - 1))
		e++
	}
	return n.str(), e
}

// stv_exponent_text is the `e+N` or `e-N` of an exponential notation.
fn stv_exponent_text(e int) string {
	return if e < 0 { 'e-${-e}' } else { 'e+${e}' }
}

// stv_to_exponential ports Number.prototype.toExponential; none for the RangeError of a number of
// digits outside 0..100. Without digits, the shortest ones that give the number back.
fn stv_to_exponential(x f64, digits f64, shortest bool) ?string {
	if math.is_nan(x) || math.is_inf(x, 0) {
		return js_number_to_string(x)
	}
	if digits < 0 || digits > 100 {
		return none
	}
	sign := if x < 0 { '-' } else { '' }
	value := math.abs(x)
	mut text := ''
	mut e := 0
	if value == 0 {
		text = '0'.repeat(if shortest { 1 } else { int(digits) + 1 })
	} else if shortest {
		// The digits of Number::toString: its text without the point, the exponent and the zeros
		// at both ends.
		shown := js_number_to_string(value)
		mantissa := shown.all_before('e')
		shown_exponent := if shown.contains('e') { shown.all_after('e').int() } else { 0 }
		point := mantissa.index('.') or { mantissa.len }
		all_digits := mantissa.replace('.', '')
		leading := all_digits.len - all_digits.trim_left('0').len
		text = all_digits.trim_left('0').trim_right('0')
		e = point - 1 - leading + shown_exponent
	} else {
		text, e = stv_significant(value, int(digits) + 1)
	}
	if text.len > 1 {
		text = text[..1] + '.' + text[1..]
	}
	return sign + text + stv_exponent_text(e)
}

// stv_to_precision ports Number.prototype.toPrecision with a precision; none for the RangeError of
// one outside 1..100.
fn stv_to_precision(x f64, precision f64) ?string {
	if math.is_nan(x) || math.is_inf(x, 0) {
		return js_number_to_string(x)
	}
	if precision < 1 || precision > 100 {
		return none
	}
	p := int(precision)
	sign := if x < 0 { '-' } else { '' }
	value := math.abs(x)
	mut text := '0'.repeat(p)
	mut e := 0
	if value != 0 {
		text, e = stv_significant(value, p)
		if e < -6 || e >= p {
			if p > 1 {
				text = text[..1] + '.' + text[1..]
			}
			return sign + text + stv_exponent_text(e)
		}
	}
	if e == p - 1 {
		return sign + text
	}
	if e >= 0 {
		return sign + text[..e + 1] + '.' + text[e + 1..]
	}
	return sign + '0.' + '0'.repeat(-(e + 1)) + text
}

fn stv_math_unary(name string, x f64) f64 {
	if math.is_nan(x) {
		return x
	}
	return match name {
		'Math.abs' {
			// The sign bit cleared: Math.abs(-0) is +0, where math.abs gives -0.
			math.f64_from_bits(math.f64_bits(x) & 0x7fffffffffffffff)
		}
		'Math.ceil' {
			math.ceil(x)
		}
		'Math.floor' {
			math.floor(x)
		}
		'Math.sign' {
			if x > 0 {
				1
			} else if x < 0 {
				-1
			} else {
				x
			}
		}
		'Math.trunc' {
			math.trunc(x)
		}
		else {
			// Math.round: ties toward +Infinity, and -0 for -0.5 <= x < 0.
			if math.is_inf(x, 0) || x == math.floor(x) {
				x
			} else if x < 0 && x >= -0.5 {
				-0.0
			} else {
				r := math.floor(x)
				if x - r >= 0.5 { r + 1 } else { r }
			}
		}
	}
}

fn stv_math_extreme(max bool, numbers []f64) f64 {
	mut result := if max { math.inf(-1) } else { math.inf(1) }
	for n in numbers {
		if math.is_nan(n) {
			return n
		}
		if max {
			if n > result || (n == 0 && result == 0 && !math.signbit(n)) {
				result = n
			}
		} else if n < result || (n == 0 && result == 0 && math.signbit(n)) {
			result = n
		}
	}
	return result
}

// stv_parse_float ports parseFloat(string): the longest StrDecimalLiteral prefix.
fn stv_parse_float(input []u16) f64 {
	s := js_trim(stv_units_string(input)) + ' '
	mut i := 0
	if s[i] == `+` || s[i] == `-` {
		i++
	}
	if s[i..].starts_with('Infinity') {
		return if s[0] == `-` { math.inf(-1) } else { math.inf(1) }
	}
	mut digits := 0
	for i < s.len && s[i].is_digit() {
		i++
		digits++
	}
	if i < s.len && s[i] == `.` {
		i++
		for i < s.len && s[i].is_digit() {
			i++
			digits++
		}
	}
	if digits == 0 {
		return math.nan()
	}
	mut end := i
	if i < s.len && (s[i] == `e` || s[i] == `E`) {
		mut j := i + 1
		if j < s.len && (s[j] == `+` || s[j] == `-`) {
			j++
		}
		start := j
		for j < s.len && s[j].is_digit() {
			j++
		}
		if j > start {
			end = j
		}
	}
	mut text := s[..end]
	if text.ends_with('.') {
		text += '0'
	}
	if text.starts_with('.') || text.starts_with('-.') || text.starts_with('+.') {
		text = text.replace('.', '0.')
	}
	return js_atof64(text) or { math.nan() }
}

// stv_clamp_index ports the relative index of slice/at: negatives count from the end.
fn stv_relative(value f64, len int) int {
	if value < 0 {
		return int(math.max(f64(len) + value, 0))
	}
	return int(math.min(value, f64(len)))
}

fn stv_clamp(value f64, len int) int {
	return int(math.min(math.max(value, 0), f64(len)))
}
