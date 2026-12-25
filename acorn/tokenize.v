module acorn

import estree
import strings

// acorn 8.19.2's tokenize.js and tokencontext.js.

@[inline]
fn (p &Parser) cur_context() Ctx {
	return p.context.last()
}

// byte_at is input.charCodeAt for the characters of ASCII (0 past the end).
@[inline]
fn (p &Parser) byte_at(i int) u8 {
	return if i >= 0 && i < p.input.len { p.input[i] } else { u8(0) }
}

fn (mut p Parser) next(ignore_escape bool) ! {
	if !ignore_escape && p.contains_esc && p.typ.is_keyword() {
		return p.error_at(p.start, 'Escape sequence in keyword ${p.typ.keyword()}')
	}
	p.last_tok_end = p.end
	p.last_tok_start = p.start
	p.next_token()!
}

fn (mut p Parser) next_token() ! {
	in_template := p.cur_context() == .q_tmpl
	if !in_template {
		p.skip_space()!
	}
	p.start = p.pos
	if p.pos >= p.input.len {
		p.finish_token(.eof, Value{ null: true })
		return
	}
	if in_template {
		p.try_read_template_token()!
		return
	}
	code, _ := code_point_at(p.input, p.pos)
	p.read_token(code)!
}

fn (mut p Parser) read_token(code int) ! {
	if is_identifier_start(code) || code == 92 {
		p.read_word()!
		return
	}
	p.get_token_from_code(code)!
}

fn (mut p Parser) skip_block_comment() ! {
	start := p.pos
	end := p.input.index_after('*/', p.pos + 2) or {
		return p.error_at(start, 'Unterminated comment')
	}
	p.pos = end + 2
	if p.is_lookahead {
		return
	}
	p.comments << Comment{
		block: true
		start: start
		end:   p.pos
		value: p.input[start + 2..end]
	}
}

fn (mut p Parser) skip_line_comment(start_skip int) {
	start := p.pos
	p.pos += start_skip
	for p.pos < p.input.len && new_line_len(p.input, p.pos) == 0 {
		p.pos++
	}
	if p.is_lookahead {
		return
	}
	p.comments << Comment{
		start: start
		end:   p.pos
		value: p.input[start + start_skip..p.pos]
	}
}

fn (mut p Parser) skip_space() ! {
	for p.pos < p.input.len {
		c := p.input[p.pos]
		if c == ` ` || (c >= 9 && c <= 13) {
			p.pos++
		} else if c == `/` {
			match p.byte_at(p.pos + 1) {
				`*` { p.skip_block_comment()! }
				`/` { p.skip_line_comment(2) }
				else { return }
			}
		} else if c >= 0x80 {
			code, n := code_point_at(p.input, p.pos)
			if code != 0xa0 && !is_new_line(code) && !is_non_ascii_whitespace(code) {
				return
			}
			p.pos += n
		} else {
			return
		}
	}
}

fn (mut p Parser) finish_token(typ TT, value Value) {
	p.end = p.pos
	prev := p.typ
	p.typ = typ
	p.value = value
	if !p.is_lookahead {
		p.update_context(prev)
	}
}

fn (mut p Parser) finish_word(typ TT, word string) {
	p.finish_token(typ, Value{ s: word })
}

fn (mut p Parser) finish_op(typ TT, size int) {
	word := p.input[p.pos..p.pos + size]
	p.pos += size
	p.finish_word(typ, word)
}

fn (mut p Parser) finish_char(typ TT) {
	p.pos++
	p.finish_token(typ, Value{ null: true })
}

fn (mut p Parser) read_token_dot() ! {
	next := p.byte_at(p.pos + 1)
	if next.is_digit() {
		p.read_number(true)!
		return
	}
	if next == `.` && p.byte_at(p.pos + 2) == `.` {
		p.pos += 3
		p.finish_token(.ellipsis, Value{ null: true })
		return
	}
	p.finish_char(.dot)
}

fn (mut p Parser) read_token_slash() ! {
	if p.expr_allowed {
		p.pos++
		p.read_regexp()!
		return
	}
	if p.byte_at(p.pos + 1) == `=` {
		p.finish_op(.assign, 2)
		return
	}
	p.finish_op(.slash, 1)
}

fn (mut p Parser) read_token_mult_modulo_exp(code int) {
	mut next := p.byte_at(p.pos + 1)
	mut size := 1
	mut typ := if code == int(`*`) { TT.star } else { TT.modulo }
	if code == int(`*`) && next == `*` {
		size++
		typ = .starstar
		next = p.byte_at(p.pos + 2)
	}
	if next == `=` {
		p.finish_op(.assign, size + 1)
		return
	}
	p.finish_op(typ, size)
}

fn (mut p Parser) read_token_pipe_amp(code int) {
	next := p.byte_at(p.pos + 1)
	if int(next) == code {
		if p.byte_at(p.pos + 2) == `=` {
			p.finish_op(.assign, 3)
			return
		}
		p.finish_op(if code == 124 { TT.logical_or } else { TT.logical_and }, 2)
		return
	}
	if next == `=` {
		p.finish_op(.assign, 2)
		return
	}
	p.finish_op(if code == 124 { TT.bitwise_or } else { TT.bitwise_and }, 1)
}

fn (mut p Parser) read_token_plus_min(code int) {
	next := p.byte_at(p.pos + 1)
	if int(next) == code {
		p.finish_op(.inc_dec, 2)
		return
	}
	if next == `=` {
		p.finish_op(.assign, 2)
		return
	}
	p.finish_op(.plus_min, 1)
}

fn (mut p Parser) read_token_lt_gt(code int) {
	next := p.byte_at(p.pos + 1)
	if int(next) == code {
		size := if code == 62 && p.byte_at(p.pos + 2) == `>` { 3 } else { 2 }
		if p.byte_at(p.pos + size) == `=` {
			p.finish_op(.assign, size + 1)
			return
		}
		p.finish_op(.bit_shift, size)
		return
	}
	p.finish_op(.relational, if next == `=` { 2 } else { 1 })
}

fn (mut p Parser) read_token_eq_excl(code int) {
	next := p.byte_at(p.pos + 1)
	if next == `=` {
		p.finish_op(.equality, if p.byte_at(p.pos + 2) == `=` { 3 } else { 2 })
		return
	}
	if code == 61 && next == `>` {
		p.pos += 2
		p.finish_token(.arrow, Value{ null: true })
		return
	}
	p.finish_op(if code == 61 { TT.eq } else { TT.prefix }, 1)
}

fn (mut p Parser) read_token_question() {
	next := p.byte_at(p.pos + 1)
	if next == `.` && !p.byte_at(p.pos + 2).is_digit() {
		p.finish_op(.question_dot, 2)
		return
	}
	if next == `?` {
		if p.byte_at(p.pos + 2) == `=` {
			p.finish_op(.assign, 3)
			return
		}
		p.finish_op(.coalesce, 2)
		return
	}
	p.finish_op(.question, 1)
}

fn unexpected_character(code int) string {
	return "Unexpected character '${rune(code)}'"
}

fn (mut p Parser) read_token_number_sign() ! {
	mut code := 35
	if p.pos < p.input.len - 1 {
		p.pos++
		code, _ = code_point_at(p.input, p.pos)
		if is_identifier_start(code) || code == 92 {
			word := p.read_word1()!
			p.finish_word(.private_id, word)
			return
		}
	}
	return p.error_at(p.pos, unexpected_character(code))
}

fn (mut p Parser) get_token_from_code(code int) ! {
	if p.ts {
		if p.in_type {
			if code == 60 || code == 62 {
				p.finish_op(.relational, 1)
				return
			}
		} else if code == 64 {
			p.finish_char(.at)
			return
		} else if code == 60 && p.expr_allowed && p.byte_at(p.pos + 1) != `!` {
			p.finish_op(.relational, 1)
			return
		}
	}
	match code {
		46 {
			p.read_token_dot()!
		}
		40 {
			p.finish_char(.paren_l)
		}
		41 {
			p.finish_char(.paren_r)
		}
		59 {
			p.finish_char(.semi)
		}
		44 {
			p.finish_char(.comma)
		}
		91 {
			p.finish_char(.bracket_l)
		}
		93 {
			p.finish_char(.bracket_r)
		}
		123 {
			p.finish_char(.brace_l)
		}
		125 {
			p.finish_char(.brace_r)
		}
		58 {
			p.finish_char(.colon)
		}
		96 {
			p.finish_char(.back_quote)
		}
		48...57 {
			next := p.byte_at(p.pos + 1) | 0x20
			if code == 48 && next == `x` {
				p.read_radix_number(16)!
			} else if code == 48 && next == `o` {
				p.read_radix_number(8)!
			} else if code == 48 && next == `b` {
				p.read_radix_number(2)!
			} else {
				p.read_number(false)!
			}
		}
		34, 39 {
			p.read_string(u8(code))!
		}
		47 {
			p.read_token_slash()!
		}
		37, 42 {
			p.read_token_mult_modulo_exp(code)
		}
		124, 38 {
			p.read_token_pipe_amp(code)
		}
		94 {
			if p.byte_at(p.pos + 1) == `=` {
				p.finish_op(.assign, 2)
			} else {
				p.finish_op(.bitwise_xor, 1)
			}
		}
		43, 45 {
			p.read_token_plus_min(code)
		}
		60, 62 {
			p.read_token_lt_gt(code)
		}
		61, 33 {
			p.read_token_eq_excl(code)
		}
		63 {
			p.read_token_question()
		}
		126 {
			p.finish_op(.prefix, 1)
		}
		35 {
			p.read_token_number_sign()!
		}
		else {
			return p.error_at(p.pos, unexpected_character(code))
		}
	}
}

fn (mut p Parser) read_regexp() ! {
	start := p.pos
	mut escaped := false
	mut in_class := false
	for {
		if p.pos >= p.input.len || new_line_len(p.input, p.pos) > 0 {
			return p.error_at(start, 'Unterminated regular expression')
		}
		c := p.input[p.pos]
		if escaped {
			escaped = false
		} else {
			if c == `[` {
				in_class = true
			} else if c == `]` && in_class {
				in_class = false
			} else if c == `/` && !in_class {
				break
			}
			escaped = c == `\\`
		}
		p.pos++
	}
	pattern := p.input[start..p.pos]
	p.pos++
	flags_start := p.pos
	flags := p.read_word1()!
	if p.contains_esc {
		return p.unexpected_at(flags_start)
	}
	validate_regexp(start, pattern, flags)!
	p.finish_token(.regexp, Value{
		s:     pattern
		flags: flags
	})
}

// read_int reads digits of `radix` (`len` of them, -1 for any number of them, with separators): none
// when there are none or not `len` (the second value).
fn (mut p Parser) read_int(radix int, len int, maybe_legacy_octal bool) !(f64, bool) {
	allow_separators := len == -1
	is_legacy_octal := maybe_legacy_octal && p.byte_at(p.pos) == `0`
	start := p.pos
	mut total := f64(0)
	mut last := u8(0)
	for i := 0; len == -1 || i < len; i++ {
		c := p.byte_at(p.pos)
		if allow_separators && c == `_` {
			if is_legacy_octal {
				return p.error_at(p.pos, 'Numeric separator is not allowed in legacy octal numeric literals')
			}
			if last == `_` {
				return p.error_at(p.pos, 'Numeric separator must be exactly one underscore')
			}
			if i == 0 {
				return p.error_at(p.pos, 'Numeric separator is not allowed at the first of digits')
			}
			last = c
			p.pos++
			continue
		}
		value := if c >= `a` {
			int(c - `a`) + 10
		} else if c >= `A` {
			int(c - `A`) + 10
		} else if c.is_digit() {
			int(c - `0`)
		} else {
			1000
		}
		if value >= radix {
			break
		}
		last = c
		total = total * radix + value
		p.pos++
	}
	if allow_separators && last == `_` {
		return p.error_at(p.pos - 1, 'Numeric separator is not allowed at the last of digits')
	}
	return total, p.pos > start && (len == -1 || p.pos - start == len)
}

fn (mut p Parser) finish_number(start int) {
	n, bigint := estree.js_number(p.input[start..p.pos])
	p.finish_token(.num, Value{
		n:      n
		bigint: bigint
	})
}

fn (p &Parser) identifier_start_here() bool {
	code, _ := code_point_at(p.input, p.pos)
	return is_identifier_start(code)
}

fn (mut p Parser) read_radix_number(radix int) ! {
	start := p.pos
	p.pos += 2
	total, found := p.read_int(radix, -1, false)!
	if !found {
		return p.error_at(p.start + 2, 'Expected number in radix ${radix}')
	}
	if p.byte_at(p.pos) == `n` {
		p.pos++
		p.finish_number(start)
		return
	}
	if p.identifier_start_here() {
		return p.error_at(p.pos, 'Identifier directly after number')
	}
	p.finish_number(start)
	// acorn adds digit by digit, which rounds what is past 2 ** 53 in another way.
	p.value = Value{
		n: total
	}
}

fn (mut p Parser) read_number(starts_with_dot bool) ! {
	start := p.pos
	if !starts_with_dot {
		_, found := p.read_int(10, -1, true)!
		if !found {
			return p.error_at(start, 'Invalid number')
		}
	}
	mut octal := p.pos - start >= 2 && p.input[start] == `0`
	if octal && p.strict {
		return p.error_at(start, 'Invalid number')
	}
	mut next := p.byte_at(p.pos)
	if !octal && !starts_with_dot && next == `n` {
		p.pos++
		if p.identifier_start_here() {
			return p.error_at(p.pos, 'Identifier directly after number')
		}
		p.finish_number(start)
		return
	}
	if octal && p.input[start..p.pos].contains_any('89') {
		octal = false
	}
	if next == `.` && !octal {
		p.pos++
		p.read_int(10, -1, false)!
		next = p.byte_at(p.pos)
	}
	if (next == `e` || next == `E`) && !octal {
		p.pos++
		next = p.byte_at(p.pos)
		if next == `+` || next == `-` {
			p.pos++
		}
		_, found := p.read_int(10, -1, false)!
		if !found {
			return p.error_at(start, 'Invalid number')
		}
	}
	if p.identifier_start_here() {
		return p.error_at(p.pos, 'Identifier directly after number')
	}
	p.finish_number(start)
}

// ---------------------------------------------------------------------------------------------
// Strings and templates. Their values are WTF-8: a lone surrogate takes three bytes, and an escaped
// pair of them is the character it makes.

fn add_code_unit(mut out strings.Builder, code int) {
	if code < 0x80 {
		out.write_u8(u8(code))
	} else if code < 0x800 {
		out.write_u8(u8(0xc0 | (code >> 6)))
		out.write_u8(u8(0x80 | (code & 0x3f)))
	} else if code < 0x10000 {
		if code >= 0xdc00 && code <= 0xdfff && out.len >= 3 && out[out.len - 3] == 0xed
			&& out[out.len - 2] >= 0xa0 && out[out.len - 2] < 0xb0 {
			high := 0xd000 | ((int(out[out.len - 2]) & 0x3f) << 6) | (int(out[out.len - 1]) & 0x3f)
			out.go_back(3)
			add_code_unit(mut out, 0x10000 + ((high - 0xd800) << 10) + (code - 0xdc00))
			return
		}
		out.write_u8(u8(0xe0 | (code >> 12)))
		out.write_u8(u8(0x80 | ((code >> 6) & 0x3f)))
		out.write_u8(u8(0x80 | (code & 0x3f)))
	} else {
		out.write_u8(u8(0xf0 | (code >> 18)))
		out.write_u8(u8(0x80 | ((code >> 12) & 0x3f)))
		out.write_u8(u8(0x80 | ((code >> 6) & 0x3f)))
		out.write_u8(u8(0x80 | (code & 0x3f)))
	}
}

// has_lone_surrogate is loneSurrogate.test of a value.
fn has_lone_surrogate(s string) bool {
	for i in 0 .. s.len - 1 {
		if s[i] == 0xed && s[i + 1] >= 0xa0 {
			return true
		}
	}
	return false
}

fn (mut p Parser) read_code_point() !int {
	if p.byte_at(p.pos) != `{` {
		return p.read_hex_char(4)!
	}
	p.pos++
	code_pos := p.pos
	close := p.input.index_after('}', p.pos) or { p.pos }
	code := p.read_hex_char(close - p.pos)!
	p.pos++
	if code > 0x10ffff {
		return p.invalid_string_token(code_pos, 'Code point out of bounds')
	}
	return code
}

fn (mut p Parser) read_string(quote u8) ! {
	p.pos++
	mut chunk := p.pos
	mut out := strings.new_builder(0)
	mut escaped := false
	for {
		if p.pos >= p.input.len {
			return p.error_at(p.start, 'Unterminated string constant')
		}
		c := p.input[p.pos]
		if c == quote {
			break
		}
		if c == `\\` {
			escaped = true
			out.write_string(p.input[chunk..p.pos])
			p.read_escaped_char(false, mut out)!
			chunk = p.pos
		} else if c == `\n` || c == `\r` {
			return p.error_at(p.start, 'Unterminated string constant')
		} else {
			p.pos++
		}
	}
	mut value := p.input[chunk..p.pos]
	if escaped {
		out.write_string(value)
		value = out.str()
	}
	p.pos++
	p.finish_word(.string_, value)
}

fn (mut p Parser) try_read_template_token() ! {
	p.in_template_element = true
	p.read_tmpl_token() or {
		if err is InvalidTemplateEscape {
			p.read_invalid_template_token()!
		} else {
			return err
		}
	}
	p.in_template_element = false
}

fn (p &Parser) invalid_string_token(pos int, message string) IError {
	if p.in_template_element {
		return InvalidTemplateEscape{}
	}
	return p.error_at(pos, message)
}

fn (mut p Parser) read_tmpl_token() ! {
	mut out := strings.new_builder(0)
	mut chunk := p.pos
	for {
		if p.pos >= p.input.len {
			return p.error_at(p.start, 'Unterminated template')
		}
		c := p.input[p.pos]
		if c == `\`` || (c == `$` && p.byte_at(p.pos + 1) == `{`) {
			if p.pos == p.start && (p.typ == .template || p.typ == .invalid_template) {
				if c == `$` {
					p.pos += 2
					p.finish_token(.dollar_brace_l, Value{ null: true })
				} else {
					p.finish_char(.back_quote)
				}
				return
			}
			out.write_string(p.input[chunk..p.pos])
			p.finish_word(.template, out.str())
			return
		}
		if c == `\\` {
			out.write_string(p.input[chunk..p.pos])
			p.read_escaped_char(true, mut out)!
			chunk = p.pos
		} else if c == `\r` {
			out.write_string(p.input[chunk..p.pos])
			p.pos += if p.byte_at(p.pos + 1) == `\n` { 2 } else { 1 }
			out.write_u8(`\n`)
			chunk = p.pos
		} else {
			p.pos++
		}
	}
}

fn (mut p Parser) read_invalid_template_token() ! {
	for ; p.pos < p.input.len; p.pos++ {
		c := p.input[p.pos]
		if c == `\\` {
			p.pos++
		} else if c == `\`` || (c == `$` && p.byte_at(p.pos + 1) == `{`) {
			p.finish_token(.invalid_template, Value{
				s:    p.input[p.start..p.pos]
				null: true
			})
			return
		}
	}
	return p.error_at(p.start, 'Unterminated template')
}

fn (mut p Parser) read_escaped_char(in_template bool, mut out strings.Builder) ! {
	p.pos++
	code, n := code_point_at(p.input, p.pos)
	p.pos += if n == 0 { 1 } else { n }
	match code {
		int(`n`) {
			out.write_u8(`\n`)
		}
		int(`r`) {
			out.write_u8(`\r`)
		}
		int(`x`) {
			add_code_unit(mut out, p.read_hex_char(2)!)
		}
		int(`u`) {
			add_code_unit(mut out, p.read_code_point()!)
		}
		int(`t`) {
			out.write_u8(`\t`)
		}
		int(`b`) {
			out.write_u8(8)
		}
		int(`v`) {
			out.write_u8(11)
		}
		int(`f`) {
			out.write_u8(12)
		}
		13 {
			if p.byte_at(p.pos) == `\n` {
				p.pos++
			}
		}
		10 {}
		else {
			if code == 56 || code == 57 {
				if p.strict {
					return p.invalid_string_token(p.pos - 1, 'Invalid escape sequence')
				}
				if in_template {
					return p.invalid_string_token(p.pos - 1, 'Invalid escape sequence in template string')
				}
			}
			if code >= 48 && code <= 55 {
				mut digits := 1
				mut octal := code - 48
				for digits < 3 && p.byte_at(p.pos - 1 + digits) >= `0` && p.byte_at(p.pos - 1 +
					digits) <= `7` {
					next := octal * 8 + int(p.byte_at(p.pos - 1 + digits) - `0`)
					if next > 255 {
						break
					}
					octal = next
					digits++
				}
				zero := digits == 1 && code == 48
				p.pos += digits - 1
				after := p.byte_at(p.pos)
				if (!zero || after == `8` || after == `9`) && (p.strict || in_template) {
					return p.invalid_string_token(p.pos - 1 - digits, if in_template {
						'Octal literal in template string'
					} else {
						'Octal literal in strict mode'
					})
				}
				add_code_unit(mut out, octal)
				return
			}
			if n > 0 && !is_new_line(code) {
				add_code_unit(mut out, code)
			}
		}
	}
}

fn (mut p Parser) read_hex_char(len int) !int {
	code_pos := p.pos
	n, found := p.read_int(16, if len < 0 { 0 } else { len }, false)!
	if !found {
		return p.invalid_string_token(code_pos, 'Bad character escape sequence')
	}
	return if n > 0x7fffffff { 0x7fffffff } else { int(n) }
}

fn (mut p Parser) read_word1() !string {
	p.contains_esc = false
	mut chunk := p.pos
	mut first := true
	mut out := ''
	for p.pos < p.input.len {
		c := p.input[p.pos]
		if c < 0x80 && is_identifier_char(int(c)) {
			p.pos++
		} else if c == `\\` {
			p.contains_esc = true
			out += p.input[chunk..p.pos]
			esc_start := p.pos
			p.pos++
			if p.byte_at(p.pos) != `u` {
				return p.invalid_string_token(p.pos, 'Expecting Unicode escape sequence \\uXXXX')
			}
			p.pos++
			esc := p.read_code_point()!
			if !(if first { is_identifier_start(esc) } else { is_identifier_char(esc) }) {
				return p.invalid_string_token(esc_start, 'Invalid Unicode escape')
			}
			out += rune(esc).str()
			chunk = p.pos
		} else {
			code, n := code_point_at(p.input, p.pos)
			if c < 0x80 || !is_identifier_char(code) {
				break
			}
			p.pos += n
		}
		first = false
	}
	rest := p.input[chunk..p.pos]
	return if out == '' { rest } else { out + rest }
}

fn (mut p Parser) read_word() ! {
	word := p.read_word1()!
	if typ := keyword_types[word] {
		if p.ts || !p.contains_esc || (typ != .k_in && typ != .k_instanceof) {
			p.finish_word(typ, word)
			return
		}
	} else if p.ts {
		if typ := ts_word_types[word] {
			p.finish_word(typ, word)
			return
		}
	}
	p.finish_word(.name, word)
}

// ---------------------------------------------------------------------------------------------
// Contexts (tokencontext.js).

fn (p &Parser) brace_is_block(prev TT) bool {
	parent := p.cur_context()
	if parent == .f_expr || parent == .f_stat {
		return true
	}
	if prev == .colon && (parent == .b_stat || parent == .b_expr) {
		return !parent.is_expr()
	}
	if prev == .k_return || (prev == .name && p.expr_allowed) {
		return p.line_break_before()
	}
	if prev in [.k_else, .semi, .eof, .paren_r, .arrow] {
		return true
	}
	if prev == .brace_l {
		return parent == .b_stat
	}
	if prev in [.k_var, .k_const, .name] {
		return false
	}
	return !p.expr_allowed
}

fn (p &Parser) in_generator_context() bool {
	for i := p.context.len - 1; i >= 1; i-- {
		if p.context[i].is_function() {
			return p.context[i].is_generator()
		}
	}
	return false
}

fn (mut p Parser) update_context(prev TT) {
	typ := p.typ
	if typ.is_keyword() && (prev == .dot || prev == .question_dot) {
		p.expr_allowed = false
		return
	}
	match typ {
		.paren_r, .brace_r {
			if p.context.len == 1 {
				p.expr_allowed = true
				return
			}
			mut out := p.context.pop()
			if out == .b_stat && p.cur_context().is_function() {
				out = p.context.pop()
			}
			p.expr_allowed = !out.is_expr()
		}
		.brace_l {
			p.context << if p.brace_is_block(prev) { Ctx.b_stat } else { Ctx.b_expr }
			p.expr_allowed = true
		}
		.dollar_brace_l {
			p.context << Ctx.b_tmpl
			p.expr_allowed = true
		}
		.paren_l {
			p.context << if prev in [.k_if, .k_for, .k_with, .k_while] {
				Ctx.p_stat
			} else {
				Ctx.p_expr
			}
			p.expr_allowed = true
		}
		.inc_dec {}
		.k_function, .k_class {
			if prev.info().before_expr && prev != .k_else && !(prev == .semi && p.cur_context() != .p_stat)
				&& !(prev == .k_return && p.line_break_before())
				&& !((prev == .colon || prev == .brace_l) && p.cur_context() == .b_stat) {
				p.context << Ctx.f_expr
			} else {
				p.context << Ctx.f_stat
			}
			p.expr_allowed = false
		}
		.colon {
			if p.cur_context().is_function() {
				p.context.pop()
			}
			p.expr_allowed = true
		}
		.back_quote {
			if p.cur_context() == .q_tmpl {
				p.context.pop()
			} else {
				p.context << Ctx.q_tmpl
			}
			p.expr_allowed = false
		}
		.star {
			if prev == .k_function {
				p.context[p.context.len - 1] = if p.cur_context() == .f_expr {
					Ctx.f_expr_gen
				} else {
					Ctx.f_gen
				}
			}
			p.expr_allowed = true
		}
		.name {
			p.expr_allowed = prev != .dot && prev != .question_dot && ((p.value.s == 'of'
				&& !p.expr_allowed) || (p.value.s == 'yield' && p.in_generator_context()))
		}
		else {
			p.expr_allowed = typ.info().before_expr
		}
	}
}

fn (mut p Parser) override_context(ctx Ctx) {
	p.context[p.context.len - 1] = ctx
}
