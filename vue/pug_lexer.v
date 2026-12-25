module vue

// A port of pug-lexer 5.0.1 (without plugins), which vue-eslint-parser-template-tokenizer-pug 1.0.0
// reads a pug template with (pug.v). Each function that reads a token is the one of the same name.
// The text is UTF-8 and its lines and columns are pug-lexer's: from 1, in UTF-16 units.

struct PugPosition {
	line   int
	column int
}

struct PugToken {
mut:
	typ   string
	start PugPosition
	end   PugPosition
	// val is `val` when it is a string; an attribute without a value has none.
	val     string
	has_val bool
	name    string // of an attribute
}

// PugError is an error of pug-lexer (its code without `PUG:`).
struct PugError {
	Error
	reason string
	text   string
	line   int
	column int
}

fn (e PugError) msg() string {
	return e.text
}

// What pug-lexer throws that is not an error of its own (an assertion, a TypeError): the tokenizer
// lets it out, and the whole file is a parsing error.
struct PugCrash {
	Error
	text string
}

fn (e PugCrash) msg() string {
	return e.text
}

struct PugLexer {
	interpolated bool
	parsers      &Parsers = unsafe { nil } // of the expressions (pug_expression_error)
mut:
	input  string
	pos    int // how much of the input is consumed
	line   int
	column int
	// indents is indentStack, whose first is the last here.
	indents []int
	// indent_with is what the first indented line has: 0 when no line is, a tab or a space.
	indent_with           u8
	interpolation_allowed bool = true
	tokens                []PugToken
	ended                 bool
}

fn new_pug_lexer(text string, parsers &Parsers, interpolated bool, line int, column int) PugLexer {
	return PugLexer{
		interpolated: interpolated
		parsers:      parsers
		input:        text.trim_string_left('\ufeff').replace('\r\n', '\n').replace('\r', '\n')
		line:         line
		column:       column
		indents:      [0]
	}
}

// rest is `this.input`: a view of the text that is left.
@[inline]
fn (l &PugLexer) rest() string {
	return unsafe { tos(l.input.str + l.pos, l.input.len - l.pos) }
}

fn (l &PugLexer) error(reason string, text string) IError {
	return IError(PugError{
		reason: reason
		text:   text
		line:   l.line
		column: l.column
	})
}

fn pug_crash(text string) IError {
	return IError(PugCrash{
		text: text
	})
}

fn (l &PugLexer) position() PugPosition {
	return PugPosition{l.line, l.column}
}

// tok is tok with a string.
fn (l &PugLexer) tok(typ string, val string) PugToken {
	return PugToken{
		typ:     typ
		start:   l.position()
		val:     val
		has_val: true
	}
}

// bare is tok without a value.
fn (l &PugLexer) bare(typ string) PugToken {
	return PugToken{
		typ:   typ
		start: l.position()
	}
}

// push is `this.tokens.push(this.tokEnd(tok))`.
fn (mut l PugLexer) push(tok PugToken) {
	l.tokens << PugToken{
		...tok
		end: l.position()
	}
}

fn (mut l PugLexer) increment_line(n int) {
	l.line += n
	if n != 0 {
		l.column = 1
	}
}

// pass moves the column (or the line) over a character: its byte `c` counts when it starts one.
fn (mut l PugLexer) pass(c u8) {
	if c == `\n` {
		l.increment_line(1)
	} else {
		l.column += pug_units(c)
	}
}

// pug_units is how many UTF-16 units a character that starts with that byte has.
@[inline]
fn pug_units(c u8) int {
	return if c & 0xc0 == 0x80 {
		0
	} else if c >= 0xf0 {
		2
	} else {
		1
	}
}

// ---- What the regular expressions of the lexer match ----

// pug_line_end is where the line that starts at `from` ends (`[^\n]*`).
fn pug_line_end(s string, from int) int {
	for i in from .. s.len {
		if s[i] == `\n` {
			return i
		}
	}
	return s.len
}

// pug_run is the end of the run of the characters `test` takes from `from`.
fn pug_run(s string, from int, test fn (u8) bool) int {
	mut i := from
	for i < s.len && test(s[i]) {
		i++
	}
	return i
}

fn pug_is_space(c u8) bool {
	return c == ` `
}

fn pug_is_blank(c u8) bool {
	return c == ` ` || c == `\t`
}

fn pug_is_white(c u8) bool {
	return c == ` ` || c == `\n` || c == `\t`
}

fn pug_is_name(c u8) bool {
	return is_word_char(c) || c == `-`
}

// pug_word tells whether the text starts with the word (`/^word\b/`).
fn pug_word(s string, word string) bool {
	return s.starts_with(word) && (s.len == word.len || !is_word_char(s[word.len]))
}

// pug_after_spaces is ` *([^x]+)` (` +` with `least` 1), where x is `\n` and `stop`: the range of its
// group, from the byte `from` on. The spaces give the group the last one when nothing follows.
fn pug_after_spaces(s string, from int, least int, stop u8) ?(int, int) {
	spaces := pug_run(s, from, pug_is_space)
	if spaces - from < least {
		return none
	}
	mut end := spaces
	for end < s.len && s[end] != `\n` && s[end] != stop {
		end++
	}
	if end > spaces {
		return spaces, end
	}
	if spaces - from > least {
		return spaces - 1, spaces
	}
	return none
}

// pug_identifier is `[a-zA-Z_$][\w$]*`: its end.
fn pug_identifier(s string, from int) ?int {
	if from >= s.len || !(is_word_char(s[from]) || s[from] == `$`) || s[from].is_digit() {
		return none
	}
	return pug_run(s, from, fn (c u8) bool {
		return is_word_char(c) || c == `$`
	})
}

// ---- The helpers of the lexer ----

// scan_end_of_line is scanEndOfLine: a token for the first `len` bytes when the line ends after them
// (or a `:` follows). The column passes the spaces they start with in any case.
fn (mut l PugLexer) scan_end_of_line(len int, typ string, val string, has_val bool) ?PugToken {
	rest := l.rest()
	spaces := pug_run(rest[..len], 0, pug_is_space)
	l.column += spaces
	mut used := len
	if len >= rest.len || rest[len] != `:` {
		used = pug_run(rest, len, pug_is_blank)
		if used < rest.len && rest[used] != `\n` {
			return none
		}
	}
	mut tok := l.bare(typ)
	tok.val = val
	tok.has_val = has_val
	l.column += utf16_length(rest[..len]) - spaces
	l.pos += used
	return tok
}

// scan_word is `this.scan(/^word\b/)`, before an error.
fn (mut l PugLexer) scan_word(word string) bool {
	if !pug_word(l.rest(), word) {
		return false
	}
	l.pos += word.len
	l.column += word.len
	return true
}

// assert_expression is assertExpression: the error is where the code stops being an expression.
fn (mut l PugLexer) assert_expression(code string) ! {
	offset := pug_expression_error(l.parsers, code) or { return }
	before := code[..offset]
	l.increment_line(before.count('\n'))
	l.column += utf16_length(before.all_after_last('\n'))
	return l.error('SYNTAX_ERROR', 'Syntax Error: Unexpected token')
}

// bracket_expression is bracketExpression: the end of the brackets that open at `skip`.
fn (mut l PugLexer) bracket_expression(skip int) !int {
	rest := l.rest()
	if skip >= rest.len || rest[skip] !in [`(`, `{`, `[`] {
		return pug_crash('The start character should be "(", "{" or "["')
	}
	end := pug_closing_bracket(rest[skip])
	return pug_parse_until(rest, end, skip + 1) or {
		if err is PugCharacterError {
			// The first line break is looked for from the bracket on.
			mut from := 0
			mut line_end := pug_line_end(rest, skip)
			for line_end < rest.len && err.index > line_end {
				l.increment_line(1)
				from = line_end + 1
				line_end = pug_line_end(rest, from)
			}
			l.column += utf16_length(rest[from..err.index])
			if err.reason == pug_end_of_string {
				return l.error('NO_END_BRACKET',
					'The end of the string reached with no closing bracket ${end.ascii_str()} found.')
			}
			return l.error('BRACKET_MISMATCH', err.text)
		}
		return err
	}
}

// scan_indentation is scanIndentation: how many tabs or spaces the line after the line break has.
fn (mut l PugLexer) scan_indentation() ?int {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `\n` {
		return none
	}
	if l.indent_with != 0 {
		return pug_indentation(rest, 1, l.indent_with)
	}
	mut with := u8(`\t`)
	mut n := pug_indentation(rest, 1, with)
	if n == 0 {
		with = ` `
		n = pug_indentation(rest, 1, with)
	}
	if n > 0 {
		l.indent_with = with
	}
	return n
}

fn pug_indentation(s string, from int, with u8) int {
	mut i := from
	for i < s.len && s[i] == with {
		i++
	}
	return i - from
}

// ---- The tokens, in the order `advance` tries them ----

fn (mut l PugLexer) eos() !bool {
	if l.pos < l.input.len {
		return false
	}
	if l.interpolated {
		return l.error('NO_END_BRACKET',
			'End of line was reached with no closing bracket for interpolation.')
	}
	for i := l.indents.len - 1; i >= 0 && l.indents[i] != 0; i-- {
		l.push(l.bare('outdent'))
	}
	l.push(l.bare('eos'))
	l.ended = true
	return true
}

fn (mut l PugLexer) blank() bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `\n` {
		return false
	}
	end := pug_run(rest, 1, pug_is_blank)
	if end >= rest.len || rest[end] != `\n` {
		return false
	}
	l.pos += end
	l.increment_line(1)
	return true
}

fn (mut l PugLexer) comment() !bool {
	rest := l.rest()
	if !rest.starts_with('//') {
		return false
	}
	end := pug_line_end(rest, 0)
	hidden := rest.len > 2 && rest[2] == `-`
	tok := l.tok('comment', rest[if hidden { 3 } else { 2 }..end])
	l.interpolation_allowed = !hidden
	l.pos += end
	l.column += utf16_length(rest[..end])
	l.push(tok)
	l.pipeless_text(0)!
	return true
}

fn (mut l PugLexer) interpolation() !bool {
	if !l.rest().starts_with('#{') {
		return false
	}
	end := l.bracket_expression(1)!
	src := l.rest()[2..end]
	l.pos += end + 1
	tok := l.tok('interpolation', src)
	l.column += 2
	l.assert_expression(src)!
	l.increment_line(src.count('\n'))
	l.column += utf16_length(src.all_after_last('\n')) + 1
	l.push(tok)
	return true
}

fn (mut l PugLexer) tag() bool {
	rest := l.rest()
	if rest.len == 0 || !is_word_char(rest[0]) {
		return false
	}
	mut end := pug_run(rest, 0, fn (c u8) bool {
		return is_word_char(c) || c == `-` || c == `:`
	})
	for !is_word_char(rest[end - 1]) {
		end--
	}
	tok := l.tok('tag', rest[..end])
	l.pos += end
	l.column += end
	l.push(tok)
	return true
}

fn (mut l PugLexer) filter(in_include bool) !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `:` {
		return false
	}
	end := pug_run(rest, 1, pug_is_name)
	if end == 1 {
		return false
	}
	tok := l.tok('filter', rest[1..end])
	l.pos += end
	l.column += end
	l.push(tok)
	l.attrs()!
	if !in_include {
		l.interpolation_allowed = false
		l.pipeless_text(0)!
	}
	return true
}

// doctype reads the whole line.
fn (mut l PugLexer) doctype() bool {
	rest := l.rest()
	if !rest.starts_with('doctype') {
		return false
	}
	end := pug_line_end(rest, 0)
	from := pug_run(rest, 'doctype'.len, pug_is_space)
	l.push(l.scan_end_of_line(end, 'doctype', rest[from..end], true) or { return false })
	return true
}

fn (mut l PugLexer) id() !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `#` {
		return false
	}
	end := pug_run(rest, 1, pug_is_name)
	if end == 1 {
		name := pug_wrong_name(rest)!
		return l.error('INVALID_ID', '"${name}" is not a valid ID.')
	}
	tok := l.tok('id', rest[1..end])
	l.pos += end
	l.column += end
	l.push(tok)
	return true
}

// pug_wrong_name is /.[^ \t(#.:]*/ after the sign, for an error.
fn pug_wrong_name(rest string) !string {
	start := pug_run(rest, 1, fn (c u8) bool {
		return c == `\n`
	})
	if start >= rest.len {
		return pug_crash("Cannot read properties of null (reading '0')")
	}
	end := pug_run(rest, start + utf8_len(rest[start]), fn (c u8) bool {
		return c !in [` `, `\t`, `(`, `#`, `.`, `:`]
	})
	return rest[start..int_min(end, rest.len)]
}

fn (mut l PugLexer) class_name() !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `.` {
		return false
	}
	end := pug_run(rest, 1, pug_is_name)
	for i in 1 .. end {
		if rest[i] == `_` || rest[i].is_letter() {
			tok := l.tok('class', rest[1..end])
			l.pos += end
			l.column += end
			l.push(tok)
			return true
		}
	}
	if end > 1 {
		return l.error('INVALID_CLASS_NAME',
			'Class names must contain at least one letter or underscore.')
	}
	name := pug_wrong_name(rest)!
	return l.error('INVALID_CLASS_NAME',
		'"${name}" is not a valid class name.  Class names can only contain "_", "-", a-z and 0-9, and must contain at least one of "_", or a-z')
}

fn (mut l PugLexer) end_interpolation() bool {
	if l.interpolated && l.pos < l.input.len && l.input[l.pos] == `]` {
		l.pos++
		l.ended = true
		return true
	}
	return false
}

// pug_interpolation is /(\\)?([#!]){((?:.|\n)*)$/: where the `#{` or `!{` is; its rest goes to the
// end of the text (`.` takes neither a carriage return nor U+2028 or U+2029).
fn pug_interpolation(value string) ?int {
	mut from := 0
	for i in 0 .. value.len {
		if value[i] == `\r` || (value[i] == 0xe2 && i + 2 < value.len && value[i + 1] == 0x80
			&& value[i + 2] in [u8(0xa8), 0xa9]) {
			from = i + 1
		}
	}
	for i in from .. value.len - 1 {
		if value[i] in [`#`, `!`] && value[i + 1] == `{` {
			return i
		}
	}
	// The break may be right after the brace of an earlier one: nothing else to try.
	return none
}

// add_text is addText. `has_prefix`: it is called with one (an empty text then gives no token).
fn (mut l PugLexer) add_text(typ string, value string, prefix string, has_prefix bool, escaped int) ! {
	if has_prefix && value == '' && prefix == '' {
		return
	}
	end := if l.interpolated { value.index(']') or { max_int } } else { max_int }
	mut start := max_int
	mut escape := max_int
	mut code := max_int
	mut code_escaped := false
	mut sign := 0
	if l.interpolation_allowed {
		start = value.index('#[') or { max_int }
		escape = value.index('\\#[') or { max_int }
		if at := pug_interpolation(value) {
			sign = at
			code_escaped = at > 0 && value[at - 1] == `\\`
			code = if code_escaped { at - 1 } else { at }
		}
	}
	if escape != max_int && escape < end && escape < start && escape < code {
		return l.add_text(typ, value[escape + 3..], prefix + value[..escape] + '#[', true, escaped + 1)
	}
	if start != max_int && start < end && start < escape && start < code {
		mut tok := l.tok(typ, prefix + value[..start])
		l.column += utf16_length(prefix) + utf16_length(value[..start]) + escaped
		l.push(tok)
		tok = l.bare('start-pug-interpolation')
		l.column += 2
		l.push(tok)
		mut child := new_pug_lexer(value[start + 2..], l.parsers, true, l.line, l.column)
		child.read() or {
			if err is PugError {
				l.column = err.column
				return l.error(err.reason, err.text)
			}
			return err
		}
		l.column = child.column
		l.tokens << child.tokens
		tok = l.bare('end-pug-interpolation')
		l.column++
		l.push(tok)
		return l.add_text(typ, child.rest().clone(), '', false, 0)
	}
	if end != max_int && end < start && end < escape && end < code {
		if prefix != '' || end > 0 {
			l.add_text(typ, value[..end], prefix, true, 0)!
		}
		l.ended = true
		l.input = value[end + 1..] + l.rest()
		l.pos = 0
		return
	}
	if code != max_int {
		if code_escaped {
			return l.add_text(typ, value[code + 3..], prefix + value[..code] + value[sign..sign + 2],
				true, escaped + 1)
		}
		if prefix != '' || code > 0 {
			before := prefix + value[..code]
			tok := l.tok(typ, before)
			l.column += utf16_length(before) + escaped
			l.push(tok)
		}
		rest := value[code + 2..]
		mut tok := l.bare('interpolated-code')
		l.column += 2
		last := pug_parse_until(rest, `}`, 0) or {
			if err is PugCharacterError {
				l.column += utf16_length(rest[..err.index])
				if err.reason == pug_end_of_string {
					return l.error('NO_END_BRACKET',
						'End of line was reached with no closing bracket for interpolation.')
				}
				return l.error('BRACKET_MISMATCH', err.text)
			}
			return err
		}
		tok.val = rest[..last]
		tok.has_val = true
		l.assert_expression(tok.val)!
		if last + 1 < rest.len {
			l.column += utf16_length(rest[..last]) + 1
			l.push(tok)
			return l.add_text(typ, rest[last + 1..], '', false, 0)
		}
		l.column += utf16_length(rest)
		l.push(tok)
		return
	}
	text := prefix + value
	tok := l.tok(typ, text)
	l.column += utf16_length(text) + escaped
	l.push(tok)
}

fn (mut l PugLexer) text() !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] !in [`|`, ` `] {
		return false
	}
	end := pug_line_end(rest, 0)
	// /^(?:\| ?| )([^\n]+)/, then /^( )/ and /^\|( ?)/.
	from := if rest[0] == `|` && end > 2 && rest[1] == ` ` { 2 } else { 1 }
	val := if end == 1 && rest[0] == ` ` { ' ' } else { rest[from..end] }
	l.pos += end
	l.column += end - val.len
	l.add_text('text', val, '', false, 0)!
	return true
}

fn (mut l PugLexer) text_html() !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `<` {
		return false
	}
	end := pug_line_end(rest, 0)
	l.pos += end
	l.add_text('text-html', rest[..end], '', false, 0)!
	return true
}

fn (mut l PugLexer) dot() !bool {
	if !l.rest().starts_with('.') {
		return false
	}
	l.push(l.scan_end_of_line(1, 'dot', '', false) or { return false })
	l.pipeless_text(0)!
	return true
}

fn (mut l PugLexer) extends() !bool {
	rest := l.rest()
	word := if rest.starts_with('extends') { 'extends' } else { 'extend' }
	if !rest.starts_with(word) {
		return false
	}
	if rest.len == word.len || rest[word.len] in [` `, `\n`] {
		tok := l.bare('extends')
		l.pos += word.len
		l.column += word.len
		l.push(tok)
		if !l.path() {
			return l.error('NO_EXTENDS_PATH', 'missing path for extends')
		}
		return true
	}
	if l.scan_word(word) {
		return l.error('MALFORMED_EXTENDS', 'malformed extends')
	}
	return false
}

// block_named is append, prepend (after an optional `block `) and block.
fn (mut l PugLexer) block_named(word string) bool {
	rest := l.rest()
	mut from := 0
	if word != 'block' && rest.starts_with('block ') {
		from = pug_run(rest, 'block '.len, pug_is_space)
	}
	if !rest[from..].starts_with(word) {
		return false
	}
	start, end := pug_after_spaces(rest, from + word.len, 1, 0) or { return false }
	mut name := js_trim(rest[start..end])
	mut comment := 0
	if at := name.index('//') {
		comment = name.len - at
		name = js_trim(name[..at])
	}
	if name == '' {
		return false
	}
	tok := l.tok('block', name)
	used := end - comment
	mut len := used
	for len > 0 && pug_is_white(rest[len - 1]) {
		len--
	}
	l.column += utf16_length(rest[..len])
	l.push(tok)
	l.pos += used
	l.column += used - len
	return true
}

// line_token is mixinBlock, yield and default: a word alone in its line.
fn (mut l PugLexer) line_token(word string, typ string) bool {
	if !l.rest().starts_with(word) {
		return false
	}
	l.push(l.scan_end_of_line(word.len, typ, '', false) or { return false })
	return true
}

fn (mut l PugLexer) include() !bool {
	rest := l.rest()
	if !rest.starts_with('include') {
		return false
	}
	if rest.len == 'include'.len || rest['include'.len] in [`:`, ` `, `\n`] {
		tok := l.bare('include')
		l.pos += 'include'.len
		l.column += 'include'.len
		l.push(tok)
		for {
			if !l.filter(true)! {
				break
			}
		}
		if !l.path() {
			after := l.rest()
			if after.len > 0 && after[0] !in [` `, `\n`] {
				return l.fail()
			}
			return l.error('NO_INCLUDE_PATH', 'missing path for include')
		}
		return true
	}
	if l.scan_word('include') {
		return l.error('MALFORMED_INCLUDE', 'malformed include')
	}
	return false
}

fn (mut l PugLexer) path() bool {
	rest := l.rest()
	end := pug_line_end(rest, 0)
	if end < 2 || rest[0] != ` ` {
		return false
	}
	mut tok := l.scan_end_of_line(end, 'path', rest[1..end], true) or { return false }
	tok.val = js_trim(tok.val)
	if tok.val == '' {
		return false
	}
	l.push(tok)
	return true
}

fn (mut l PugLexer) case_of() !bool {
	rest := l.rest()
	if !rest.starts_with('case') {
		return false
	}
	if start, end := pug_after_spaces(rest, 'case'.len, 1, 0) {
		if tok := l.scan_end_of_line(end, 'case', rest[start..end], true) {
			units := utf16_length(tok.val)
			l.column -= units
			l.assert_expression(tok.val)!
			l.column += units
			l.push(tok)
			return true
		}
	}
	if l.scan_word('case') {
		return l.error('NO_CASE_EXPRESSION', 'missing expression for case')
	}
	return false
}

fn (mut l PugLexer) when() !bool {
	rest := l.rest()
	if !rest.starts_with('when') {
		return false
	}
	if start, end := pug_after_spaces(rest, 'when'.len, 1, `:`) {
		if found := l.scan_end_of_line(end, 'when', rest[start..end], true) {
			mut tok := found
			mut state := pug_when_state(tok.val)!
			for state.is_nesting() || state.is_string() {
				more := pug_when_rest(l.rest()) or { break }
				tok.val += more
				l.pos = int_min(l.pos + more.len, l.input.len)
				l.column += utf16_length(more)
				state = pug_when_state(tok.val)!
			}
			units := utf16_length(tok.val)
			l.column -= units
			l.assert_expression(tok.val)!
			l.column += units
			l.push(tok)
			return true
		}
	}
	if l.scan_word('when') {
		return l.error('NO_WHEN_EXPRESSION', 'missing expression for when')
	}
	return false
}

// pug_when_state is characterParser(val), whose error is not one of pug-lexer's.
fn pug_when_state(val string) !PugState {
	return pug_parse(val) or { return pug_crash(err.msg()) }
}

// pug_when_rest is /:([^:\n]+)/, anywhere in the text.
fn pug_when_rest(s string) ?string {
	for i in 0 .. s.len - 1 {
		if s[i] == `:` && s[i + 1] !in [`:`, `\n`] {
			mut end := i + 1
			for end < s.len && s[end] !in [`:`, `\n`] {
				end++
			}
			return s[i..end]
		}
	}
	return none
}

fn (mut l PugLexer) default_of() !bool {
	if l.line_token('default', 'default') {
		return true
	}
	if l.scan_word('default') {
		return l.error('DEFAULT_WITH_EXPRESSION', 'default should not have an expression')
	}
	return false
}

fn (mut l PugLexer) call() !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `+` {
		return false
	}
	mut from := 1
	for from < rest.len {
		cp, n := decode_cp(rest, from)
		if !is_js_space(cp) {
			break
		}
		from += n
	}
	name_end := pug_run(rest, from, pug_is_name)
	mut tok := PugToken{}
	mut used := name_end
	if name_end > from {
		l.pos += used
		tok = l.tok('call', rest[from..name_end])
	} else if rest[from..].starts_with('#{') {
		end := l.bracket_expression(from + 1)!
		used = end + 1
		src := rest[from + 2..end]
		l.pos += used
		l.assert_expression(src)!
		tok = l.tok('call', '#{${src}}')
	} else {
		return false
	}
	l.column += utf16_length(rest[..used])
	// The arguments, unless they are attributes.
	after := l.rest()
	open := pug_run(after, 0, pug_is_space)
	if open < after.len && after[open] == `(` {
		end := l.bracket_expression(open)!
		args := after[open + 1..end]
		mut at := leading_space_len(args)
		name := at
		at = pug_run(args, at, pug_is_name)
		equals := pug_run(args, at, pug_is_space)
		if at == name || equals >= args.len || args[equals] != `=` {
			l.column++
			l.pos += end + 1
			l.assert_expression('[${args}]')!
			for c in args {
				l.pass(c)
			}
			l.column++
		}
	}
	l.push(tok)
	return true
}

fn (mut l PugLexer) mixin_of() bool {
	rest := l.rest()
	if !rest.starts_with('mixin ') {
		return false
	}
	from := pug_run(rest, 'mixin '.len, pug_is_space)
	name_end := pug_run(rest, from, pug_is_name)
	if name_end == from {
		return false
	}
	// `(?: *\((.*)\))? *`: the arguments go to the last `)` of the line.
	mut end := name_end
	open := pug_run(rest, end, pug_is_space)
	if open < rest.len && rest[open] == `(` {
		if close := rest[open..pug_line_end(rest, open)].last_index(')') {
			end = open + close + 1
		}
	}
	end = pug_run(rest, end, pug_is_space)
	tok := l.tok('mixin', rest[from..name_end])
	l.pos += end
	l.column += utf16_length(rest[..end])
	l.push(tok)
	return true
}

fn (mut l PugLexer) conditional() !bool {
	rest := l.rest()
	mut word := ''
	for w in ['if', 'unless', 'else if', 'else'] {
		if pug_word(rest, w) {
			word = w
			break
		}
	}
	if word == '' {
		return false
	}
	end := pug_line_end(rest, 0)
	js := js_trim(rest[word.len..end])
	units := utf16_length(js)
	mut tok := l.tok(word.replace(' ', '-'), js)
	l.pos += end
	l.column += utf16_length(rest[..end]) - units
	if word == 'else' {
		if js != '' {
			return l.error('ELSE_CONDITION',
				'`else` cannot have a condition, perhaps you meant `else if`')
		}
	} else {
		l.assert_expression(js)!
		if word == 'unless' {
			tok.typ = 'if'
			tok.val = '!(${js})'
		}
	}
	l.column += units
	l.push(tok)
	return true
}

fn (mut l PugLexer) while_of() !bool {
	rest := l.rest()
	if !rest.starts_with('while') {
		return false
	}
	if start, end := pug_after_spaces(rest, 'while'.len, 1, 0) {
		l.pos += end
		l.assert_expression(rest[start..end])!
		tok := l.tok('while', rest[start..end])
		l.column += utf16_length(rest[..end])
		l.push(tok)
		return true
	}
	if l.scan_word('while') {
		return l.error('NO_WHILE_EXPRESSION', 'missing expression for while')
	}
	return false
}

// pug_loop is `(?:each|for)`: where it ends.
fn pug_loop(s string, from int) ?int {
	for word in ['each', 'for'] {
		if s[from..].starts_with(word) {
			return from + word.len
		}
	}
	return none
}

// pug_loop_names is ` +name(?: *, *name)?`: the end of the first name and of the whole.
fn pug_loop_names(s string, from int) ?(int, int, int) {
	start := pug_run(s, from, pug_is_space)
	if start == from {
		return none
	}
	end := pug_identifier(s, start)?
	comma := pug_run(s, end, pug_is_space)
	if comma < s.len && s[comma] == `,` {
		if second := pug_identifier(s, pug_run(s, comma + 1, pug_is_space)) {
			return start, end, second
		}
	}
	return start, end, end
}

// pug_dashed_loop is /^- *(?:each|for) +name(?: *, *name)? +word +([^\n]+)/.
fn pug_dashed_loop(s string, word string) bool {
	if !s.starts_with('-') {
		return false
	}
	from := pug_loop(s, pug_run(s, 1, pug_is_space)) or { return false }
	_, _, names := pug_loop_names(s, from) or { return false }
	at := pug_run(s, names, pug_is_space)
	if at == names || !s[at..].starts_with(word) {
		return false
	}
	pug_after_spaces(s, at + word.len, 1, 0) or { return false }
	return true
}

// loop_token is what each and eachOf do with their token once its variables are read.
fn (mut l PugLexer) loop_token(typ string, val string, start int, end int) ! {
	rest := l.rest()
	code := rest[start..end]
	tok := l.tok(typ, val)
	l.pos += end
	l.column += utf16_length(rest[..start])
	l.assert_expression(code)!
	l.column += utf16_length(code)
	l.push(tok)
}

fn (mut l PugLexer) each() !bool {
	rest := l.rest()
	if loop := pug_loop(rest, 0) {
		if start, name, names := pug_loop_names(rest, loop) {
			at := pug_run(rest, names, pug_is_space)
			if at > names && rest[at..].starts_with('in') {
				if from, end := pug_after_spaces(rest, at + 2, 0, 0) {
					l.loop_token('each', rest[start..name], from, end)!
					return true
				}
			}
		}
		word := rest[..loop]
		if l.scan_word(word) {
			return l.error('MALFORMED_EACH',
				'This `${word}` has a syntax error. `${word}` statements should be of the form: `${word} VARIABLE_NAME of JS_EXPRESSION`')
		}
	}
	if pug_dashed_loop(rest, 'in') {
		return l.error('MALFORMED_EACH',
			'Pug each and for should no longer be prefixed with a dash ("-"). They are pug keywords and not part of JavaScript.')
	}
	return false
}

fn (mut l PugLexer) each_of() !bool {
	rest := l.rest()
	if loop := pug_loop(rest, 0) {
		if loop < rest.len && rest[loop] == ` ` {
			line_end := pug_line_end(rest, loop)
			mut at := loop + 1
			for at + 3 <= line_end {
				if rest[at..at + 3] == ' of' {
					if from, end := pug_after_spaces(rest, at + 3, 0, 0) {
						value := rest[loop + 1..at]
						l.loop_token('eachOf', value, from, end)!
						if !pug_loop_value(js_trim(value)) {
							return l.error('MALFORMED_EACH_OF_LVAL',
								'The value variable for each must either be a valid identifier (e.g. `item`) or a pair of identifiers in square brackets (e.g. `[key, value]`).')
						}
						return true
					}
				}
				at++
			}
		}
	}
	if pug_dashed_loop(rest, 'of') {
		return l.error('MALFORMED_EACH',
			'Pug each and for should not be prefixed with a dash ("-"). They are pug keywords and not part of JavaScript.')
	}
	return false
}

// pug_loop_value tells `name` and `[name, name]`.
fn pug_loop_value(s string) bool {
	if end := pug_identifier(s, 0) {
		return end == s.len
	}
	if !s.starts_with('[') {
		return false
	}
	first := pug_identifier(s, pug_run(s, 1, pug_is_space)) or { return false }
	comma := pug_run(s, first, pug_is_space)
	if comma >= s.len || s[comma] != `,` {
		return false
	}
	second := pug_identifier(s, pug_run(s, comma + 1, pug_is_space)) or { return false }
	return s[pug_run(s, second, pug_is_space)..] == ']'
}

fn (mut l PugLexer) code() !bool {
	rest := l.rest()
	flags := if rest.starts_with('!=') {
		2
	} else if rest.starts_with('=') || rest.starts_with('-') {
		1
	} else {
		return false
	}
	line_end := pug_line_end(rest, 0)
	mut from := pug_run(rest, flags, pug_is_blank)
	if from == line_end {
		if from == flags {
			return false
		}
		from--
	}
	mut end := line_end
	if l.interpolated {
		end = from + pug_parse_until(rest[from..line_end], `]`, 0) or {
			if err is PugCharacterError {
				l.column += utf16_length(rest[..from + err.index])
				if err.reason == pug_end_of_string {
					return l.error('NO_END_BRACKET',
						'End of line was reached with no closing bracket for interpolation.')
				}
				return l.error('BRACKET_MISMATCH', err.text)
			}
			return err
		}
	}
	code := rest[from..end]
	tok := l.tok('code', code)
	l.pos += end
	l.column += from
	if rest[0] != `-` {
		l.assert_expression(code)!
	}
	l.column += utf16_length(code)
	l.push(tok)
	return true
}

fn (mut l PugLexer) block_code() !bool {
	if !l.line_token('-', 'blockcode') {
		return false
	}
	l.interpolation_allowed = false
	l.pipeless_text(0)!
	return true
}

// attribute reads an attribute of the text of the parentheses and gives what follows it.
fn (mut l PugLexer) attribute(text string) !string {
	mut str := text
	mut i := pug_run(str, 0, pug_is_white)
	for c in str[..i] {
		l.pass(c)
	}
	if i == str.len {
		return ''
	}
	mut tok := l.bare('attribute')
	mut quote := u8(0)
	if str[i] in [`'`, `"`] {
		quote = str[i]
		l.column++
		i++
	}
	name := i
	mut name_end := str.len
	for i < str.len {
		if quote != 0 {
			if str[i] == quote {
				name_end = i
				l.column++
				i++
				break
			}
		} else if pug_is_white(str[i]) || str[i] in [`!`, `=`, `,`] {
			name_end = i
			break
		}
		l.pass(str[i])
		i++
	}
	tok.name = str[name..name_end]
	val, used := l.attribute_value(str[i..])!
	tok.val = val
	tok.has_val = val != ''
	str = str[i + used..]
	l.push(tok)
	i = pug_run(str, 0, pug_is_white)
	for c in str[..i] {
		l.pass(c)
	}
	if i < str.len && str[i] == `,` {
		l.column++
		i++
	}
	return str[i..]
}

// attribute_value gives the value of an attribute ('' without one) and how much of the text it takes.
fn (mut l PugLexer) attribute_value(str string) !(string, int) {
	mut line := l.line
	mut column := l.column
	mut i := pug_run(str, 0, pug_is_white)
	for c in str[..i] {
		if c == `\n` {
			line++
			column = 1
		} else {
			column++
		}
	}
	if i == str.len {
		return '', 0
	}
	if str[i] == `!` {
		column++
		i++
		if i >= str.len || str[i] != `=` {
			found := if i < str.len { pug_character(str, i) } else { 'undefined' }
			return l.error('INVALID_KEY_CHARACTER', 'Unexpected character ${found} expected `=`')
		}
	}
	if str[i] != `=` {
		if i == 0 && !pug_is_white(str[0]) && str[0] != `,` {
			return l.error('INVALID_KEY_CHARACTER',
				'Unexpected character ${pug_character(str, 0)} expected `=`')
		}
		return '', 0
	}
	l.line = line
	l.column = column + 1
	i++
	start := pug_run(str, i, pug_is_white)
	for c in str[i..start] {
		l.pass(c)
	}
	i = start
	line = l.line
	column = l.column
	mut state := PugState{}
	for i < str.len {
		c := str[i]
		if !state.is_nesting() {
			if pug_is_white(c) {
				x := pug_run(str, i, pug_is_white)
				// The rest is white: the last attribute has no trailing white space.
				if x == str.len {
					break
				}
				// A punctuator goes on with the value.
				spread := str[x..].starts_with('...')
				if (!pug_is_punctuator(str[x]) || str[x] == `:` || spread)
					&& pug_is_expression(l.parsers, str[start..i]) {
					break
				}
			}
			if c == `,` && pug_is_expression(l.parsers, str[start..i]) {
				break
			}
		}
		state.parse_char(c) or { return pug_crash(err.msg()) }
		if c == `\n` {
			line++
			column = 1
		} else {
			column += pug_units(c)
		}
		i++
	}
	l.assert_expression(str[start..i])!
	l.line = line
	l.column = column
	return str[start..i], i
}

fn pug_character(s string, at int) string {
	return s[at..int_min(at + utf8_len(s[at]), s.len)]
}

fn (mut l PugLexer) attrs() !bool {
	rest := l.rest()
	if rest.len == 0 || rest[0] != `(` {
		return false
	}
	mut tok := l.bare('start-attributes')
	end := l.bracket_expression(0)!
	mut str := rest[1..end]
	l.column++
	l.push(tok)
	// assertNestingCorrect never fails here: bracketExpression found the end of the same text.
	l.pos += end + 1
	for str != '' {
		str = l.attribute(str)!
	}
	tok = l.bare('end-attributes')
	l.column++
	l.push(tok)
	return true
}

fn (mut l PugLexer) attributes_block() !bool {
	if !pug_word(l.rest(), '&attributes') {
		return false
	}
	mut tok := l.bare('&attributes')
	l.pos += '&attributes'.len
	l.column += '&attributes'.len
	end := l.bracket_expression(0)!
	tok.val = l.rest()[1..end]
	tok.has_val = true
	l.column += utf16_length(l.rest()[..end + 1])
	l.pos += end + 1
	l.push(tok)
	return true
}

fn (mut l PugLexer) indent() !bool {
	indents := l.scan_indentation() or { return false }
	l.increment_line(1)
	l.pos += indents + 1
	rest := l.rest()
	if rest.len > 0 && pug_is_blank(rest[0]) {
		return l.error('INVALID_INDENTATION',
			'Invalid indentation, you can use tabs or spaces but not both')
	}
	l.interpolation_allowed = true
	// A blank line.
	if rest.len > 0 && rest[0] == `\n` {
		return true
	}
	current := l.indents.last()
	if indents < current {
		mut count := 0
		for l.indents.last() > indents {
			before := if l.indents.len > 1 { l.indents[l.indents.len - 2] } else { max_int }
			if before < indents {
				return l.error('INCONSISTENT_INDENTATION',
					'Inconsistent indentation. Expecting either ${before} or ${l.indents.last()} spaces/tabs.')
			}
			count++
			l.indents.pop()
		}
		for _ in 0 .. count {
			l.column = 1
			tok := l.bare('outdent')
			l.column = l.indents.last() + 1
			l.push(tok)
		}
	} else if indents > 0 && indents != current {
		tok := l.bare('indent')
		l.column = 1 + indents
		l.push(tok)
		l.indents << indents
	} else {
		tok := l.bare('newline')
		l.column = 1 + int_min(current, indents)
		l.push(tok)
	}
	return true
}

// pipeless_text is pipelessText: the lines indented by `indented` or more (0: as the first one).
fn (mut l PugLexer) pipeless_text(indented int) !bool {
	for l.blank() {
	}
	first := l.scan_indentation() or { 0 }
	indents := if indented > 0 { indented } else { first }
	if indents <= l.indents.last() {
		return false
	}
	l.push(l.bare('start-pipeless-text'))
	rest := l.rest()
	mut lines := []string{}
	mut matched := []bool{}
	mut at := 0
	for {
		// Each line has its line break before it.
		start := int_min(at + 1, rest.len)
		end := pug_line_end(rest, start)
		line := rest[start..end]
		n := pug_indentation(rest, start, l.indent_with)
		is_indented := n >= indents
		matched << is_indented
		takes := is_indented || js_trim(line) == ''
		if takes {
			at += line.len + 1
			lines << if line.len > indents { line[indents..] } else { '' }
		} else if n > l.indents.last() {
			// Indented less than the first line, but indented: it is all read again with that.
			l.tokens.pop()
			return l.pipeless_text(n)
		}
		if at >= rest.len || !takes {
			break
		}
	}
	l.pos = int_min(l.pos + at, l.input.len)
	for l.pos == l.input.len && lines.len > 0 && lines.last() == '' {
		lines.pop()
	}
	for i, line in lines {
		l.increment_line(1)
		tok := l.bare('newline')
		if matched[i] {
			l.column += indents
		}
		if i != 0 {
			l.push(tok)
		}
		l.add_text('text', line, '', false, 0)!
	}
	l.push(l.bare('end-pipeless-text'))
	return true
}

fn (mut l PugLexer) slash() bool {
	if !l.rest().starts_with('/') {
		return false
	}
	tok := l.bare('slash')
	l.pos++
	l.column++
	l.push(tok)
	return true
}

fn (mut l PugLexer) colon() bool {
	rest := l.rest()
	if !rest.starts_with(': ') {
		return false
	}
	end := pug_run(rest, 1, pug_is_space)
	tok := l.bare(':')
	l.pos += end
	l.column += end
	l.push(tok)
	return true
}

fn (l &PugLexer) fail() IError {
	rest := l.rest()
	mut end := 0
	for _ in 0 .. 5 {
		if end < rest.len {
			end = int_min(end + utf8_len(rest[end]), rest.len)
		}
	}
	return l.error('UNEXPECTED_TEXT', 'unexpected text "${rest[..end]}"')
}

fn (mut l PugLexer) advance() ! {
	if l.blank() {
		return
	}
	if l.eos()! {
		return
	}
	if l.end_interpolation() || l.line_token('yield', 'yield') || l.doctype() {
		return
	}
	if l.interpolation()! {
		return
	}
	if l.case_of()! {
		return
	}
	if l.when()! {
		return
	}
	if l.default_of()! {
		return
	}
	if l.extends()! {
		return
	}
	if l.block_named('append') || l.block_named('prepend') || l.block_named('block') || l.line_token('block', 'mixin-block') {
		return
	}
	if l.include()! {
		return
	}
	if l.mixin_of() {
		return
	}
	if l.call()! {
		return
	}
	if l.conditional()! {
		return
	}
	if l.each_of()! {
		return
	}
	if l.each()! {
		return
	}
	if l.while_of()! {
		return
	}
	if l.tag() {
		return
	}
	if l.filter(false)! {
		return
	}
	if l.block_code()! {
		return
	}
	if l.code()! {
		return
	}
	if l.id()! {
		return
	}
	if l.dot()! {
		return
	}
	if l.class_name()! {
		return
	}
	if l.attrs()! {
		return
	}
	if l.attributes_block()! {
		return
	}
	if l.indent()! {
		return
	}
	if l.text()! {
		return
	}
	if l.text_html()! {
		return
	}
	if l.comment()! {
		return
	}
	if l.slash() || l.colon() {
		return
	}
	return l.fail()
}

// read is getTokens.
fn (mut l PugLexer) read() ! {
	for !l.ended {
		l.advance()!
	}
}
