module css

// css-tree's tokenizer (@eslint/css-tree 4.1.5, lib/tokenizer) over the bytes of the text: every
// byte of a character that is not ASCII is a name character, as each of its UTF-16 units is there.

pub enum Tok as u8 {
	eof
	ident
	function
	at_keyword
	hash
	string
	bad_string
	url
	bad_url
	delim
	number
	percentage
	dimension
	white_space
	cdo
	cdc
	colon
	semicolon
	comma
	left_square
	right_square
	left_paren
	right_paren
	left_curly
	right_curly
	comment
}

@[inline]
fn is_digit(c u8) bool {
	return c >= `0` && c <= `9`
}

@[inline]
fn is_hex_digit(c u8) bool {
	return is_digit(c) || (c >= `A` && c <= `F`) || (c >= `a` && c <= `f`)
}

@[inline]
fn is_name_start(c u8) bool {
	return (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || c >= 0x80 || c == `_`
}

@[inline]
fn is_name(c u8) bool {
	return is_name_start(c) || is_digit(c) || c == `-`
}

@[inline]
fn is_non_printable(c u8) bool {
	return c <= 0x08 || c == 0x0B || (c >= 0x0E && c <= 0x1F) || c == 0x7F
}

@[inline]
fn is_newline(c u8) bool {
	return c == `\n` || c == `\r` || c == 0x0C
}

@[inline]
fn is_white_space(c u8) bool {
	return is_newline(c) || c == ` ` || c == `\t`
}

@[inline]
fn is_valid_escape(first u8, second u8) bool {
	return first == `\\` && !is_newline(second) && second != 0
}

fn is_identifier_start(first u8, second u8, third u8) bool {
	if first == `-` {
		return is_name_start(second) || second == `-` || is_valid_escape(second, third)
	}
	return is_name_start(first) || is_valid_escape(first, second)
}

fn is_number_start(first u8, second u8, third u8) bool {
	if first == `+` || first == `-` {
		return is_digit(second) || (second == `.` && is_digit(third))
	}
	if first == `.` {
		return is_digit(second)
	}
	return is_digit(first)
}

// bom_length is the length of the byte order mark the text starts with (U+FEFF, or U+FFFE).
fn bom_length(source string) int {
	if source.len >= 3 && source[0] == 0xEF && ((source[1] == 0xBB && source[2] == 0xBF)
		|| (source[1] == 0xBF && source[2] == 0xBE)) {
		return 3
	}
	return 0
}

@[inline]
fn lower(c u8) u8 {
	return if c >= `A` && c <= `Z` { c | 32 } else { c }
}

// char_at is the byte at an offset, 0 outside the text.
@[inline]
fn char_at(source string, offset int) u8 {
	return if offset >= 0 && offset < source.len { source[offset] } else { 0 }
}

// slice is a part of the text, without a copy.
@[inline]
fn slice(source string, start int, end int) string {
	if end <= start {
		return ''
	}
	return unsafe { tos(source.str + start, end - start) }
}

fn newline_length(source string, offset int, code u8) int {
	return if code == `\r` && char_at(source, offset + 1) == `\n` { 2 } else { 1 }
}

@[inline]
fn cmp_char(source string, offset int, code u8) bool {
	return offset < source.len && lower(source[offset]) == code
}

// cmp_str: the text between two offsets is `reference`, which is in lower case.
fn cmp_str(source string, start int, end int, reference string) bool {
	if end - start != reference.len || start < 0 || end > source.len {
		return false
	}
	for i in 0 .. reference.len {
		if lower(source[start + i]) != reference[i] {
			return false
		}
	}
	return true
}

fn white_space_start(source string, from int) int {
	mut offset := from
	for offset >= 0 && is_white_space(source[offset]) {
		offset--
	}
	return offset + 1
}

fn white_space_end(source string, from int) int {
	mut offset := from
	for offset < source.len && is_white_space(source[offset]) {
		offset++
	}
	return offset
}

fn decimal_number_end(source string, from int) int {
	mut offset := from
	for offset < source.len && is_digit(source[offset]) {
		offset++
	}
	return offset
}

// consume_escaped is the end of the escape that starts at `from`.
fn consume_escaped(source string, from int) int {
	mut offset := from + 2
	if is_hex_digit(char_at(source, offset - 1)) {
		max := if source.len < offset + 5 { source.len } else { offset + 5 }
		for offset < max && is_hex_digit(source[offset]) {
			offset++
		}
		code := char_at(source, offset)
		if is_white_space(code) {
			offset += newline_length(source, offset, code)
		}
	}
	return offset
}

fn consume_name(source string, from int) int {
	mut offset := from
	for offset < source.len {
		code := source[offset]
		if is_name(code) {
			offset++
			continue
		}
		if is_valid_escape(code, char_at(source, offset + 1)) {
			offset = consume_escaped(source, offset)
			continue
		}
		break
	}
	return offset
}

fn consume_number(source string, from int) int {
	mut offset := from
	mut code := char_at(source, offset)
	if code == `+` || code == `-` {
		offset++
		code = char_at(source, offset)
	}
	if is_digit(code) {
		offset = decimal_number_end(source, offset + 1)
		code = char_at(source, offset)
	}
	if code == `.` && is_digit(char_at(source, offset + 1)) {
		offset = decimal_number_end(source, offset + 2)
	}
	if cmp_char(source, offset, `e`) {
		mut sign := 0
		code = char_at(source, offset + 1)
		if code == `-` || code == `+` {
			sign = 1
			code = char_at(source, offset + 2)
		}
		if is_digit(code) {
			offset = decimal_number_end(source, offset + 1 + sign + 1)
		}
	}
	return offset
}

fn consume_bad_url_remnants(source string, from int) int {
	mut offset := from
	for offset < source.len {
		code := source[offset]
		if code == `)` {
			return offset + 1
		}
		if is_valid_escape(code, char_at(source, offset + 1)) {
			offset = consume_escaped(source, offset)
			continue
		}
		offset++
	}
	return offset
}

// decode_escaped is the character of an escape, without its backslash.
fn decode_escaped(escaped string) string {
	if escaped.len == 1 && !is_hex_digit(escaped[0]) {
		return escaped
	}
	mut code := u32(0)
	for c in escaped {
		if !is_hex_digit(c) {
			break
		}
		digit := if is_digit(c) { c - `0` } else { lower(c) - `a` + 10 }
		code = code * 16 + digit
	}
	if code == 0 || (code >= 0xD800 && code <= 0xDFFF) || code > 0x10FFFF {
		code = 0xFFFD
	}
	return rune(code).str()
}

struct Tokenizer {
	source string
mut:
	offset int
	typ    Tok
}

@[inline]
fn (t &Tokenizer) at(offset int) u8 {
	return if offset < t.source.len { t.source[offset] } else { 0 }
}

fn (mut t Tokenizer) numeric_token() {
	t.offset = consume_number(t.source, t.offset)
	if is_identifier_start(t.at(t.offset), t.at(t.offset + 1), t.at(t.offset + 2)) {
		t.typ = .dimension
		t.offset = consume_name(t.source, t.offset)
	} else if t.at(t.offset) == `%` {
		t.typ = .percentage
		t.offset++
	} else {
		t.typ = .number
	}
}

fn (mut t Tokenizer) ident_like_token() {
	start := t.offset
	t.offset = consume_name(t.source, t.offset)
	if t.at(t.offset) != `(` {
		t.typ = .ident
		return
	}
	if cmp_str(t.source, start, t.offset, 'url') {
		t.offset = white_space_end(t.source, t.offset + 1)
		if t.at(t.offset) in [`"`, `'`] {
			t.typ = .function
			t.offset = start + 4
			return
		}
		t.url_token()
		return
	}
	t.typ = .function
	t.offset++
}

fn (mut t Tokenizer) string_token() {
	ending := t.at(t.offset)
	t.offset++
	t.typ = .string
	for t.offset < t.source.len {
		code := t.source[t.offset]
		if code == ending {
			t.offset++
			return
		}
		if is_newline(code) {
			t.offset += newline_length(t.source, t.offset, code)
			t.typ = .bad_string
			return
		}
		if code == `\\` && t.offset != t.source.len - 1 {
			next := t.at(t.offset + 1)
			if is_newline(next) {
				t.offset += newline_length(t.source, t.offset + 1, next)
			} else if is_valid_escape(code, next) {
				t.offset = consume_escaped(t.source, t.offset) - 1
			}
		}
		t.offset++
	}
}

fn (mut t Tokenizer) url_token() {
	t.typ = .url
	t.offset = white_space_end(t.source, t.offset)
	for t.offset < t.source.len {
		code := t.source[t.offset]
		if code == `)` {
			t.offset++
			return
		}
		if is_white_space(code) {
			t.offset = white_space_end(t.source, t.offset)
			if t.offset >= t.source.len {
				return
			}
			if t.source[t.offset] == `)` {
				t.offset++
				return
			}
			t.offset = consume_bad_url_remnants(t.source, t.offset)
			t.typ = .bad_url
			return
		}
		if code == `\\` && is_valid_escape(code, t.at(t.offset + 1)) {
			t.offset = consume_escaped(t.source, t.offset)
			continue
		}
		if code in [`"`, `'`, `(`, `\\`] || is_non_printable(code) {
			t.offset = consume_bad_url_remnants(t.source, t.offset)
			t.typ = .bad_url
			return
		}
		t.offset++
	}
}

fn (mut t Tokenizer) single(typ Tok) {
	t.typ = typ
	t.offset++
}

// next reads the token at the offset.
fn (mut t Tokenizer) next() {
	code := t.source[t.offset]
	if is_white_space(code) {
		t.typ = .white_space
		t.offset = white_space_end(t.source, t.offset + 1)
		return
	}
	if is_digit(code) {
		t.numeric_token()
		return
	}
	if is_name_start(code) {
		t.ident_like_token()
		return
	}
	match code {
		`"`, `'` {
			t.string_token()
		}
		`#` {
			if is_name(t.at(t.offset + 1))
				|| is_valid_escape(t.at(t.offset + 1), t.at(t.offset + 2)) {
				t.typ = .hash
				t.offset = consume_name(t.source, t.offset + 1)
			} else {
				t.single(.delim)
			}
		}
		`(` {
			t.single(.left_paren)
		}
		`)` {
			t.single(.right_paren)
		}
		`+`, `.` {
			if is_number_start(code, t.at(t.offset + 1), t.at(t.offset + 2)) {
				t.numeric_token()
			} else {
				t.single(.delim)
			}
		}
		`,` {
			t.single(.comma)
		}
		`-` {
			second := t.at(t.offset + 1)
			third := t.at(t.offset + 2)
			if is_number_start(code, second, third) {
				t.numeric_token()
			} else if second == `-` && third == `>` {
				t.typ = .cdc
				t.offset += 3
			} else if is_identifier_start(code, second, third) {
				t.ident_like_token()
			} else {
				t.single(.delim)
			}
		}
		`/` {
			if t.at(t.offset + 1) == `*` {
				t.typ = .comment
				end := t.source.index_after_('*/', t.offset + 2)
				t.offset = if end == -1 { t.source.len } else { end + 2 }
			} else {
				t.single(.delim)
			}
		}
		`:` {
			t.single(.colon)
		}
		`;` {
			t.single(.semicolon)
		}
		`<` {
			if t.at(t.offset + 1) == `!` && t.at(t.offset + 2) == `-` && t.at(t.offset + 3) == `-` {
				t.typ = .cdo
				t.offset += 4
			} else {
				t.single(.delim)
			}
		}
		`@` {
			if is_identifier_start(t.at(t.offset + 1), t.at(t.offset + 2), t.at(t.offset + 3)) {
				t.typ = .at_keyword
				t.offset = consume_name(t.source, t.offset + 1)
			} else {
				t.single(.delim)
			}
		}
		`[` {
			t.single(.left_square)
		}
		`]` {
			t.single(.right_square)
		}
		`{` {
			t.single(.left_curly)
		}
		`}` {
			t.single(.right_curly)
		}
		`\\` {
			if is_valid_escape(code, t.at(t.offset + 1)) {
				t.ident_like_token()
			} else {
				t.single(.delim)
			}
		}
		else {
			t.single(.delim)
		}
	}
}

// balance_pair is the token that closes a block one opens, or .eof.
@[inline]
fn balance_pair(typ Tok) Tok {
	return match typ {
		.function, .left_paren { Tok.right_paren }
		.left_square { Tok.right_square }
		.left_curly { Tok.right_curly }
		else { Tok.eof }
	}
}

@[inline]
fn is_block_opener(typ Tok) bool {
	return typ in [.function, .left_paren, .left_square, .left_curly]
}

@[inline]
fn is_block_closer(typ Tok) bool {
	return typ in [.right_paren, .right_square, .right_curly]
}

// TokenStream is css-tree's: the tokens of a text, the pairs of its blocks, and the current token.
// `eof` stays set after a step back, as there.
pub struct TokenStream {
pub mut:
	source  string
	types   []Tok
	ends    []int
	balance []int
	first   int // the offset of the first token
	count   int
	eof     bool
	index   int
	typ     Tok
	start   int
	end     int
}

pub fn new_token_stream(source string) TokenStream {
	mut s := TokenStream{
		source: source
	}
	s.set_source(source)
	return s
}

// set_source tokenizes another text with the same buffers.
pub fn (mut s TokenStream) set_source(source string) {
	s.source = source
	s.types.clear()
	s.ends.clear()
	s.balance.clear()
	estimate := source.len / 4 + 2
	if s.types.cap < estimate {
		s.types = []Tok{cap: estimate}
		s.ends = []int{cap: estimate}
		s.balance = []int{cap: estimate}
	}
	s.first = bom_length(source)
	mut t := Tokenizer{
		source: source
		offset: s.first
	}
	mut close_type := Tok.eof
	mut start := source.len + 1
	for t.offset < source.len {
		t.next()
		index := s.types.len
		s.types << t.typ
		s.ends << t.offset
		s.balance << start
		if close_type != .eof && t.typ == close_type {
			previous := s.balance[start]
			s.balance[start] = index
			start = previous
			close_type = if previous > source.len {
				Tok.eof
			} else {
				balance_pair(s.types[previous])
			}
		} else if is_block_opener(t.typ) {
			start = index
			close_type = balance_pair(t.typ)
		}
	}
	s.count = s.types.len
	s.types << .eof
	s.ends << source.len
	s.balance << s.count
	for i in 0 .. s.count {
		opener := s.balance[i]
		if opener <= i {
			closer := s.balance[opener]
			if closer != i {
				s.balance[i] = closer
			}
		} else if opener > s.count {
			s.balance[i] = s.count
		}
	}
	if s.count == 0 {
		s.first = 0
	}
	s.eof = false
	s.index = -1
	s.typ = .eof
	s.start = s.first
	s.end = s.first
	s.next()
}

@[inline]
fn (s &TokenStream) lookup_type(offset int) Tok {
	i := s.index + offset
	return if i < s.count { s.types[i] } else { Tok.eof }
}

// lookup_type_non_sc is the type of the idx-th token that is no space or comment.
fn (s &TokenStream) lookup_type_non_sc(idx int) Tok {
	mut left := idx
	for i := s.index; i < s.count; i++ {
		typ := s.types[i]
		if typ != .white_space && typ != .comment {
			if left == 0 {
				return typ
			}
			left--
		}
	}
	return .eof
}

fn (s &TokenStream) lookup_offset_non_sc(idx int) int {
	mut left := idx
	for i := s.index; i < s.count; i++ {
		typ := s.types[i]
		if typ != .white_space && typ != .comment {
			if left == 0 {
				return i - s.index
			}
			left--
		}
	}
	return 0
}

// lookup_non_ws_type is the type of the first token from `offset` that is no space or comment.
fn (s &TokenStream) lookup_non_ws_type(offset int) Tok {
	mut at := offset
	for {
		typ := s.lookup_type(at)
		if typ != .white_space && typ != .comment {
			return typ
		}
		at++
	}
	return .eof
}

@[inline]
fn (s &TokenStream) end_before(index int) int {
	return if index > 0 { s.ends[index - 1] } else { 0 }
}

fn (s &TokenStream) lookup_offset(offset int) int {
	i := s.index + offset
	return if i < s.count { s.end_before(i) } else { s.source.len }
}

// lookup_value: the token is `reference` (in lower case), in any case.
fn (s &TokenStream) lookup_value(offset int, reference string) bool {
	i := s.index + offset
	return i < s.count && cmp_str(s.source, s.end_before(i), s.ends[i], reference)
}

pub fn (s &TokenStream) token_start(index int) int {
	if index == s.index {
		return s.start
	}
	if index > 0 {
		return if index < s.count { s.ends[index - 1] } else { s.ends[s.count] }
	}
	return s.first
}

fn (s &TokenStream) token_type(index int) Tok {
	if index == s.index {
		return s.typ
	}
	bound := if index < 0 {
		0
	} else if index > s.count {
		s.count
	} else {
		index
	}
	return s.types[bound]
}

// block_pair is the index of the token that closes, or opens, the block of a token, or -1.
fn (s &TokenStream) block_pair(index int) int {
	typ := s.token_type(index)
	if is_block_opener(typ) {
		pair := s.balance[index]
		return if s.token_type(pair) == balance_pair(typ) { pair } else { -1 }
	}
	if is_block_closer(typ) {
		pair := s.balance[index]
		return if balance_pair(s.token_type(pair)) == typ { pair } else { -1 }
	}
	return -1
}

@[inline]
fn (s &TokenStream) is_balance_edge(index int) bool {
	return s.balance[s.index] < index
}

@[inline]
fn (s &TokenStream) is_delim(code u8) bool {
	return s.typ == .delim && char_at(s.source, s.start) == code
}

fn (s &TokenStream) is_delim_at(code u8, offset int) bool {
	if offset == 0 {
		return s.is_delim(code)
	}
	return s.lookup_type(offset) == .delim && char_at(s.source, s.lookup_offset(offset)) == code
}

fn (mut s TokenStream) skip(count int) {
	next := s.index + count
	if next < s.count {
		s.index = next
		s.start = s.end_before(next)
		s.typ = s.types[next]
		s.end = s.ends[next]
	} else {
		s.index = s.count
		s.next()
	}
}

fn (mut s TokenStream) next() {
	next := s.index + 1
	if next < s.count {
		s.index = next
		s.start = s.end
		s.typ = s.types[next]
		s.end = s.ends[next]
	} else {
		s.eof = true
		s.index = s.count
		s.typ = .eof
		s.start = s.source.len
		s.end = s.source.len
	}
}

fn (mut s TokenStream) skip_sc() {
	for s.typ == .white_space || s.typ == .comment {
		s.next()
	}
}

// Until is where a raw text ends, besides the end of the block it is in.
enum Until {
	balance_end
	left_curly
	left_curly_or_semicolon
	exclamation_or_semicolon
	semicolon_included
}

// skip_until_balanced goes to the first token that ends a raw text that starts at `from`.
fn (mut s TokenStream) skip_until_balanced(from int, until Until) {
	mut cursor := from
	for cursor < s.count {
		balance_end := s.balance[cursor]
		if balance_end < from {
			break
		}
		offset := if cursor > 0 { s.ends[cursor - 1] } else { s.first }
		code := char_at(s.source, offset)
		stop := match until {
			.balance_end { false }
			.left_curly { code == `{` }
			.left_curly_or_semicolon { code == `{` || code == `;` }
			.exclamation_or_semicolon { code == `!` || code == `;` }
			.semicolon_included { false }
		}
		if stop {
			break
		}
		if until == .semicolon_included && code == `;` {
			cursor++
			break
		}
		if is_block_opener(s.types[cursor]) {
			cursor = balance_end
		}
		cursor++
	}
	s.skip(cursor - s.index)
}
