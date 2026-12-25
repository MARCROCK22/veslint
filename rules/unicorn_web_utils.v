module rules

import estree
import jsregexp
import treesitter
import tsgo { TypeResponse }

// What the rules of eslint-plugin-unicorn 81.0.2 about the web platform share: JSX attributes, URL
// objects, CSS values and the shorthand properties of CSS.

// unweb_js_lower ports `string.toLowerCase()`.
fn unweb_js_lower(s string) string {
	return stv_units_string(jsregexp.js_to_lower(utf16_units(s)))
}

// ---- JSX attributes

// unweb_jsx_name is the name of a JSXIdentifier, empty for a member or namespaced name.
fn unweb_jsx_name(t &estree.EsTree, node int) string {
	return if un_is_type(t, node, .jsx_identifier) {
		t.string_of(node, .name) or { '' }
	} else {
		''
	}
}

// unweb_jsx_attribute_name is the plain name of a JSXAttribute; empty for a namespaced one and for a
// spread.
fn unweb_jsx_attribute_name(t &estree.EsTree, attribute int) string {
	return if t.typ(attribute) == .jsx_attribute {
		unweb_jsx_name(t, t.node(attribute, .name) or { -1 })
	} else {
		''
	}
}

// unweb_static_string is the value of a found string.
fn unweb_static_string(result ?StaticValue) ?string {
	found := result?
	return if found.value.kind == .string_ { stv_units_string(found.value.units) } else { none }
}

// unweb_jsx_string_value is the string of a JSX attribute: a string literal, or an expression
// container whose value in the control flow is a string.
fn (mut c Checker) unweb_jsx_string_value(mut ctx UnCtx, attribute int) ?string {
	t := ctx.t
	value := t.node(attribute, .value)?
	if un_is_string_literal(t, value) {
		return un_static_string_value(t, value)
	}
	if t.typ(value) != .jsx_expression_container {
		return none
	}
	return unweb_static_string(c.un_static_value_for_control_flow(mut ctx, t.node(value,
		.expression)?))
}

// ---- text

// unweb_spaces_start_before is where the spaces before a place start, on its line: the characters of
// `[^\S\n\r]`.
fn unweb_spaces_start_before(src string, from int) int {
	mut index := from
	for index > 0 {
		mut start := index - 1
		for start > 0 && src[start] & 0xc0 == 0x80 {
			start--
		}
		if src[start] in [`\n`, `\r`] || !is_js_space(src[start..index].runes()[0]) {
			break
		}
		index = start
	}
	return index
}

// ---- CSS values: the tokenizer of css-tree (@eslint/css-tree 4.1.5), and whether its parser takes a
// text as a value. They read the bytes of the text: every byte of a character that is not ASCII is a
// name character, as each of its UTF-16 units is there.

enum UnwebCssTok as u8 {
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

struct UnwebCssToken {
	typ   UnwebCssTok
	start int
	end   int
}

fn unweb_css_is_name_start(b u8) bool {
	return b.is_letter() || b >= 0x80 || b == `_`
}

fn unweb_css_is_name(b u8) bool {
	return unweb_css_is_name_start(b) || b.is_digit() || b == `-`
}

fn unweb_css_is_newline(b u8) bool {
	return b in [`\n`, `\r`, 0x0c]
}

fn unweb_css_is_space(b u8) bool {
	return unweb_css_is_newline(b) || b in [` `, `\t`]
}

fn unweb_css_is_non_printable(b u8) bool {
	return b <= 0x08 || b == 0x0b || (b >= 0x0e && b <= 0x1f) || b == 0x7f
}

// unweb_css_at is the byte at an offset, 0 after the end.
fn unweb_css_at(s string, offset int) u8 {
	return if offset < s.len { s[offset] } else { 0 }
}

fn unweb_css_is_escape(s string, offset int) bool {
	next := unweb_css_at(s, offset + 1)
	return unweb_css_at(s, offset) == `\\` && !unweb_css_is_newline(next) && next != 0
}

fn unweb_css_is_identifier_start(s string, offset int) bool {
	first := unweb_css_at(s, offset)
	if first == `-` {
		second := unweb_css_at(s, offset + 1)
		return unweb_css_is_name_start(second) || second == `-` || unweb_css_is_escape(s, offset + 1)
	}
	return unweb_css_is_name_start(first) || unweb_css_is_escape(s, offset)
}

fn unweb_css_is_number_start(s string, offset int) bool {
	mut at := offset
	if unweb_css_at(s, at) in [`+`, `-`] {
		at++
	}
	if unweb_css_at(s, at) == `.` {
		at++
	}
	return unweb_css_at(s, at).is_digit()
}

fn unweb_css_newline_length(s string, offset int) int {
	return if unweb_css_at(s, offset) == `\r` && unweb_css_at(s, offset + 1) == `\n` {
		2
	} else {
		1
	}
}

fn unweb_css_spaces_end(s string, from int) int {
	mut offset := from
	for offset < s.len && unweb_css_is_space(s[offset]) {
		offset++
	}
	return offset
}

fn unweb_css_digits_end(s string, from int) int {
	mut offset := from
	for offset < s.len && s[offset].is_digit() {
		offset++
	}
	return offset
}

// unweb_css_escape_end is the end of the escape that starts at `from`.
fn unweb_css_escape_end(s string, from int) int {
	mut offset := from + 2
	if !unweb_css_at(s, offset - 1).is_hex_digit() {
		return offset
	}
	for offset < s.len && offset < from + 7 && s[offset].is_hex_digit() {
		offset++
	}
	if unweb_css_is_space(unweb_css_at(s, offset)) {
		offset += unweb_css_newline_length(s, offset)
	}
	return offset
}

fn unweb_css_name_end(s string, from int) int {
	mut offset := from
	for offset < s.len {
		if unweb_css_is_name(s[offset]) {
			offset++
		} else if unweb_css_is_escape(s, offset) {
			offset = unweb_css_escape_end(s, offset)
		} else {
			break
		}
	}
	return offset
}

fn unweb_css_number_end(s string, from int) int {
	mut offset := from
	if s[offset] in [`+`, `-`] {
		offset++
	}
	offset = unweb_css_digits_end(s, offset)
	if unweb_css_at(s, offset) == `.` && unweb_css_at(s, offset + 1).is_digit() {
		offset = unweb_css_digits_end(s, offset + 1)
	}
	if unweb_css_at(s, offset) in [`e`, `E`] {
		exponent := if unweb_css_at(s, offset + 1) in [`+`, `-`] { offset + 2 } else { offset + 1 }
		if unweb_css_at(s, exponent).is_digit() {
			offset = unweb_css_digits_end(s, exponent)
		}
	}
	return offset
}

fn unweb_css_bad_url_end(s string, from int) int {
	mut offset := from
	for offset < s.len {
		if s[offset] == `)` {
			return offset + 1
		}
		offset = if unweb_css_is_escape(s, offset) {
			unweb_css_escape_end(s, offset)
		} else {
			offset + 1
		}
	}
	return offset
}

fn unweb_css_numeric_token(s string, start int) (UnwebCssTok, int) {
	end := unweb_css_number_end(s, start)
	if unweb_css_is_identifier_start(s, end) {
		return UnwebCssTok.dimension, unweb_css_name_end(s, end)
	}
	if unweb_css_at(s, end) == `%` {
		return UnwebCssTok.percentage, end + 1
	}
	return UnwebCssTok.number, end
}

fn unweb_css_ident_token(s string, start int) (UnwebCssTok, int) {
	end := unweb_css_name_end(s, start)
	if unweb_css_at(s, end) != `(` {
		return UnwebCssTok.ident, end
	}
	if s[start..end].to_lower_ascii() != 'url' {
		return UnwebCssTok.function, end + 1
	}
	content := unweb_css_spaces_end(s, end + 1)
	if unweb_css_at(s, content) in [`"`, `'`] {
		return UnwebCssTok.function, end + 1
	}
	return unweb_css_url_token(s, content)
}

fn unweb_css_url_token(s string, from int) (UnwebCssTok, int) {
	mut offset := from
	for offset < s.len {
		b := s[offset]
		if b == `)` {
			return UnwebCssTok.url, offset + 1
		}
		if unweb_css_is_space(b) {
			offset = unweb_css_spaces_end(s, offset)
			if offset >= s.len {
				return UnwebCssTok.url, offset
			}
			if s[offset] == `)` {
				return UnwebCssTok.url, offset + 1
			}
			return UnwebCssTok.bad_url, unweb_css_bad_url_end(s, offset)
		}
		if unweb_css_is_escape(s, offset) {
			offset = unweb_css_escape_end(s, offset)
			continue
		}
		if b in [`"`, `'`, `(`, `\\`] || unweb_css_is_non_printable(b) {
			return UnwebCssTok.bad_url, unweb_css_bad_url_end(s, offset)
		}
		offset++
	}
	return UnwebCssTok.url, offset
}

fn unweb_css_string_token(s string, start int) (UnwebCssTok, int) {
	mut offset := start + 1
	for offset < s.len {
		if s[offset] == s[start] {
			return UnwebCssTok.string, offset + 1
		}
		if unweb_css_is_newline(s[offset]) {
			return UnwebCssTok.bad_string, offset + unweb_css_newline_length(s, offset)
		}
		if s[offset] == `\\` && offset != s.len - 1 {
			if unweb_css_is_newline(s[offset + 1]) {
				offset += unweb_css_newline_length(s, offset + 1)
			} else if unweb_css_is_escape(s, offset) {
				offset = unweb_css_escape_end(s, offset) - 1
			}
		}
		offset++
	}
	return UnwebCssTok.string, offset
}

// unweb_css_token is the type and the end of the token at an offset.
fn unweb_css_token(s string, start int) (UnwebCssTok, int) {
	b := s[start]
	if unweb_css_is_space(b) {
		return UnwebCssTok.white_space, unweb_css_spaces_end(s, start)
	}
	if b.is_digit() || (b in [`+`, `-`, `.`] && unweb_css_is_number_start(s, start)) {
		return unweb_css_numeric_token(s, start)
	}
	if b == `-` && s[start..].starts_with('-->') {
		return UnwebCssTok.cdc, start + 3
	}
	if b != 0 && unweb_css_is_identifier_start(s, start) {
		return unweb_css_ident_token(s, start)
	}
	match b {
		`"`, `'` {
			return unweb_css_string_token(s, start)
		}
		`#` {
			if unweb_css_is_name(unweb_css_at(s, start + 1)) || unweb_css_is_escape(s, start + 1) {
				return UnwebCssTok.hash, unweb_css_name_end(s, start + 1)
			}
		}
		`/` {
			if unweb_css_at(s, start + 1) == `*` {
				end := s.index_after_('*/', start + 2)
				return UnwebCssTok.comment, if end < 0 { s.len } else { end + 2 }
			}
		}
		`<` {
			if s[start..].starts_with('<!--') {
				return UnwebCssTok.cdo, start + 4
			}
		}
		`@` {
			if unweb_css_is_identifier_start(s, start + 1) {
				return UnwebCssTok.at_keyword, unweb_css_name_end(s, start + 1)
			}
		}
		else {}
	}

	typ := match b {
		`(` { UnwebCssTok.left_paren }
		`)` { UnwebCssTok.right_paren }
		`[` { UnwebCssTok.left_square }
		`]` { UnwebCssTok.right_square }
		`{` { UnwebCssTok.left_curly }
		`}` { UnwebCssTok.right_curly }
		`,` { UnwebCssTok.comma }
		`:` { UnwebCssTok.colon }
		`;` { UnwebCssTok.semicolon }
		else { UnwebCssTok.delim }
	}
	return typ, start + 1
}

// unweb_css_tokens ports `tokenize`; the first token starts after a byte order mark (U+FEFF or U+FFFE).
fn unweb_css_tokens(s string) []UnwebCssToken {
	mut out := []UnwebCssToken{}
	mut offset := if s.starts_with('\ufeff') || s.starts_with('\ufffe') { 3 } else { 0 }
	for offset < s.len {
		typ, end := unweb_css_token(s, offset)
		out << UnwebCssToken{typ, offset, end}
		offset = end
	}
	return out
}

// unweb_css_decode_identifier ports `ident.decode`: the name an identifier stands for.
fn unweb_css_decode_identifier(s string) string {
	mut out := []u8{cap: s.len}
	mut i := 0
	for i < s.len {
		if s[i] != `\\` {
			out << s[i]
			i++
			continue
		}
		if i == s.len - 1 {
			break
		}
		if !unweb_css_is_escape(s, i) {
			// `\` and a line break, or a null character: they go.
			i += 1 + unweb_css_newline_length(s, i + 1)
			continue
		}
		end := unweb_css_escape_end(s, i)
		escaped := s[i + 1..if end < s.len { end } else { s.len }]
		if !escaped[0].is_hex_digit() {
			// One character: the other bytes of one that is not ASCII are read as they are.
			out << escaped[0]
			i += 2
			continue
		}
		mut code := u32(0)
		for b in escaped {
			if !b.is_hex_digit() {
				break
			}
			digit := if b.is_digit() { b - `0` } else { (b | 32) - `a` + 10 }
			code = code * 16 + digit
		}
		if code == 0 || (code >= 0xd800 && code <= 0xdfff) || code > 0x10ffff {
			code = 0xfffd
		}
		out << rune(code).str().bytes()
		i = end
	}
	return out.bytestr()
}

// UnwebCssParser reads the tokens of a value as the parser of css-tree does with the context `value`:
// its functions fail where that one throws.
struct UnwebCssParser {
	source string
	tokens []UnwebCssToken
mut:
	index int
}

// unweb_css_value_identifiers are the identifiers (not those inside functions and blocks) of a value,
// decoded; none if css-tree does not parse it.
fn unweb_css_value_identifiers(value string) ?[]string {
	mut p := UnwebCssParser{
		source: value
		tokens: unweb_css_tokens(value)
	}
	identifiers := p.sequence() or { return none }
	return if p.index < p.tokens.len { none } else { identifiers }
}

// typ is the type of the token at the cursor, `.eof` at the end.
fn (p &UnwebCssParser) typ() UnwebCssTok {
	return if p.index < p.tokens.len { p.tokens[p.index].typ } else { UnwebCssTok.eof }
}

// text is the text of the token at the cursor.
fn (p &UnwebCssParser) text() string {
	return if p.index < p.tokens.len {
		p.source[p.tokens[p.index].start..p.tokens[p.index].end]
	} else {
		''
	}
}

fn (p &UnwebCssParser) is_delim(text string) bool {
	return p.typ() == .delim && p.text() == text
}

fn (mut p UnwebCssParser) skip_spaces() {
	for p.typ() in [.white_space, .comment] {
		p.index++
	}
}

fn (mut p UnwebCssParser) eat(typ UnwebCssTok) ! {
	if p.typ() != typ {
		return error('unexpected input')
	}
	p.index++
}

// close reads the end of a block, which may be the one of the text.
fn (mut p UnwebCssParser) close(typ UnwebCssTok) ! {
	if p.index < p.tokens.len {
		p.eat(typ)!
	}
}

// sequence ports readSequence with the recognizer of values. It ends at the first token that is no
// part of a value.
fn (mut p UnwebCssParser) sequence() ![]string {
	mut identifiers := []string{}
	for {
		match p.typ() {
			.white_space, .comment, .hash, .comma, .string, .dimension, .percentage, .number, .url {
				p.index++
			}
			.left_paren {
				p.index++
				p.sequence()!
				p.close(.right_paren)!
			}
			.left_square {
				p.index++
				p.sequence()!
				p.close(.right_square)!
			}
			.function {
				p.function()!
			}
			.ident {
				next := unweb_css_at(p.source, p.tokens[p.index].end)
				if p.text() in ['u', 'U'] && next == `+` {
					p.index++
					p.unicode_range()!
				} else {
					identifiers << unweb_css_decode_identifier(p.text())
					p.index++
				}
			}
			.delim {
				if p.text() == '#' {
					return error('hex or identifier is expected')
				}
				if p.text() !in ['/', '*', '+', '-'] {
					break
				}
				p.index++
			}
			else {
				break
			}
		}
	}
	return identifiers
}

fn (mut p UnwebCssParser) function() ! {
	name := p.text().to_lower_ascii()
	p.index++
	match name {
		'url(' {
			p.skip_spaces()
			p.eat(.string)!
			p.skip_spaces()
		}
		'var(' {
			p.skip_spaces()
			p.eat(.ident)!
			p.skip_spaces()
			if p.typ() == .comma {
				p.index++
				p.raw(true)
			}
		}
		'expression(' {
			p.raw(false)
		}
		else {
			p.sequence()!
		}
	}

	p.close(.right_paren)!
}

// raw goes to the token that closes the block it is in, or, with `is_fallback`, to a `!` or a `;`.
fn (mut p UnwebCssParser) raw(is_fallback bool) {
	mut closers := []UnwebCssTok{}
	for p.index < p.tokens.len {
		typ := p.typ()
		if closers.len == 0 {
			if typ == .right_paren || (is_fallback && (typ == .semicolon || p.is_delim('!'))) {
				return
			}
		} else if typ == closers.last() {
			closers.pop()
			p.index++
			continue
		}
		match typ {
			.function, .left_paren { closers << .right_paren }
			.left_square { closers << .right_square }
			.left_curly { closers << .right_curly }
			else {}
		}
		p.index++
	}
}

// unicode_range ports scanUnicodeRange, after the `u`.
fn (mut p UnwebCssParser) unicode_range() ! {
	typ := p.typ()
	if typ in [.number, .dimension] {
		length := p.hex_sequence(1, true)!
		if typ == .number && !p.is_delim('?') {
			if p.typ() in [.number, .dimension] {
				if !p.text().starts_with('-') {
					return error('hyphen minus is expected')
				}
				p.hex_sequence(1, false)!
			}
			return
		}
		if typ == .number || length > 0 {
			p.question_marks(6 - length)!
		}
		return
	}
	if !p.is_delim('+') {
		return error('plus sign is expected')
	}
	p.index++
	if p.typ() == .ident {
		length := p.hex_sequence(0, true)!
		if length > 0 {
			p.question_marks(6 - length)!
		}
		return
	}
	if !p.is_delim('?') {
		return error('hex digit or question mark is expected')
	}
	p.index++
	p.question_marks(5)!
}

// hex_sequence ports eatHexSequence: how many hexadecimal digits the token has from `from`, -1 if it is
// two groups of them with a hyphen.
fn (mut p UnwebCssParser) hex_sequence(from int, allow_dash bool) !int {
	text := p.text()
	mut length := 0
	for i in from .. text.len {
		if text[i] == `-` && allow_dash && length != 0 {
			p.hex_sequence(from + length + 1, false)!
			return -1
		}
		if !text[i].is_hex_digit() {
			return error('hex digit is expected')
		}
		length++
		if length > 6 {
			return error('too many hex digits')
		}
	}
	p.index++
	return length
}

fn (mut p UnwebCssParser) question_marks(max int) ! {
	mut count := 0
	for p.is_delim('?') {
		count++
		if count > max {
			return error('too many question marks')
		}
		p.index++
	}
}

// ---- the shorthand properties of CSS

// unweb_shorthand_properties ports shorthandProperties (shared/css-shorthand-properties.js): the
// longhands of each shorthand, and then the properties it only resets.
const unweb_shorthand_properties = {
	'animation':             'animation-duration animation-timing-function animation-delay animation-iteration-count animation-direction animation-fill-mode animation-play-state animation-name animation-timeline animation-range'
	'animation-range':       'animation-range-start animation-range-end'
	'background':            'background-image background-position background-size background-repeat background-attachment background-origin background-clip background-color'
	'border':                'border-width border-style border-color border-image'
	'border-block':          'border-block-width border-block-style border-block-color'
	'border-block-color':    'border-block-start-color border-block-end-color'
	'border-block-end':      'border-block-end-width border-block-end-style border-block-end-color'
	'border-block-start':    'border-block-start-width border-block-start-style border-block-start-color'
	'border-block-style':    'border-block-start-style border-block-end-style'
	'border-block-width':    'border-block-start-width border-block-end-width'
	'border-bottom':         'border-bottom-width border-bottom-style border-bottom-color'
	'border-color':          'border-top-color border-right-color border-bottom-color border-left-color'
	'border-image':          'border-image-source border-image-slice border-image-width border-image-outset border-image-repeat'
	'border-inline':         'border-inline-width border-inline-style border-inline-color'
	'border-inline-color':   'border-inline-start-color border-inline-end-color'
	'border-inline-end':     'border-inline-end-width border-inline-end-style border-inline-end-color'
	'border-inline-start':   'border-inline-start-width border-inline-start-style border-inline-start-color'
	'border-inline-style':   'border-inline-start-style border-inline-end-style'
	'border-inline-width':   'border-inline-start-width border-inline-end-width'
	'border-left':           'border-left-width border-left-style border-left-color'
	'border-radius':         'border-top-left-radius border-top-right-radius border-bottom-right-radius border-bottom-left-radius'
	'border-right':          'border-right-width border-right-style border-right-color'
	'border-style':          'border-top-style border-right-style border-bottom-style border-left-style'
	'border-top':            'border-top-width border-top-style border-top-color'
	'border-width':          'border-top-width border-right-width border-bottom-width border-left-width'
	'column-rule':           'column-rule-width column-rule-style column-rule-color'
	'columns':               'column-width column-count column-height'
	'flex':                  'flex-grow flex-shrink flex-basis'
	'flex-flow':             'flex-direction flex-wrap'
	'font':                  'font-style font-variant font-weight font-stretch font-size line-height font-family font-feature-settings font-kerning font-language-override font-optical-sizing font-size-adjust font-variation-settings'
	'font-synthesis':        'font-synthesis-weight font-synthesis-style font-synthesis-small-caps font-synthesis-position'
	'font-variant':          'font-variant-ligatures font-variant-position font-variant-caps font-variant-numeric font-variant-alternates font-variant-east-asian font-variant-emoji'
	'gap':                   'row-gap column-gap'
	'grid':                  'grid-template-rows grid-template-columns grid-template-areas grid-auto-rows grid-auto-columns grid-auto-flow'
	'grid-area':             'grid-row-start grid-column-start grid-row-end grid-column-end'
	'grid-column':           'grid-column-start grid-column-end'
	'grid-gap':              'grid-row-gap grid-column-gap'
	'grid-row':              'grid-row-start grid-row-end'
	'grid-template':         'grid-template-rows grid-template-columns grid-template-areas'
	'inset':                 'top right bottom left'
	'inset-block':           'inset-block-start inset-block-end'
	'inset-inline':          'inset-inline-start inset-inline-end'
	'list-style':            'list-style-type list-style-position list-style-image'
	'margin':                'margin-top margin-right margin-bottom margin-left'
	'margin-block':          'margin-block-start margin-block-end'
	'margin-inline':         'margin-inline-start margin-inline-end'
	'mask':                  'mask-image mask-position mask-size mask-repeat mask-origin mask-clip mask-composite mask-mode mask-border'
	'mask-border':           'mask-border-source mask-border-slice mask-border-width mask-border-outset mask-border-repeat mask-border-mode'
	'outline':               'outline-width outline-style outline-color'
	'overflow':              'overflow-x overflow-y'
	'overscroll-behavior':   'overscroll-behavior-x overscroll-behavior-y'
	'padding':               'padding-top padding-right padding-bottom padding-left'
	'padding-block':         'padding-block-start padding-block-end'
	'padding-inline':        'padding-inline-start padding-inline-end'
	'place-content':         'align-content justify-content'
	'place-items':           'align-items justify-items'
	'place-self':            'align-self justify-self'
	'scroll-margin':         'scroll-margin-top scroll-margin-right scroll-margin-bottom scroll-margin-left'
	'scroll-margin-block':   'scroll-margin-block-start scroll-margin-block-end'
	'scroll-margin-inline':  'scroll-margin-inline-start scroll-margin-inline-end'
	'scroll-padding':        'scroll-padding-top scroll-padding-right scroll-padding-bottom scroll-padding-left'
	'scroll-padding-block':  'scroll-padding-block-start scroll-padding-block-end'
	'scroll-padding-inline': 'scroll-padding-inline-start scroll-padding-inline-end'
	'text-decoration':       'text-decoration-line text-decoration-style text-decoration-color text-decoration-thickness'
	'text-emphasis':         'text-emphasis-style text-emphasis-color'
	'transition':            'transition-property transition-duration transition-timing-function transition-delay transition-behavior'
}

// unweb_additional_affected_properties are the ones a shorthand affects besides those.
const unweb_additional_affected_properties = {
	'animation':            'animation-trigger'
	'background':           'background-position-x background-position-y background-repeat-x background-repeat-y'
	'background-position':  'background-position-x background-position-y'
	'background-repeat':    'background-repeat-x background-repeat-y'
	'caret':                'caret-color caret-animation caret-shape'
	'position-try':         'position-try-order position-try-fallbacks'
	'text-box':             'text-box-trim text-box-edge'
	'text-decoration-skip': 'text-decoration-skip-self text-decoration-skip-box text-decoration-skip-spaces text-decoration-skip-ink'
	'text-wrap':            'text-wrap-mode text-wrap-style'
	'white-space':          'white-space-collapse text-wrap-mode white-space-trim'
}

// unweb_affected_properties ports shorthandToAffectedProperties: the properties a shorthand sets or
// resets, with those of the shorthands among them, in the order of the original.
fn unweb_affected_properties(shorthand string) []string {
	mut out := []string{}
	unweb_add_affected_properties(shorthand, mut out)
	for property in (unweb_additional_affected_properties[shorthand] or { '' }).fields() {
		if property !in out {
			out << property
		}
	}
	return out
}

fn unweb_add_affected_properties(shorthand string, mut out []string) {
	for property in (unweb_shorthand_properties[shorthand] or { return }).fields() {
		if property !in out {
			out << property
		}
		unweb_add_affected_properties(property, mut out)
	}
}

// unweb_vendor_prefix ports getVendorPrefix: `/^-\w+-/`.
fn unweb_vendor_prefix(property string) string {
	if !property.starts_with('-') {
		return ''
	}
	mut end := 1
	for end < property.len && (property[end].is_alnum() || property[end] == `_`) {
		end++
	}
	return if end > 1 && end < property.len && property[end] == `-` {
		property[..end + 1]
	} else {
		''
	}
}

// unweb_hyphenated ports ``name.replaceAll(/[A-Z]/gu, letter => `-${letter.toLowerCase()}`)``.
fn unweb_hyphenated(name string) string {
	mut out := []u8{cap: name.len + 4}
	for b in name {
		if b.is_capital() {
			out << `-`
			out << b + 32
		} else {
			out << b
		}
	}
	return out.bytestr()
}

// ---- native URL objects (utils/is-url.js)

enum UnwebUrl {
	unknown
	url
	non_url
}

fn unweb_combine_url(kinds []UnwebUrl) UnwebUrl {
	if kinds.all(it == .url) {
		return .url
	}
	return if UnwebUrl.unknown !in kinds && UnwebUrl.non_url in kinds {
		UnwebUrl.non_url
	} else {
		UnwebUrl.unknown
	}
}

fn unweb_combine_url_union(kinds []UnwebUrl) UnwebUrl {
	return if UnwebUrl.url in kinds && UnwebUrl.non_url in kinds {
		UnwebUrl.unknown
	} else {
		unweb_combine_url(kinds)
	}
}

// unweb_is_url ports isUrl: the expression is a known native URL.
fn (mut c Checker) unweb_is_url(mut ctx UnCtx, node int) bool {
	mut visited := map[int]bool{}
	return c.unweb_url_kind(mut ctx, node, mut visited) == .url
}

// unweb_is_fresh_url ports isFreshUrl: the expression constructs a native URL.
fn (mut c Checker) unweb_is_fresh_url(ctx &UnCtx, node int) bool {
	t := ctx.t
	match t.typ(node) {
		.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion, .ts_non_null_expression {
			return c.unweb_is_fresh_url(ctx, t.node(node, .expression) or { return false })
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return false }
			return c.unweb_is_fresh_url(ctx, expressions.last())
		}
		.conditional_expression {
			return c.unweb_is_fresh_url(ctx, t.node(node, .consequent) or { return false })
				&& c.unweb_is_fresh_url(ctx, t.node(node, .alternate) or { return false })
		}
		.new_expression {
			return c.unweb_is_url_constructor(ctx, t.node(node, .callee) or { return false })
		}
		else {
			return false
		}
	}
}

// unweb_url_kind ports getUrlType.
fn (mut c Checker) unweb_url_kind(mut ctx UnCtx, node int, mut visited map[int]bool) UnwebUrl {
	t := ctx.t
	match t.typ(node) {
		.identifier {
			kind := c.unweb_url_variable_kind(mut ctx, node, mut visited)
			if kind != .unknown {
				return kind
			}
		}
		.ts_as_expression, .ts_type_assertion {
			mut types := map[string]bool{}
			kind := c.unweb_url_annotation_kind(ctx, t.node(node, .type_annotation) or { -1 },
				c.unb_scope_of(ctx.root, t, node), mut types)
			return if kind == .unknown {
				c.unweb_url_kind(mut ctx, t.node(node, .expression) or { return .unknown }, mut
					visited)
			} else {
				kind
			}
		}
		.ts_satisfies_expression, .ts_non_null_expression {
			return c.unweb_url_kind(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return .unknown }
			return c.unweb_url_kind(mut ctx, expressions.last(), mut visited)
		}
		.conditional_expression {
			consequent := t.node(node, .consequent) or { return .unknown }
			alternate := t.node(node, .alternate) or { return .unknown }
			return unweb_combine_url([
				c.unweb_url_kind(mut ctx, consequent, mut visited),
				c.unweb_url_kind(mut ctx, alternate, mut visited),
			])
		}
		.new_expression {
			callee := t.node(node, .callee) or { return .unknown }
			if c.unweb_is_url_constructor(ctx, callee) {
				return .url
			}
			if c.unweb_is_known_non_url_constructor(ctx, callee) {
				return .non_url
			}
			kind := c.unweb_url_type_kind(ctx, node)
			return if kind == .unknown { UnwebUrl.non_url } else { kind }
		}
		.call_expression {
			kind := c.unweb_url_return_kind(ctx, node)
			if kind != .unknown {
				return kind
			}
		}
		else {}
	}

	return c.unweb_url_type_kind(ctx, node)
}

// unweb_is_before ports isDefinitionBeforeReference.
fn unweb_is_before(t &estree.EsTree, def ScopeDefinition, node int) bool {
	return treesitter.node_start(def.name) <= t.nodes[node].start
}

// unweb_is_url_import ports isUrlImport: `import {URL} from 'node:url'`.
fn (mut c Checker) unweb_is_url_import(t &estree.EsTree, def ScopeDefinition) bool {
	return c.unweb_is_url_import_of(t, def, 'URL')
}

// unweb_is_url_import_of: the definition is an import of `name` from the `url` module of Node.js.
fn (mut c Checker) unweb_is_url_import_of(t &estree.EsTree, def ScopeDefinition, name string) bool {
	if def.kind != .import_binding {
		return false
	}
	local := c.es_index_of(t, def.name) or { return false }
	specifier := t.nodes[local].parent
	if !un_is_type(t, specifier, .import_specifier) {
		return false
	}
	imported := t.node(specifier, .imported) or { return false }
	return t.typ(imported) == .identifier && (t.string_of(imported, .name) or { '' }) == name
		&& unweb_is_url_source(t, t.node(t.nodes[specifier].parent, .source) or { -1 })
}

fn unweb_is_url_source(t &estree.EsTree, source int) bool {
	return un_is_string_literal(t, source)
		&& (un_static_string_value(t, source) or { '' }) in ['node:url', 'url']
}

// unweb_has_visible_value ports hasVisibleValueDefinition of `URL`: a value of the file hides the
// global at the place of the node.
fn (mut c Checker) unweb_has_visible_value(ctx &UnCtx, node int) bool {
	tree := c.scope_tree(ctx.root)
	mut scope := c.unb_scope_of(ctx.root, ctx.t, node)
	for scope >= 0 {
		if v := tree.set_get(scope, 'URL') {
			for def in tree.variables[v].defs {
				if !c.unc_is_type_only_definition(ctx.t, def) && unweb_is_before(ctx.t, def, node) {
					return true
				}
			}
		}
		scope = tree.scopes[scope].upper
	}
	return false
}

// unweb_definitions are the definitions of the variable of an identifier.
fn (mut c Checker) unweb_definitions(ctx &UnCtx, node int) []ScopeDefinition {
	v := c.unb_find_variable(ctx.root, ctx.t, node)
	return if v < 0 { []ScopeDefinition{} } else { c.scope_tree(ctx.root).variables[v].defs }
}

// unweb_is_url_constructor ports isUrlConstructor: the global `URL`, or the one of Node.js.
fn (mut c Checker) unweb_is_url_constructor(ctx &UnCtx, node int) bool {
	t := ctx.t
	if t.typ(node) != .identifier {
		return false
	}
	defs := c.unweb_definitions(ctx, node)
	if (t.string_of(node, .name) or { '' }) == 'URL' && !c.unweb_has_visible_value(ctx, node)
		&& (c.unb_is_global_identifier(ctx.root, t, node)
			|| (defs.len > 0 && defs.all(c.unc_is_type_only_definition(t, it)))) {
		return true
	}
	return defs.any(c.unweb_is_url_import(t, it) && !c.unc_is_type_only_definition(t, it))
}

// unweb_is_known_non_url_constructor ports isKnownNonUrlConstructor.
fn (mut c Checker) unweb_is_known_non_url_constructor(ctx &UnCtx, node int) bool {
	return c.unweb_definitions(ctx, node).any(!c.unc_is_type_only_definition(ctx.t, it)
		&& !c.unweb_is_url_import(ctx.t, it))
}

// unweb_definition_scope ports getDefinitionScope.
fn (mut c Checker) unweb_definition_scope(ctx &UnCtx, def ScopeDefinition) int {
	name := c.es_index_of(ctx.t, def.name) or { return 0 }
	return c.unb_scope_of(ctx.root, ctx.t, name)
}

// unweb_url_annotation_kind ports getTypeAnnotationType; `visited` are the definitions it comes from.
fn (mut c Checker) unweb_url_annotation_kind(ctx &UnCtx, node int, scope int, mut visited map[string]bool) UnwebUrl {
	t := ctx.t
	if node < 0 {
		return .unknown
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unweb_url_annotation_kind(ctx, t.node(node, .type_annotation) or { -1 }, scope, mut
				visited)
		}
		.ts_type_reference {
			return c.unweb_url_reference_kind(ctx, t.node(node, .type_name) or { return .unknown },
				scope, mut visited)
		}
		.ts_union_type, .ts_intersection_type {
			mut kinds := []UnwebUrl{}
			for typ in t.list(node, .types) or { []int{} } {
				kinds << c.unweb_url_annotation_kind(ctx, typ, scope, mut visited)
			}
			return if t.typ(node) == .ts_union_type {
				unweb_combine_url_union(kinds)
			} else {
				unweb_combine_url(kinds)
			}
		}
		.ts_import_type {
			qualifier := t.node(node, .qualifier) or { return .non_url }
			return if unweb_is_url_source(t, t.node(node, .source) or { -1 })
				&& t.typ(qualifier) == .identifier
				&& (t.string_of(qualifier, .name) or { '' }) == 'URL' {
				UnwebUrl.url
			} else {
				UnwebUrl.non_url
			}
		}
		else {
			return .non_url
		}
	}
}

// unweb_url_reference_kind ports getTypeReferenceType, from the name of the type.
fn (mut c Checker) unweb_url_reference_kind(ctx &UnCtx, type_name int, scope int, mut visited map[string]bool) UnwebUrl {
	t := ctx.t
	if t.typ(type_name) != .identifier {
		return .unknown
	}
	// The binding of the parser respects forward declarations and the scopes of function signatures.
	tree := c.scope_tree(ctx.root)
	mut defs := []ScopeDefinition{}
	if identifier := t.ts_node(type_name) {
		key := node_key(identifier)
		for r in tree.scopes[scope].references {
			if node_key(tree.references[r].identifier) == key {
				if tree.references[r].resolved >= 0 {
					defs = tree.variables[tree.references[r].resolved].defs.clone()
				}
				break
			}
		}
	}
	if defs.len == 0 {
		return if (t.string_of(type_name, .name) or { '' }) == 'URL' {
			UnwebUrl.url
		} else {
			UnwebUrl.unknown
		}
	}
	def := defs[0]
	key := '${node_key(def.node)}:${def.kind}'
	if visited[key] {
		return .unknown
	}
	if c.unweb_is_url_import(t, def) {
		return .url
	}
	visited[key] = true
	mut kind := UnwebUrl.unknown
	node := c.es_index_of(t, def.node) or { -1 }
	if def.kind == .type_definition && un_is_type(t, node, .ts_type_alias_declaration) {
		kind = c.unweb_url_annotation_kind(ctx, t.node(node, .type_annotation) or { -1 },
			c.unweb_definition_scope(ctx, def), mut visited)
	} else if def.kind == .class_name {
		kind = .non_url
	}
	visited.delete(key)
	return kind
}

// unweb_url_variable_kind ports getTypeFromVariable.
fn (mut c Checker) unweb_url_variable_kind(mut ctx UnCtx, node int, mut visited map[int]bool) UnwebUrl {
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, node)
	def := c.unb_single_definition(ctx.root, v) or { return .unknown }
	if visited[v] || !unweb_is_before(t, def, node) {
		return .unknown
	}
	if init := c.unb_definition_initializer_of(t, def, 'const') {
		visited[v] = true
		kind := c.unweb_url_kind(mut ctx, init, mut visited)
		visited.delete(v)
		if kind != .unknown {
			return kind
		}
	}
	name := c.es_index_of(t, def.name) or { return .unknown }
	mut types := map[string]bool{}
	return c.unweb_url_annotation_kind(ctx, t.node(name, .type_annotation) or { -1 },
		c.unweb_definition_scope(ctx, def), mut types)
}

// unweb_url_return_kind ports getTypeFromFunctionReturn.
fn (mut c Checker) unweb_url_return_kind(ctx &UnCtx, call int) UnwebUrl {
	t := ctx.t
	callee := t.node(call, .callee) or { return .unknown }
	v := c.unb_find_variable(ctx.root, t, callee)
	def := c.unb_single_definition(ctx.root, v) or { return .unknown }
	node := c.es_index_of(t, def.node) or { return .unknown }
	mut types := map[string]bool{}
	return c.unweb_url_annotation_kind(ctx, t.node(node, .return_type) or { -1 },
		c.unweb_definition_scope(ctx, def), mut types)
}

// unweb_url_type_kind ports getTypeFromTypeInformation.
fn (mut c Checker) unweb_url_type_kind(ctx &UnCtx, node int) UnwebUrl {
	mut stats := Stats{}
	typ := c.unb_type_of(ctx.t, node, ctx.abs_path, mut stats) or { return .unknown }
	return c.unweb_url_ts_kind(typ) or { UnwebUrl.unknown }
}

// unweb_url_ts_kind ports getTypeScriptUrlType.
fn (mut c Checker) unweb_url_ts_kind(typ TypeResponse) !UnwebUrl {
	if unc_is_unknown_type(typ) || typ.flags & type_flag_type_parameter != 0 {
		return .unknown
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unweb_url_ts_kind(constraint)
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		mut kinds := []UnwebUrl{}
		for member in c.members_of(typ)! {
			kinds << c.unweb_url_ts_kind(member)!
		}
		return if typ.flags & type_flag_union != 0 {
			unweb_combine_url_union(kinds)
		} else {
			unweb_combine_url(kinds)
		}
	}
	symbol := c.unb_type_symbol(typ)!
	return if symbol.name == 'URL' && c.unc_is_default_library_symbol(symbol)! {
		UnwebUrl.url
	} else {
		UnwebUrl.non_url
	}
}
