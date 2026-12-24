module rules

import jsregexp

// Port of picomatch 4.0.7 with the options that @stylistic/eslint-plugin 6.1.1 gives it
// (`{ noglobstar: true }`, on POSIX): the regular expression of a glob, and what it matches. What
// other options turn on is not here, nor what is never reached with this one (globstars).

const spm_one_char = '(?=.)'
const spm_no_dot = r'(?!\.)'
const spm_star = '[^/]*?'
const spm_qmark = '[^/]'
const spm_qmark_no_dot = r'[^.\/]'
const spm_no_dot_slash = r'(?!\.{0,1}(?:\/|$))'
const spm_globstar = r'(?:(?:(?!(?:^|\/)\.).)*?)'

const spm_replacements = {
	'***':      '*'
	'**/**':    '**'
	'**/**/**': '**'
}

const spm_posix_classes = {
	'alnum':  'a-zA-Z0-9'
	'alpha':  'a-zA-Z'
	'ascii':  r'\x00-\x7F'
	'blank':  r' \t'
	'cntrl':  r'\x00-\x1F\x7F'
	'digit':  '0-9'
	'graph':  r'\x21-\x7E'
	'lower':  'a-z'
	'print':  r'\x20-\x7E '
	'punct':  r'\-!"#$%&' + "'" + r'()\*+,./:;<=>?@[\]^_`{|}~'
	'space':  r' \t\r\n\v\f'
	'upper':  'A-Z'
	'word':   'A-Za-z0-9_'
	'xdigit': 'A-Fa-f0-9'
}

// SpmGlob is a pattern and its regular expression; an invalid one matches nothing.
struct SpmGlob {
	pattern  string
	is_valid bool
	regex    jsregexp.JsRegex
}

// spm_glob ports picomatch(pattern): an error for an empty one, for which picomatch throws.
fn spm_glob(pattern string) !SpmGlob {
	if pattern == '' {
		return error('Expected pattern to be a non-empty string')
	}
	regex := jsregexp.js_regex_new(spm_source(pattern), '') or {
		return SpmGlob{
			pattern: pattern
		}
	}
	return SpmGlob{
		pattern:  pattern
		is_valid: true
		regex:    regex
	}
}

// spm_source ports makeRe: the source of the regular expression of a glob.
fn spm_source(pattern string) string {
	mut output := ''
	mut negated := false
	if pattern[0] in [`.`, `*`] {
		output = spm_fast_path(pattern)
	}
	if output == '' {
		parsed := spm_parse(pattern, true)
		output = parsed.output
		negated = parsed.negated
	}
	source := '^(?:' + output + ')$'
	return if negated { '^(?!' + source + ').*$' } else { source }
}

fn (g &SpmGlob) matches(text string) bool {
	if text == '' {
		return false
	}
	if text == g.pattern {
		return true
	}
	if !g.is_valid {
		return false
	}
	return g.regex.test(utf16_units(text)) or { false }
}

// --- Fast paths ---

// spm_fast_path ports parse.fastpaths: the expression of the most common globs, '' for another one.
fn spm_fast_path(pattern string) string {
	glob := spm_replacements[pattern] or { pattern }
	source := spm_fast_source(glob.trim_string_left('./'))
	return if source == '' { '' } else { source + r'\/?' }
}

fn spm_fast_source(glob string) string {
	directories := '(?:' + spm_no_dot + spm_star + r'\/)?'
	match glob {
		'*' {
			return spm_no_dot + spm_one_char + spm_star
		}
		'.*' {
			return r'\.' + spm_one_char + spm_star
		}
		'*.*' {
			return spm_no_dot + spm_star + r'\.' + spm_one_char + spm_star
		}
		'*/*' {
			return spm_no_dot + spm_star + r'\/' + spm_one_char + spm_no_dot + spm_star
		}
		'**' {
			return spm_no_dot + spm_star
		}
		'**/*' {
			return directories + spm_no_dot + spm_one_char + spm_star
		}
		'**/*.*' {
			return directories + spm_no_dot + spm_star + r'\.' + spm_one_char + spm_star
		}
		'**/.*' {
			return directories + r'\.' + spm_one_char + spm_star
		}
		else {
			// `/^(.*?)\.(\w+)$/`
			dot := glob.last_index('.') or { return '' }
			extension := glob[dot + 1..]
			if extension == '' || !extension.runes().all(spm_is_word(it))
				|| glob[..dot].runes().any(spm_is_line_break(it)) {
				return ''
			}
			source := spm_fast_source(glob[..dot])
			return if source == '' { '' } else { source + r'\.' + extension }
		}
	}
}

// --- Text helpers ---

fn spm_is_word(r rune) bool {
	return (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`) || (r >= `0` && r <= `9`) || r == `_`
}

fn spm_is_line_break(r rune) bool {
	return r == `\n` || r == `\r` || r == 0x2028 || r == 0x2029
}

// spm_is_special tells whether a character has a meaning in a regular expression
// (REGEX_SPECIAL_CHARS).
fn spm_is_special(r rune) bool {
	return r in [`-`, `*`, `+`, `?`, `.`, `^`, `$`, `{`, `}`, `(`, `|`, `)`, `[`, `]`]
}

fn spm_escape(text string) string {
	mut escaped := []rune{cap: text.len}
	for r in text.runes() {
		if spm_is_special(r) {
			escaped << `\\`
		}
		escaped << r
	}
	return escaped.string()
}

// spm_escape_last ports escapeLast: a backslash before the last `character` that has none.
fn spm_escape_last(text string, character u8) string {
	mut at := text.len - 1
	for at >= 0 {
		if text[at] == character && (at == 0 || text[at - 1] != `\\`) {
			return text[..at] + '\\' + text[at..]
		}
		at--
	}
	return text
}

// spm_cut is `text.slice(0, -length)`.
fn spm_cut(text string, length int) string {
	return if length >= text.len || length == 0 { '' } else { text[..text.len - length] }
}

// --- Repeated extglobs ---

// spm_split_top_level ports splitTopLevel: the branches of an extglob.
fn spm_split_top_level(input string) []string {
	mut parts := []string{}
	mut bracket := 0
	mut paren := 0
	mut quoted := false
	mut value := []rune{}
	mut escaped := false
	for ch in input.runes() {
		if escaped {
			value << ch
			escaped = false
			continue
		}
		if ch == `\\` {
			value << ch
			escaped = true
			continue
		}
		if ch == `"` {
			quoted = !quoted
			value << ch
			continue
		}
		if !quoted {
			if ch == `[` {
				bracket++
			} else if ch == `]` && bracket > 0 {
				bracket--
			} else if bracket == 0 {
				if ch == `(` {
					paren++
				} else if ch == `)` && paren > 0 {
					paren--
				} else if ch == `|` && paren == 0 {
					parts << value.string()
					value = []rune{}
					continue
				}
			}
		}
		value << ch
	}
	parts << value.string()
	return parts
}

// spm_simple_branch ports normalizeSimpleBranch: a branch without globs, unescaped; '' for another
// one (no caller has a use for an empty one).
fn spm_simple_branch(branch string) string {
	mut value := js_trim(branch)
	for value.len > 3 && value.starts_with('@(') && value.ends_with(')')
		&& !value[2..value.len - 1].contains_any(r'\()[]{}|') {
		value = value[2..value.len - 1]
	}
	mut plain := []rune{}
	runes := value.runes()
	mut i := 0
	for i < runes.len {
		if runes[i] == `\\` {
			if i + 1 == runes.len || spm_is_line_break(runes[i + 1]) {
				plain << runes[i]
			}
			if i + 1 < runes.len {
				plain << runes[i + 1]
			}
			i += 2
			continue
		}
		if runes[i] in [`?`, `*`, `+`, `@`, `!`, `(`, `)`, `[`, `]`, `{`, `}`] {
			return ''
		}
		plain << runes[i]
		i++
	}
	return plain.string()
}

// spm_is_repeated: the text is one character, once or more times.
fn spm_is_repeated(text string, character rune) bool {
	return character <= 0xffff && text.runes().all(it == character)
}

// spm_repeated_overlap ports hasRepeatedCharPrefixOverlap: two branches repeat the same character.
fn spm_repeated_overlap(branches []string) bool {
	values := branches.map(spm_simple_branch(it)).filter(it != '')
	for i, value in values {
		character := value.runes()[0]
		if !spm_is_repeated(value, character) {
			continue
		}
		for other in values[i + 1..] {
			if spm_is_repeated(other, character) {
				return true
			}
		}
	}
	return false
}

// SpmRepeated is a repeated extglob, `+(…)` or `*(…)`, a pattern starts with.
struct SpmRepeated {
	kind rune
	body []rune
	end  int
}

// spm_repeated_extglob ports parseRepeatedExtglob.
fn spm_repeated_extglob(pattern []rune, require_end bool) ?SpmRepeated {
	if pattern.len < 2 || pattern[0] !in [`+`, `*`] || pattern[1] != `(` {
		return none
	}
	mut bracket := 0
	mut paren := 0
	mut quoted := false
	mut escaped := false
	for i := 1; i < pattern.len; i++ {
		ch := pattern[i]
		if escaped {
			escaped = false
		} else if ch == `\\` {
			escaped = true
		} else if ch == `"` {
			quoted = !quoted
		} else if quoted {
			continue
		} else if ch == `[` {
			bracket++
		} else if ch == `]` && bracket > 0 {
			bracket--
		} else if bracket > 0 {
			continue
		} else if ch == `(` {
			paren++
		} else if ch == `)` {
			paren--
			if paren == 0 {
				if require_end && i != pattern.len - 1 {
					return none
				}
				return SpmRepeated{
					kind: pattern[0]
					body: pattern[2..i]
					end:  i
				}
			}
		}
	}
	return none
}

// spm_star_sequence ports getStarExtglobSequenceChars: the characters of `*(a)*(b)`, none for
// another branch.
fn spm_star_sequence(branch string) []rune {
	pattern := branch.runes()
	mut index := 0
	mut characters := []rune{}
	for index < pattern.len {
		repeated := spm_repeated_extglob(pattern[index..], false) or { return [] }
		if repeated.kind != `*` {
			return []
		}
		branches := spm_split_top_level(repeated.body.string())
		if branches.len != 1 {
			return []
		}
		character := spm_simple_branch(branches[0]).runes()
		if character.len != 1 || character[0] > 0xffff {
			return []
		}
		characters << character[0]
		index += repeated.end + 1
	}
	return characters
}

// spm_analyze ports analyzeRepeatedExtglob: whether the body of a repeated extglob is one that
// takes too long to match, and what replaces the extglob then ('' for its text).
fn spm_analyze(body string) (bool, string) {
	branches := spm_split_top_level(body).map(js_trim(it))
	if branches.len > 1 {
		if branches.any(it.trim('*?') == '') || spm_repeated_overlap(branches) {
			return true, ''
		}
	}
	mut safe := []rune{}
	mut has_sequence := false
	mut combinable := true
	for branch in branches {
		characters := spm_star_sequence(branch)
		if characters.len > 0 {
			has_sequence = true
			safe << characters
			continue
		}
		literal := spm_simple_branch(branch).runes()
		if literal.len == 1 && literal[0] <= 0xffff {
			safe << literal[0]
			continue
		}
		combinable = false
		// repeatedExtglobRecursion is more than none.
		if repeated := spm_repeated_extglob(branch.runes(), true) {
			if repeated.end > 0 {
				return true, ''
			}
		}
	}
	if !has_sequence {
		return false, ''
	}
	if !combinable {
		return true, ''
	}
	mut unique := []rune{}
	for character in safe {
		if character !in unique {
			unique << character
		}
	}
	class := unique.map(spm_escape(it.str())).join('')
	return true, if unique.len == 1 { class + '*' } else { '[' + class + ']*' }
}

// --- The parser ---

@[heap]
struct SpmToken {
mut:
	kind       string
	value      string
	output     string
	has_output bool // else what it writes is its value
	is_posix   bool // a bracket with a class like `[:alpha:]`
	has_comma  bool // a brace with a comma
	has_dots   bool // a brace with a range
	// Where a brace starts, in the output and in the tokens.
	output_index int
	tokens_index int
}

// SpmExtglob is an extglob that is open.
struct SpmExtglob {
	kind         string
	close        string
	parens       int    // the ones open before it
	output       string // what there was before it
	start_index  int
	tokens_index int
mut:
	inner string
}

@[heap]
struct SpmParser {
	input []rune
mut:
	index        int = -1
	start        int
	output       string
	is_backtrack bool // the output is to be made again from the tokens
	negated      bool
	brackets     int
	braces       int
	parens       int
	quoted       bool
	tokens       []&SpmToken
	extglobs     []SpmExtglob
	open_braces  []&SpmToken
	stack        []string // what is open: brackets, parens or braces
	prev         &SpmToken = unsafe { nil }
}

// spm_peek is the character `n` places ahead, 0 past the end.
fn (p &SpmParser) spm_peek(n int) rune {
	return if p.index + n < p.input.len { p.input[p.index + n] } else { rune(0) }
}

// spm_advance reads the next character, '' at the end.
fn (mut p SpmParser) spm_advance() string {
	p.index++
	return if p.index < p.input.len { p.input[p.index].str() } else { '' }
}

fn (p &SpmParser) spm_remaining() []rune {
	return if p.index + 1 < p.input.len { p.input[p.index + 1..] } else { []rune{} }
}

fn (mut p SpmParser) spm_close(name string) {
	match name {
		'brackets' { p.brackets-- }
		'parens' { p.parens-- }
		else { p.braces-- }
	}

	if p.stack.len > 0 {
		p.stack.delete_last()
	}
}

// spm_push ports push: a text after a text is one token.
fn (mut p SpmParser) spm_push(token SpmToken) {
	if p.extglobs.len > 0 && token.kind != 'paren' {
		p.extglobs[p.extglobs.len - 1].inner += token.value
	}
	written := if token.has_output { token.output } else { token.value }
	p.output += written
	if p.prev.kind == 'text' && token.kind == 'text' {
		before := if p.prev.output != '' { p.prev.output } else { p.prev.value }
		p.prev.output = before + token.value
		p.prev.has_output = true
		p.prev.value += token.value
		return
	}
	pushed := &SpmToken{
		...token
	}
	p.tokens << pushed
	p.prev = pushed
}

// spm_push_text pushes a token that writes its value, and spm_push_output one that writes something
// else.
fn (mut p SpmParser) spm_push_text(kind string, value string) {
	p.spm_push(SpmToken{
		kind:  kind
		value: value
	})
}

fn (mut p SpmParser) spm_push_output(kind string, value string, output string) {
	p.spm_push(SpmToken{
		kind:       kind
		value:      value
		output:     output
		has_output: true
	})
}

// spm_extend adds to the last token what is written as it is.
fn (mut p SpmParser) spm_extend(value string) {
	p.prev.value += value
	p.output += value
}

// spm_open_extglob ports extglobOpen, for the character before a `(`.
fn (mut p SpmParser) spm_open_extglob(kind string, value string) {
	opening := if kind == 'negate' { '(?:(?!(?:' } else { '(?:' }
	closing := match kind {
		'negate' { '))' + spm_star + ')' }
		'qmark' { ')?' }
		'plus' { ')+' }
		else { ')*' }
	}

	extglob := SpmExtglob{
		kind:         kind
		close:        closing
		parens:       p.parens
		output:       p.output
		start_index:  p.index
		tokens_index: p.tokens.len
	}
	p.parens++
	p.stack << 'parens'
	p.spm_push_output(kind, value, if p.output != '' { '' } else { spm_one_char })
	paren := p.spm_advance()
	p.spm_push_output('paren', paren, opening)
	p.extglobs << extglob
}

// spm_close_extglob ports extglobClose.
fn (mut p SpmParser) spm_close_extglob(extglob SpmExtglob) {
	if extglob.kind in ['plus', 'star'] {
		is_risky, safe := spm_analyze(p.input[extglob.start_index + 2..p.index].string())
		if is_risky {
			literal := p.input[extglob.start_index..p.index + 1].string()
			mut first := p.tokens[extglob.tokens_index]
			first.kind = 'text'
			first.value = literal
			first.output = if safe == '' {
				spm_escape(literal)
			} else if extglob.output != '' {
				safe
			} else {
				spm_one_char + safe
			}
			first.has_output = true
			for i in extglob.tokens_index + 1 .. p.tokens.len {
				mut token := p.tokens[i]
				token.value = ''
				token.output = ''
				token.has_output = true
			}
			p.output = extglob.output + first.output
			p.is_backtrack = true
			p.spm_push_output('paren', ')', '')
			p.spm_close('parens')
			return
		}
	}
	mut output := extglob.close
	if extglob.kind == 'negate' {
		rest := p.spm_remaining()
		has_slash := extglob.inner.len > 1 && extglob.inner.contains('/')
		star := if has_slash { spm_globstar } else { spm_star }
		if has_slash || rest.all(it == `)`) {
			output = r')$))' + star
		}
		// `!(*.d).ts`: what follows is in what is not to match.
		if extglob.inner.contains('*') && rest.len > 1 && rest[0] == `.`
			&& !rest[1..].any(it in [`\\`, `/`, `.`]) {
			output = ')' + spm_parse(rest.string(), false).output + ')' + star + ')'
		}
	}
	p.spm_push_output('paren', ')', output)
	p.spm_close('parens')
}

// spm_simple ports the fast path of parse: the expression of a glob without brackets, braces,
// parentheses, quotes nor slashes (REGEX_SPECIAL_CHARS_BACKREF).
fn spm_simple(input []rune) string {
	mut output := ''
	mut has_backslashes := false
	mut at := 0
	for at < input.len {
		start := at
		if spm_is_word(input[at]) {
			output += input[at].str()
			at++
			continue
		}
		is_escaped := input[at] == `\\` && at + 1 < input.len && !spm_is_word(input[at + 1])
		if is_escaped {
			at++
		}
		first := input[at]
		mut count := 0
		for at < input.len && input[at] == first {
			count++
			at++
		}
		text := input[start..at].string()
		if first == `\\` {
			has_backslashes = true
			output += text
		} else if first == `?` {
			if is_escaped {
				output += r'\?'
			} else if start == 0 {
				output += spm_qmark_no_dot
			} else {
				output += spm_qmark
			}
			output += spm_qmark.repeat(count - 1)
		} else if first == `.` {
			output += r'\.'.repeat(count)
		} else if first == `*` {
			if is_escaped {
				output += r'\*'
			}
			if !is_escaped || count > 1 {
				output += spm_star
			}
		} else {
			if !is_escaped {
				output += '\\'
			}
			output += text
		}
	}
	return if has_backslashes { spm_collapse(output) } else { output }
}

// spm_collapse makes of several backslashes one that is escaped, when they are even, or an escape.
fn spm_collapse(text string) string {
	mut collapsed := []rune{}
	mut count := 0
	for r in text.runes() {
		if r == `\\` {
			count++
			continue
		}
		spm_add_backslashes(mut collapsed, count)
		count = 0
		collapsed << r
	}
	spm_add_backslashes(mut collapsed, count)
	return collapsed.string()
}

fn spm_add_backslashes(mut text []rune, count int) {
	if count > 0 {
		text << `\\`
		if count % 2 == 0 {
			text << `\\`
		}
	}
}

// spm_parse ports parse: the output, and whether the glob is negated.
fn spm_parse(pattern string, fast_paths bool) &SpmParser {
	replaced := spm_replacements[pattern] or { pattern }
	glob := replaced.trim_string_left('./')
	bos := &SpmToken{
		kind:       'bos'
		has_output: true
	}
	mut p := &SpmParser{
		input:  glob.runes()
		tokens: [bos]
		prev:   bos
	}
	if fast_paths && !glob.starts_with('*') && !glob.starts_with('!')
		&& !glob.contains_any('/()[]{}"') {
		p.output = '^(?:' + spm_simple(p.input) + ')$'
		return p
	}
	for p.index < p.input.len - 1 {
		p.spm_next()
	}
	for p.brackets > 0 {
		p.output = spm_escape_last(p.output, `[`)
		p.spm_close('brackets')
	}
	for p.parens > 0 {
		p.output = spm_escape_last(p.output, `(`)
		p.spm_close('parens')
	}
	for p.braces > 0 {
		p.output = spm_escape_last(p.output, `{`)
		p.spm_close('braces')
	}
	if p.prev.kind in ['star', 'bracket'] {
		p.spm_push_output('maybe_slash', '', r'\/?')
	}
	if p.is_backtrack {
		p.output = ''
		for token in p.tokens {
			written := if token.has_output { token.output } else { token.value }
			p.output += written
		}
	}
	return p
}

// spm_next reads the next token of the glob.
fn (mut p SpmParser) spm_next() {
	mut value := p.spm_advance()
	if value == '\\' {
		rest := p.spm_remaining()
		if rest.len == 0 {
			p.spm_push_text('text', r'\\')
			return
		}
		if rest[0] in [`/`, `.`, `;`] {
			return
		}
		mut slashes := 0
		for slashes < rest.len && rest[slashes] == `\\` {
			slashes++
		}
		if slashes > 2 {
			p.index += slashes
			if slashes % 2 != 0 {
				value += '\\'
			}
		}
		value += p.spm_advance()
		if p.brackets == 0 {
			p.spm_push_text('text', value)
			return
		}
	}
	if p.brackets > 0 && (value != ']' || p.prev.value in ['[', '[^']) {
		p.spm_in_brackets(value)
		return
	}
	if p.quoted && value != '"' {
		p.spm_extend(spm_escape(value))
		return
	}
	match value {
		'"' { p.quoted = !p.quoted }
		'(', ')' { p.spm_paren(value) }
		'[' { p.spm_open_bracket() }
		']' { p.spm_close_bracket() }
		'{' { p.spm_open_brace() }
		'}' { p.spm_close_brace() }
		'|' { p.spm_push_text('text', value) }
		',' { p.spm_comma() }
		'/' { p.spm_slash() }
		'.' { p.spm_dot() }
		'?' { p.spm_question_mark() }
		'!' { p.spm_exclamation() }
		'+' { p.spm_plus() }
		'@' { p.spm_at() }
		'*' { p.spm_asterisk() }
		else { p.spm_text(value) }
	}
}

// spm_in_brackets reads a character of a class, or one that is escaped.
fn (mut p SpmParser) spm_in_brackets(character string) {
	mut value := character
	if value == ':' {
		inner := p.prev.value#[1..]
		if inner.contains('[') {
			p.prev.is_posix = true
			if inner.contains(':') {
				at := p.prev.value.last_index('[') or { 0 }
				if class := spm_posix_classes[p.prev.value#[at + 2..]] {
					p.prev.value = p.prev.value[..at] + class
					p.is_backtrack = true
					p.spm_advance()
					if p.tokens.len == 2 && p.tokens[0].output == '' {
						mut bos := p.tokens[0]
						bos.output = spm_one_char
					}
					return
				}
			}
		}
	}
	next := p.spm_peek(1)
	if (value == '[' && next != `:`) || (value == '-' && next == `]`)
		|| (value == ']' && p.prev.value in ['[', '[^']) {
		value = '\\' + value
	}
	p.spm_extend(value)
}

fn (mut p SpmParser) spm_paren(value string) {
	if value == '(' {
		p.parens++
		p.stack << 'parens'
		p.spm_push_text('paren', value)
		return
	}
	if p.extglobs.len > 0 && p.parens == p.extglobs[p.extglobs.len - 1].parens + 1 {
		extglob := p.extglobs.pop()
		p.spm_close_extglob(extglob)
		return
	}
	p.spm_push_output('paren', value, if p.parens != 0 { ')' } else { r'\)' })
	p.spm_close('parens')
}

fn (mut p SpmParser) spm_open_bracket() {
	if p.spm_remaining().any(it == `]`) {
		p.brackets++
		p.stack << 'brackets'
		p.spm_push_text('bracket', '[')
	} else {
		p.spm_push_text('bracket', r'\[')
	}
}

fn (mut p SpmParser) spm_close_bracket() {
	if p.brackets == 0 || (p.prev.kind == 'bracket' && p.prev.value.len == 1) {
		p.spm_push_output('text', ']', r'\]')
		return
	}
	p.spm_close('brackets')
	inner := p.prev.value#[1..]
	// A negated class does not match a slash either.
	is_negated := !p.prev.is_posix && inner.starts_with('^') && !inner.contains('/')
	p.spm_extend(if is_negated { '/]' } else { ']' })
	if inner.runes().any(spm_is_special(it)) {
		return
	}
	// The class, or the text of the brackets.
	p.output = spm_cut(p.output, p.prev.value.len)
	p.prev.value = '(?:' + spm_escape(p.prev.value) + '|' + p.prev.value + ')'
	p.output += p.prev.value
}

fn (mut p SpmParser) spm_open_brace() {
	p.braces++
	p.stack << 'braces'
	p.spm_push(SpmToken{
		kind:         'brace'
		value:        '{'
		output:       '('
		has_output:   true
		output_index: p.output.len
		tokens_index: p.tokens.len
	})
	p.open_braces << p.prev
}

fn (mut p SpmParser) spm_close_brace() {
	if p.open_braces.len == 0 {
		p.spm_push_output('text', '}', '}')
		return
	}
	mut brace := p.open_braces[p.open_braces.len - 1]
	mut value := '}'
	mut output := ')'
	if brace.has_dots {
		mut ends := []string{}
		for p.tokens.len > 0 {
			token := p.tokens[p.tokens.len - 1]
			p.tokens.delete_last()
			if token.kind == 'brace' {
				break
			}
			if token.kind != 'dots' {
				ends << token.value
			}
		}
		output = spm_expand_range(ends)
		p.is_backtrack = true
	} else if !brace.has_comma {
		// Braces without a comma are text.
		mut text := p.output#[..brace.output_index]
		brace.value = r'\{'
		brace.output = r'\{'
		value = r'\}'
		output = r'\}'
		for token in p.tokens#[brace.tokens_index..] {
			written := if token.output != '' { token.output } else { token.value }
			text += written
		}
		p.output = text
	}
	p.spm_push_output('brace', value, output)
	p.spm_close('braces')
	p.open_braces.delete_last()
}

// spm_expand_range ports expandRange: `{a..c}` is a class, or its text when that is not valid.
fn spm_expand_range(ends []string) string {
	sorted := ends.sorted()
	class := '[' + sorted.join('-') + ']'
	jsregexp.js_regex_new(class, '') or { return sorted.map(spm_escape(it)).join('..') }
	return class
}

fn (mut p SpmParser) spm_comma() {
	if p.open_braces.len > 0 && p.stack.len > 0 && p.stack[p.stack.len - 1] == 'braces' {
		mut brace := p.open_braces[p.open_braces.len - 1]
		brace.has_comma = true
		p.spm_push_output('comma', ',', '|')
	} else {
		p.spm_push_output('comma', ',', ',')
	}
}

fn (mut p SpmParser) spm_slash() {
	if p.prev.kind == 'dot' && p.index == p.start + 1 {
		// A `./` the glob starts with, after a `!`.
		p.start = p.index + 1
		p.output = ''
		p.tokens.delete_last()
		p.prev = p.tokens[0]
		return
	}
	p.spm_push_output('slash', '/', r'\/')
}

fn (mut p SpmParser) spm_dot() {
	if p.braces > 0 && p.prev.kind == 'dot' {
		p.prev.kind = 'dots'
		p.prev.output += '.'
		p.prev.value += '.'
		mut brace := p.open_braces[p.open_braces.len - 1]
		brace.has_dots = true
		return
	}
	is_text := p.braces + p.parens == 0 && p.prev.kind !in ['bos', 'slash']
	p.spm_push_output(if is_text { 'text' } else { 'dot' }, '.', r'\.')
}

// spm_opens_extglob: a `(` follows, and it is not that of a group of a regular expression.
fn (p &SpmParser) spm_opens_extglob() bool {
	return p.spm_peek(1) == `(` && p.spm_peek(2) != `?`
}

fn (mut p SpmParser) spm_question_mark() {
	if p.prev.value != '(' && p.spm_opens_extglob() {
		p.spm_open_extglob('qmark', '?')
		return
	}
	if p.prev.kind == 'paren' {
		next := p.spm_peek(1)
		is_literal := (p.prev.value == '(' && next !in [`!`, `=`, `<`, `:`])
			|| (next == `<` && !spm_has_group_name(p.spm_remaining()))
		p.spm_push_output('text', '?', if is_literal { r'\?' } else { '?' })
		return
	}
	is_start := p.prev.kind in ['slash', 'bos']
	p.spm_push_output('qmark', '?', if is_start { spm_qmark_no_dot } else { spm_qmark })
}

// spm_has_group_name is `/<([!=]|\w+>)/`.
fn spm_has_group_name(text []rune) bool {
	for i, r in text {
		if r != `<` || i + 1 == text.len {
			continue
		}
		mut end := i + 1
		for end < text.len && spm_is_word(text[end]) {
			end++
		}
		if text[i + 1] in [`!`, `=`] || (end > i + 1 && end < text.len && text[end] == `>`) {
			return true
		}
	}
	return false
}

fn (mut p SpmParser) spm_exclamation() {
	if p.spm_peek(1) == `(` && (p.spm_peek(2) != `?`
		|| p.spm_peek(3) !in [`!`, `=`, `<`, `:`]) {
		p.spm_open_extglob('negate', '!')
		return
	}
	if p.index != 0 {
		p.spm_text('!')
		return
	}
	mut count := 1
	for p.spm_peek(1) == `!` && (p.spm_peek(2) != `(` || p.spm_peek(3) == `?`) {
		p.index++
		p.start++
		count++
	}
	if count % 2 != 0 {
		p.negated = true
		p.start++
	}
}

fn (mut p SpmParser) spm_plus() {
	if p.spm_opens_extglob() {
		p.spm_open_extglob('plus', '+')
	} else if p.prev.value == '(' {
		p.spm_push_output('plus', '+', r'\+')
	} else if p.prev.kind in ['bracket', 'paren', 'brace'] || p.parens > 0 {
		p.spm_push_text('plus', '+')
	} else {
		p.spm_push_text('plus', r'\+')
	}
}

fn (mut p SpmParser) spm_at() {
	if p.spm_opens_extglob() {
		p.spm_push_output('at', '@', '')
	} else {
		p.spm_push_text('text', '@')
	}
}

fn (mut p SpmParser) spm_text(character string) {
	mut value := if character in ['$', '^'] { '\\' + character } else { character }
	// REGEX_NON_SPECIAL_CHARS
	for r in p.spm_remaining() {
		if r in [`@`, `!`, `[`, `]`, `.`, `,`, `$`, `*`, `+`, `?`, `^`, `{`, `}`, `(`, `)`, `|`,
			`\\`, `/`] {
			break
		}
		value += r.str()
		p.index++
	}
	p.spm_push_text('text', value)
}

fn (mut p SpmParser) spm_asterisk() {
	next := p.spm_peek(1)
	if next == `(` && p.index + 2 < p.input.len && p.spm_peek(2) != `?` {
		p.spm_open_extglob('star', '*')
		return
	}
	if p.prev.kind == 'star' {
		return
	}
	if p.index == p.start || p.prev.kind in ['slash', 'dot'] {
		mut before := if p.prev.kind == 'dot' { spm_no_dot_slash } else { spm_no_dot }
		if next != `*` {
			before += spm_one_char
		}
		p.output += before
		p.prev.output += before
		p.prev.has_output = true
	}
	p.spm_push_output('star', '*', spm_star)
}
