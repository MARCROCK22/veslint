module vue

// A port of character-parser 2.2.0, which pug-lexer 5.0.1 finds the ends of its expressions with:
// the brackets, strings, comments and regular expressions of JavaScript code read a character at a
// time. The code is UTF-8: a character beyond ASCII is none of those it looks for, so its bytes go
// one by one.

// What PugState.stack has besides the closing bracket of each open one.
const pug_line_comment = u8(`L`)
const pug_block_comment = u8(`B`)
const pug_regexp = u8(`R`)

// The errors of character-parser (their `code`, the `reason` of a PugCharacterError).
const pug_end_of_string = 'CHARACTER_PARSER:END_OF_STRING_REACHED'
const pug_mismatched_bracket = 'CHARACTER_PARSER:MISMATCHED_BRACKET'

// PugCharacterError is an error of character-parser; `index` is the byte it is at.
struct PugCharacterError {
	Error
	reason string
	text   string
	index  int
}

fn (e PugCharacterError) msg() string {
	return e.text
}

struct PugState {
mut:
	stack        []u8
	regexp_start bool
	escaped      bool
	has_dollar   bool
	// history is the code read outside comments (character-parser has it backwards).
	history   []u8
	last_char u8
}

fn (s &PugState) current() u8 {
	return if s.stack.len > 0 { s.stack.last() } else { u8(0) }
}

fn (s &PugState) is_nesting() bool {
	return s.stack.len > 0
}

fn (s &PugState) is_string() bool {
	return s.current() in [`'`, `"`, `\``]
}

fn (s &PugState) is_comment() bool {
	return s.current() in [pug_line_comment, pug_block_comment]
}

fn pug_closing_bracket(c u8) u8 {
	return match c {
		`(` { `)` }
		`{` { `}` }
		`[` { `]` }
		else { u8(0) }
	}
}

// parse_char is parseChar.
fn (mut s PugState) parse_char(c u8) ! {
	was_comment := s.is_comment()
	last := if s.history.len > 0 { s.history.last() } else { u8(0) }
	if s.regexp_start {
		if c == `/` || c == `*` {
			s.stack.pop()
		}
		s.regexp_start = false
	}
	match s.current() {
		pug_line_comment {
			if c == `\n` {
				s.stack.pop()
			}
		}
		pug_block_comment {
			if s.last_char == `*` && c == `/` {
				s.stack.pop()
			}
		}
		`'`, `"`, pug_regexp {
			end := if s.current() == pug_regexp { u8(`/`) } else { s.current() }
			if c == end && !s.escaped {
				s.stack.pop()
			} else {
				s.escaped = c == `\\` && !s.escaped
			}
		}
		`\`` {
			if c == `\`` && !s.escaped {
				s.stack.pop()
				s.has_dollar = false
			} else if c == `\\` && !s.escaped {
				s.escaped = true
				s.has_dollar = false
			} else if c == `$` && !s.escaped {
				s.has_dollar = true
			} else if c == `{` && s.has_dollar {
				s.stack << `}`
			} else {
				s.escaped = false
				s.has_dollar = false
			}
		}
		else {
			closing := pug_closing_bracket(c)
			if closing != 0 {
				s.stack << closing
			} else if c in [`)`, `}`, `]`] {
				if s.current() != c {
					return PugCharacterError{
						reason: pug_mismatched_bracket
						text:   'Mismatched Bracket: ${c.ascii_str()}'
					}
				}
				s.stack.pop()
			} else if last == `/` && c in [`/`, `*`] {
				// Comments are not in the history.
				s.history.pop()
				s.stack << if c == `/` { pug_line_comment } else { pug_block_comment }
			} else if c == `/` && pug_is_regexp(s.history) {
				s.stack << pug_regexp
				// The next character tells whether it is a comment instead.
				s.regexp_start = true
			} else if c in [`'`, `"`, `\``] {
				s.stack << c
			}
		}
	}
	if !s.is_comment() && !was_comment {
		s.history << c
	}
	s.last_char = c
}

// pug_parse is parse: the state after the code.
fn pug_parse(src string) !PugState {
	mut state := PugState{}
	for i in 0 .. src.len {
		state.parse_char(src[i]) or { return pug_at(err, i) }
	}
	return state
}

fn pug_at(err IError, index int) IError {
	if err is PugCharacterError {
		return PugCharacterError{
			reason: err.reason
			text:   err.text
			index:  index
		}
	}
	return err
}

// pug_parse_until is parseUntil: where the delimiter is outside brackets, strings and comments,
// from `start` on.
fn pug_parse_until(src string, delimiter u8, start int) !int {
	mut state := PugState{}
	for i in start .. src.len {
		if !state.is_nesting() && src[i] == delimiter {
			return i
		}
		state.parse_char(src[i]) or { return pug_at(err, i) }
	}
	return PugCharacterError{
		reason: pug_end_of_string
		text:   'The end of the string was reached with no closing bracket found.'
		index:  src.len
	}
}

fn pug_is_punctuator(c u8) bool {
	return c in [`.`, `(`, `)`, `;`, `,`, `{`, `}`, `[`, `]`, `:`, `?`, `~`, `%`, `&`, `*`, `+`,
		`-`, `/`, `<`, `>`, `^`, `|`, `!`, `=`]
}

const pug_keywords = ['if', 'in', 'do', 'var', 'for', 'new', 'try', 'let', 'this', 'else', 'case',
	'void', 'with', 'enum', 'while', 'break', 'catch', 'throw', 'const', 'yield', 'class', 'super',
	'return', 'typeof', 'delete', 'switch', 'export', 'import', 'default', 'finally', 'extends',
	'function', 'continue', 'debugger', 'package', 'private', 'interface', 'instanceof', 'implements',
	'protected', 'public', 'static']

// pug_is_regexp is isRegexp: whether a `/` after that code starts a regular expression.
fn pug_is_regexp(history []u8) bool {
	mut end := history.len
	for end > 0 && history[end - 1] in [` `, `\t`, `\n`, `\r`, `\v`, `\f`] {
		end--
	}
	if end == 0 {
		return true
	}
	last := history[end - 1]
	if last == `)` {
		return false
	}
	if pug_is_punctuator(last) {
		return true
	}
	mut start := end
	for start > 0 && is_word_char(history[start - 1]) {
		start--
	}
	return start < end && history[start..end].bytestr() in pug_keywords
}
