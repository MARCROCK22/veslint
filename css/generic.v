module css

import jsregexp

// The types that are not definitions (`<length>`, `<ident>`…): css-tree's lib/lexer/generic*.js. Each
// gives how many tokens it takes from the current one, 0 when it does not match.

enum Generic as u8 {
	nothing
	token_type
	percentage
	zero
	number
	integer
	custom_ident
	dashed_ident
	custom_property_name
	hex_color
	id_selector
	an_plus_b
	urange
	declaration_value
	any_value
	dimension
	angle
	decibel
	frequency
	flex
	length
	resolution
	semitones
	time
	attr_unit
	tailwind_number
	tailwind_utility
}

const generic_token_types = {
	'ident-token':      Tok.ident
	'function-token':   .function
	'at-keyword-token': .at_keyword
	'hash-token':       .hash
	'string-token':     .string
	'bad-string-token': .bad_string
	'url-token':        .url
	'bad-url-token':    .bad_url
	'delim-token':      .delim
	'number-token':     .number
	'percentage-token': .percentage
	'dimension-token':  .dimension
	'whitespace-token': .white_space
	'CDO-token':        .cdo
	'CDC-token':        .cdc
	'colon-token':      .colon
	'semicolon-token':  .semicolon
	'comma-token':      .comma
	'[-token':          .left_square
	']-token':          .right_square
	'(-token':          .left_paren
	')-token':          .right_paren
	'{-token':          .left_curly
	'}-token':          .right_curly
	'string':           .string
	'ident':            .ident
}

const generic_types = {
	'percentage':           Generic.percentage
	'zero':                 .zero
	'number':               .number
	'integer':              .integer
	'custom-ident':         .custom_ident
	'dashed-ident':         .dashed_ident
	'custom-property-name': .custom_property_name
	'hex-color':            .hex_color
	'id-selector':          .id_selector
	'an-plus-b':            .an_plus_b
	'urange':               .urange
	'declaration-value':    .declaration_value
	'any-value':            .any_value
	'dimension':            .dimension
	'angle':                .angle
	'decibel':              .decibel
	'frequency':            .frequency
	'flex':                 .flex
	'length':               .length
	'resolution':           .resolution
	'semitones':            .semitones
	'time':                 .time
	'attr-unit':            .attr_unit
}

const css_wide_keywords = ['initial', 'inherit', 'unset', 'revert', 'revert-layer', 'revert-rule']

const unit_groups = ['length', 'angle', 'time', 'frequency', 'resolution', 'flex', 'decibel',
	'semitones']

// is_math: the function token is one that css-tree takes for a value of the type.
fn is_math(generic Generic, name string) bool {
	if name.len < 4 || name.len > 13 {
		return false
	}
	function := in_lower_case(name[..name.len - 1])
	if function in ['calc', '-moz-calc', '-webkit-calc', 'min', 'max', 'clamp', 'round', 'mod',
		'rem', 'hypot', 'abs'] {
		return true
	}
	return match generic {
		.number, .integer {
			function in ['sin', 'cos', 'tan', 'pow', 'sqrt', 'log', 'exp', 'sign']
		}
		.percentage {
			false
		}
		else {
			function in ['asin', 'acos', 'atan', 'atan2']
		}
	}
}

@[inline]
fn (m &Matcher) at(offset int) Token {
	i := m.index + offset
	return if i < m.tokens.len { m.tokens[i] } else { Token{} }
}

fn (m &Matcher) generic(node &GraphNode, range &Def) int {
	token := m.at(0)
	if token.typ == .eof {
		return 0
	}
	kind := node.generic
	match kind {
		.token_type {
			return if u8(token.typ) == u8(node.test) { 1 } else { 0 }
		}
		.percentage, .number, .integer, .dimension, .angle, .decibel, .frequency, .flex, .length,
		.resolution, .semitones, .time {
			if token.typ == .function && is_math(kind, token.value) {
				return m.balanced(true, false)
			}
		}
		else {}
	}
	value := token.value
	matched := match kind {
		.percentage {
			token.typ == .percentage && !out_of_range(range, value, value.len - 1)
		}
		.zero {
			token.typ == .number && js_number(value) == 0
		}
		.number {
			end := consume_number(value, 0)
			(end == value.len || is_ie_hack(value, end)) && !out_of_range(range, value, end)
		}
		.integer {
			token.typ == .number && is_integer(value) && !out_of_range(range, value, value.len)
		}
		.custom_ident {
			token.typ == .ident && in_lower_case(value) !in css_wide_keywords
				&& !(value.len == 7 && in_lower_case(value) == 'default')
		}
		.dashed_ident {
			token.typ == .ident && is_custom_property(value)
		}
		.custom_property_name {
			token.typ == .ident && is_custom_property(value) && value.len > 2
		}
		.hex_color {
			token.typ == .hash && is_hex_color(value)
		}
		.id_selector {
			token.typ == .hash
				&& is_identifier_start(char_at(value, 1), char_at(value, 2), char_at(value, 3))
		}
		.attr_unit {
			(token.typ == .delim && value == '%')
				|| (token.typ == .ident && m.lexer.is_unit(jsregexp.lower_case(value)))
		}
		.an_plus_b {
			return m.an_plus_b()
		}
		.urange {
			return m.urange()
		}
		.declaration_value {
			return m.balanced(false, true)
		}
		.any_value {
			return m.balanced(false, false)
		}
		.length {
			(token.typ == .number && js_number(value) == 0)
				|| (token.typ == .dimension && m.dimension(value, 'length', range))
		}
		.dimension {
			token.typ == .dimension && m.dimension(value, '', range)
		}
		.angle, .decibel, .frequency, .flex, .resolution, .semitones, .time {
			token.typ == .dimension && m.dimension(value, kind.str(), range)
		}
		.tailwind_number, .tailwind_utility {
			return m.tailwind_generic(kind)
		}
		.token_type, .nothing {
			false
		}
	}
	return if matched { 1 } else { 0 }
}

fn (m &Matcher) dimension(value string, group string, range &Def) bool {
	end := consume_number(value, 0)
	if group != '' {
		mut unit := value[end..]
		slash := unit.index_u8(`\\`)
		if slash != -1 && is_ie_hack(value, end + slash) {
			unit = unit[..slash]
		}
		if in_lower_case(unit) !in m.lexer.units[group] {
			return false
		}
	}
	return !out_of_range(range, value, end)
}

// is_ie_hack: the text ends in `\9` or another digit, from the offset.
fn is_ie_hack(value string, offset int) bool {
	return offset == value.len - 2 && offset >= 0 && value[offset] == `\\`
		&& is_digit(value[offset + 1])
}

fn is_integer(value string) bool {
	start := if value[0] == `+` || value[0] == `-` { 1 } else { 0 }
	for i in start .. value.len {
		if !is_digit(value[i]) {
			return false
		}
	}
	return true
}

fn is_hex_color(value string) bool {
	if value.len !in [4, 5, 7, 9] {
		return false
	}
	for c in value[1..] {
		if !is_hex_digit(c) {
			return false
		}
	}
	return true
}

fn out_of_range(range &Def, value string, end int) bool {
	if range == unsafe { nil } {
		return false
	}
	text := if end < 0 { '' } else { value[..end] }
	if text == '' {
		return (range.low.set && range.low.unit == '' && 0 < range.low.number)
			|| (range.high.set && range.high.unit == '' && 0 > range.high.number)
	}
	if !has_number(text) {
		return true
	}
	number := js_number(text)
	return (range.low.set && range.low.unit == '' && number < range.low.number)
		|| (range.high.set && range.high.unit == '' && number > range.high.number)
}

// has_number: the text of a number token, or of what stands for one, has digits: `Number(text)` is
// not NaN.
fn has_number(text string) bool {
	start := if text[0] == `+` || text[0] == `-` { 1 } else { 0 }
	return is_digit(char_at(text, start))
		|| (char_at(text, start) == `.` && is_digit(char_at(text, start + 1)))
}

// js_number is the value of the text of a number token, close enough to compare it with an integer.
fn js_number(text string) f64 {
	mut i := 0
	mut negative := false
	if text.len > 0 && (text[0] == `+` || text[0] == `-`) {
		negative = text[0] == `-`
		i++
	}
	mut mantissa := f64(0)
	mut exponent := 0
	for i < text.len && is_digit(text[i]) {
		mantissa = mantissa * 10 + f64(text[i] - `0`)
		i++
	}
	if char_at(text, i) == `.` {
		i++
		for i < text.len && is_digit(text[i]) {
			mantissa = mantissa * 10 + f64(text[i] - `0`)
			exponent--
			i++
		}
	}
	if lower(char_at(text, i)) == `e` {
		i++
		mut sign := 1
		if char_at(text, i) == `-` {
			sign = -1
			i++
		} else if char_at(text, i) == `+` {
			i++
		}
		mut written := 0
		for i < text.len && is_digit(text[i]) {
			if written < 100000 {
				written = written * 10 + int(text[i] - `0`)
			}
			i++
		}
		exponent += sign * written
	}
	if mantissa != 0 {
		for exponent > 0 && mantissa < 1e300 {
			mantissa *= 10
			exponent--
		}
		for exponent < 0 && mantissa > 0 {
			mantissa /= 10
			exponent++
		}
	}
	return if negative { -mantissa } else { mantissa }
}

// balanced is consumeFunction (`function`: up to the end of the function), declarationValue
// (`declaration`: up to a `;` or a `!` outside of blocks) or anyValue.
fn (m &Matcher) balanced(function bool, declaration bool) int {
	mut closers := []Tok{}
	mut closer := Tok.eof
	mut length := 0
	for {
		token := m.at(length)
		if token.typ == .eof {
			break
		}
		match token.typ {
			.bad_string, .bad_url {
				if !function {
					break
				}
			}
			.right_curly, .right_paren, .right_square {
				if token.typ != closer {
					break
				}
				closer = closers.pop()
				if function && closers.len == 0 {
					length++
					break
				}
			}
			.semicolon {
				if declaration && closer == .eof {
					break
				}
			}
			.delim {
				if declaration && closer == .eof && token.value == '!' {
					break
				}
			}
			.function, .left_paren, .left_square, .left_curly {
				closers << closer
				closer = balance_pair(token.typ)
			}
			else {}
		}
		length++
	}
	return length
}

@[inline]
fn (t Token) is_delim(code u8) bool {
	return t.typ == .delim && t.value[0] == code
}

fn (m &Matcher) skip_sc(from int) int {
	mut offset := from
	for m.at(offset).typ in [.white_space, .comment] {
		offset++
	}
	return offset
}

// integer is checkInteger: the text of a token from `start` is an integer, and the token at `offset`
// the last one taken.
fn (t Token) integer(start int, disallow_sign bool, offset int) int {
	if t.typ == .eof {
		return 0
	}
	mut i := start
	code := char_at(t.value, i)
	if code == `+` || code == `-` {
		if disallow_sign {
			return 0
		}
		i++
	}
	for i < t.value.len {
		if !is_digit(t.value[i]) {
			return 0
		}
		i++
	}
	return offset + 1
}

fn (m &Matcher) consume_b(from int) int {
	mut offset := m.skip_sc(from)
	mut token := m.at(offset)
	if token.typ == .eof {
		return from
	}
	mut sign := false
	if token.typ != .number {
		if !token.is_delim(`+`) && !token.is_delim(`-`) {
			return from
		}
		sign = true
		offset = m.skip_sc(offset + 1)
		token = m.at(offset)
		if token.typ != .number {
			return 0
		}
	}
	if !sign && token.value[0] != `+` && token.value[0] != `-` {
		return 0
	}
	return token.integer(if sign { 0 } else { 1 }, sign, offset)
}

fn (m &Matcher) signless_after(offset int) int {
	at := m.skip_sc(offset)
	return m.at(at).integer(0, true, at)
}

fn (m &Matcher) an_plus_b() int {
	mut token := m.at(0)
	mut offset := 0
	if token.typ == .number {
		return token.integer(0, false, 0)
	}
	if token.typ == .ident && token.value[0] == `-` {
		if !cmp_char(token.value, 1, `n`) {
			return 0
		}
		if token.value.len == 2 {
			return m.consume_b(1)
		}
		if token.value[2] != `-` {
			return 0
		}
		if token.value.len == 3 {
			return m.signless_after(1)
		}
		return token.integer(3, true, 0)
	}
	if token.typ == .ident || (token.is_delim(`+`) && m.at(1).typ == .ident) {
		if token.typ != .ident {
			offset++
			token = m.at(offset)
		}
		if !cmp_char(token.value, 0, `n`) {
			return 0
		}
		if token.value.len == 1 {
			return m.consume_b(offset + 1)
		}
		if token.value[1] != `-` {
			return 0
		}
		if token.value.len == 2 {
			return m.signless_after(offset + 1)
		}
		return token.integer(2, true, offset)
	}
	if token.typ == .dimension {
		start := if token.value[0] == `+` || token.value[0] == `-` { 1 } else { 0 }
		i := decimal_number_end(token.value, start)
		if i == start || !cmp_char(token.value, i, `n`) {
			return 0
		}
		if i + 1 == token.value.len {
			return m.consume_b(1)
		}
		if token.value[i + 1] != `-` {
			return 0
		}
		if i + 2 == token.value.len {
			return m.signless_after(1)
		}
		return token.integer(i + 2, true, 0)
	}
	return 0
}

fn hex_sequence(value string, offset int, allow_dash bool) int {
	mut length := 0
	for pos in offset .. value.len {
		code := value[pos]
		if code == `-` && allow_dash && length != 0 {
			return 6
		}
		if !is_hex_digit(code) {
			return 0
		}
		length++
		if length > 6 {
			return 0
		}
	}
	return length
}

fn (m &Matcher) question_marks(consumed int, from int) int {
	if consumed == 0 {
		return 0
	}
	mut count := consumed
	mut length := from
	for m.at(length).is_delim(`?`) {
		count++
		if count > 6 {
			return 0
		}
		length++
	}
	return length
}

fn (m &Matcher) urange() int {
	if m.at(0).typ != .ident || !cmp_char(m.at(0).value, 0, `u`) {
		return 0
	}
	token := m.at(1)
	if token.is_delim(`+`) {
		next := m.at(2)
		if next.typ == .ident {
			return m.question_marks(hex_sequence(next.value, 0, true), 3)
		}
		return if next.is_delim(`?`) { m.question_marks(1, 3) } else { 0 }
	}
	if token.typ == .number {
		consumed := hex_sequence(token.value, 1, true)
		if consumed == 0 {
			return 0
		}
		next := m.at(2)
		if next.typ in [.dimension, .number] {
			return if next.value[0] == `-` && hex_sequence(next.value, 1, false) != 0 {
				3
			} else {
				0
			}
		}
		return m.question_marks(consumed, 2)
	}
	if token.typ == .dimension {
		return m.question_marks(hex_sequence(token.value, 1, true), 2)
	}
	return 0
}
