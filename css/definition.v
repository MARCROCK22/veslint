module css

import strings

// The syntax of definitions (`<length [0,∞]>{1,2} | auto`): css-tree's lib/definition-syntax.

enum DefKind as u8 {
	group
	multiplier
	boolean
	type_
	property
	keyword
	at_keyword
	function
	string_
	token
	comma
	combinator
	spaces
}

enum Combinator as u8 {
	space
	and
	or
	bar
}

const def_combinators = [' ', '&&', '||', '|']!

// Bound is an end of a range: nothing (infinity), a number, or a number with a unit, which is not
// checked.
struct Bound {
	set    bool
	number int
	unit   string
}

fn (b Bound) str() string {
	return '${b.number}${b.unit}'
}

// Def is a node of a definition.
@[heap]
struct Def {
mut:
	kind DefKind
	name string // the name of a type, a property, a keyword…; the text of a token or a string
	// group: its terms, their combinator, `[…]!` and whether the brackets were written.
	// multiplier and boolean: the term
	terms          []&Def
	combinator     Combinator
	disallow_empty bool
	explicit       bool
	// multiplier: `max` 0 is no end
	comma bool
	min   int
	max   int
	// type: its range
	has_range bool
	low       Bound
	high      Bound
}

struct DefScanner {
	text string
mut:
	pos int
}

@[inline]
fn is_def_name(c u8) bool {
	return is_digit(c) || (c >= `a` && c <= `z`) || (c >= `A` && c <= `Z`) || c == `-`
}

fn (s &DefScanner) error(message string) IError {
	return error('${message} in the CSS syntax definition `${s.text}`')
}

@[inline]
fn (s &DefScanner) char() u8 {
	return char_at(s.text, s.pos)
}

fn (mut s DefScanner) skip_spaces() {
	s.pos = white_space_end(s.text, s.pos)
}

fn (mut s DefScanner) eat(code u8) ! {
	if s.char() != code {
		return s.error('Expect `${code.ascii_str()}`')
	}
	s.pos++
}

fn (mut s DefScanner) word() !string {
	start := s.pos
	for s.pos < s.text.len && is_def_name(s.text[s.pos]) {
		s.pos++
	}
	if s.pos == start {
		return s.error('Expect a keyword')
	}
	return s.text[start..s.pos]
}

fn (mut s DefScanner) number() !int {
	start := s.pos
	for s.pos < s.text.len && is_digit(s.text[s.pos]) {
		s.pos++
	}
	if s.pos == start {
		return s.error('Expect a number')
	}
	return s.text[start..s.pos].int()
}

const def_infinity = '∞'

fn (mut s DefScanner) infinity() bool {
	if s.pos + def_infinity.len <= s.text.len
		&& s.text[s.pos..s.pos + def_infinity.len] == def_infinity {
		s.pos += def_infinity.len
		return true
	}
	return false
}

fn (mut s DefScanner) bound() !Bound {
	mut sign := 1
	if s.char() == `-` {
		s.pos++
		sign = -1
	}
	if s.infinity() {
		return Bound{}
	}
	number := sign * s.number()!
	return Bound{
		set:    true
		number: number
		unit:   if is_def_name(s.char()) { s.word()! } else { '' }
	}
}

fn (mut s DefScanner) multiplier_range() !(int, int) {
	s.eat(`{`)!
	s.skip_spaces()
	min := s.number()!
	mut max := min
	s.skip_spaces()
	if s.char() == `,` {
		s.pos++
		s.skip_spaces()
		max = 0
		if s.char() != `}` {
			max = s.number()!
			s.skip_spaces()
		}
	}
	s.eat(`}`)!
	return min, max
}

fn (mut s DefScanner) maybe_multiplied(node &Def) !&Def {
	mut min := 0
	mut max := 0
	mut comma := false
	match s.char() {
		`*` {
			s.pos++
		}
		`+` {
			s.pos++
			min = 1
		}
		`?` {
			s.pos++
			max = 1
		}
		`#` {
			s.pos++
			comma = true
			if s.char() == `{` {
				min, max = s.multiplier_range()!
			} else if s.char() == `?` {
				s.pos++
			} else {
				min = 1
			}
		}
		`{` {
			min, max = s.multiplier_range()!
		}
		else {
			return node
		}
	}
	multiplier := &Def{
		kind:  .multiplier
		terms: [node]
		comma: comma
		min:   min
		max:   max
	}
	previous := s.text[s.pos - 1]
	if (s.char() == `#` && previous == `+`) || (s.char() == `?` && previous == `}`) {
		return s.maybe_multiplied(multiplier)!
	}
	return multiplier
}

fn (mut s DefScanner) token() !Maybe_ {
	if s.pos >= s.text.len {
		return Maybe_{}
	}
	size := utf8_size(s.text[s.pos])
	start := s.pos
	s.pos = if start + size > s.text.len { s.text.len } else { start + size }
	return Maybe_{s.maybe_multiplied(&Def{
		kind: .token
		name: s.text[start..s.pos]
	})!}
}

// Maybe_ is a node of a definition, or null.
struct Maybe_ {
	def &Def = unsafe { nil }
}

fn (mut s DefScanner) type_() !&Def {
	s.eat(`<`)!
	mut name := s.word()!
	if name == 'boolean-expr' {
		s.eat(`[`)!
		group := s.implicit_group(`]`)!
		s.eat(`]`)!
		s.eat(`>`)!
		return s.maybe_multiplied(&Def{
			kind:  .boolean
			terms: [if group.terms.len == 1 { group.terms[0] } else { group }]
		})!
	}
	if s.char() == `(` && char_at(s.text, s.pos + 1) == `)` {
		s.pos += 2
		name += '()'
	}
	mut node := &Def{
		kind: .type_
		name: name
	}
	if char_at(s.text, white_space_end(s.text, s.pos)) == `[` {
		s.skip_spaces()
		s.pos++
		node.has_range = true
		node.low = s.bound()!
		s.skip_spaces()
		s.eat(`,`)!
		s.skip_spaces()
		node.high = s.bound()!
		s.eat(`]`)!
	}
	s.eat(`>`)!
	return s.maybe_multiplied(node)!
}

fn (mut s DefScanner) property() !&Def {
	s.eat(`<`)!
	s.eat(`'`)!
	name := s.word()!
	s.eat(`'`)!
	s.eat(`>`)!
	return s.maybe_multiplied(&Def{
		kind: .property
		name: name
	})!
}

// peek reads the next node, or null where a group ends.
fn (mut s DefScanner) peek() !Maybe_ {
	c := s.char()
	next := char_at(s.text, s.pos + 1)
	match c {
		`]`, `*`, `+`, `?`, `#`, `!` {
			return Maybe_{}
		}
		`[` {
			s.pos++
			mut group := s.implicit_group(`]`)!
			s.eat(`]`)!
			group.explicit = true
			if s.char() == `!` {
				s.pos++
				group.disallow_empty = true
			}
			return Maybe_{s.maybe_multiplied(group)!}
		}
		`<` {
			return Maybe_{if next == `'` { s.property()! } else { s.type_()! }}
		}
		`|` {
			double := next == `|`
			s.pos += if double { 2 } else { 1 }
			return Maybe_{&Def{
				kind:       .combinator
				combinator: if double { Combinator.or } else { Combinator.bar }
			}}
		}
		`&` {
			s.pos++
			s.eat(`&`)!
			return Maybe_{&Def{
				kind:       .combinator
				combinator: .and
			}}
		}
		`,` {
			s.pos++
			return Maybe_{&Def{
				kind: .comma
			}}
		}
		`'` {
			end := s.text.index_after_("'", s.pos + 1)
			if end == -1 {
				return s.error('Expect an apostrophe')
			}
			start := s.pos
			s.pos = end + 1
			return Maybe_{s.maybe_multiplied(&Def{
				kind: .string_
				name: s.text[start..end + 1]
			})!}
		}
		` `, `\t`, `\n`, `\r`, 0x0C {
			s.skip_spaces()
			return Maybe_{&Def{
				kind: .spaces
			}}
		}
		`@` {
			if is_def_name(next) {
				s.pos++
				return Maybe_{&Def{
					kind: .at_keyword
					name: s.word()!
				}}
			}
			return s.token()!
		}
		`{` {
			if is_digit(next) {
				return Maybe_{}
			}
			return s.token()!
		}
		else {
			if !is_def_name(c) {
				return s.token()!
			}
			name := s.word()!
			if s.char() == `(` {
				s.pos++
				return Maybe_{&Def{
					kind: .function
					name: name
				}}
			}
			return Maybe_{s.maybe_multiplied(&Def{
				kind: .keyword
				name: name
			})!}
		}
	}
}

// implicit_group reads terms up to `stop` (0: the end of the text).
fn (mut s DefScanner) implicit_group(stop u8) !&Def {
	mut used := [false, false, false, false]!
	mut terms := []&Def{}
	mut previous := &Def(unsafe { nil })
	mut previous_pos := s.pos
	mut after_function := false
	space := &Def{
		kind:       .combinator
		combinator: .space
	}
	for stop == 0 || s.char() != stop {
		mut token := unsafe { &Def(nil) }
		if after_function {
			group := s.implicit_group(`)`)!
			if group.terms.len == 0 {
				after_function = false
				continue
			}
			token = group
			if group.combinator == .space {
				for term in group.terms[..group.terms.len - 1] {
					used[int(Combinator.space)] = true
					terms << space
					terms << term
				}
				token = group.terms[group.terms.len - 1]
			}
		} else {
			token = s.peek()!.def
			if token == unsafe { nil } {
				break
			}
			if token.kind == .spaces {
				continue
			}
		}
		if token.kind == .combinator {
			if previous == unsafe { nil } || previous.kind == .combinator {
				return s.error('Unexpected combinator')
			}
			used[int(token.combinator)] = true
		} else if previous != unsafe { nil } && previous.kind != .combinator {
			used[int(Combinator.space)] = true
			terms << space
		}
		terms << token
		previous = token
		previous_pos = s.pos
		after_function = token.kind == .function
	}
	if previous != unsafe { nil } && previous.kind == .combinator {
		return s.error('Unexpected combinator')
	}
	_ = previous_pos
	mut last := Combinator.space
	mut left := 0
	for is_used in used {
		if is_used {
			left++
		}
	}
	for i, is_used in used {
		if is_used {
			left--
			last = unsafe { Combinator(i) }
			terms = regroup(terms, last, left > 0)
		}
	}
	return &Def{
		kind:       .group
		terms:      terms
		combinator: last
	}
}

// regroup makes a group of each run of terms a combinator joins; `more`: other combinators follow.
fn regroup(terms []&Def, combinator Combinator, more bool) []&Def {
	mut out := []&Def{cap: terms.len}
	mut start := 0 // where the run starts in `out`, -1 when there is none
	for term in terms {
		if term.kind != .combinator {
			out << term
			continue
		}
		if term.combinator == combinator {
			if start == -1 {
				start = out.len - 1
			}
			continue
		}
		if start != -1 && out.len - start > 1 {
			group := &Def{
				kind:       .group
				terms:      out[start..].clone()
				combinator: combinator
			}
			out.trim(start)
			out << group
		}
		start = -1
		out << term
	}
	if start != -1 && more {
		group := &Def{
			kind:       .group
			terms:      out[start..].clone()
			combinator: combinator
		}
		out.trim(start)
		out << group
	}
	return out
}

fn parse_definition(text string) !&Def {
	mut s := DefScanner{
		text: text
	}
	group := s.implicit_group(0)!
	if s.pos != text.len {
		return s.error('Unexpected input')
	}
	if group.terms.len == 1 && group.terms[0].kind == .group {
		return group.terms[0]
	}
	return group
}

// text is the definition as `definitionSyntax.generate` writes it.
fn (d &Def) text() string {
	mut b := strings.new_builder(64)
	d.write(mut b)
	return b.str()
}

fn (d &Def) write(mut b strings.Builder) {
	match d.kind {
		.group {
			if d.explicit {
				b.write_string(if d.terms.len > 0 && d.terms[0].kind == .comma { '[' } else { '[ ' })
			}
			for i, term in d.terms {
				if i > 0 {
					if d.combinator != .space {
						b.write_u8(` `)
						b.write_string(def_combinators[int(d.combinator)])
					}
					b.write_u8(` `)
				}
				term.write(mut b)
			}
			if d.explicit {
				b.write_string(' ]')
			}
			if d.disallow_empty {
				b.write_u8(`!`)
			}
		}
		.multiplier {
			d.terms[0].write(mut b)
			b.write_string(d.multiplier_text())
		}
		.boolean {
			b.write_string('<boolean-expr[')
			d.terms[0].write(mut b)
			b.write_string(']>')
		}
		.type_ {
			b.write_u8(`<`)
			b.write_string(d.name)
			if d.has_range {
				b.write_string(' [')
				b.write_string(if d.low.set { d.low.str() } else { '-' + def_infinity })
				b.write_u8(`,`)
				b.write_string(if d.high.set { d.high.str() } else { def_infinity })
				b.write_u8(`]`)
			}
			b.write_u8(`>`)
		}
		.property {
			b.write_string("<'")
			b.write_string(d.name)
			b.write_string("'>")
		}
		.at_keyword {
			b.write_u8(`@`)
			b.write_string(d.name)
		}
		.function {
			b.write_string(d.name)
			b.write_u8(`(`)
		}
		.comma {
			b.write_u8(`,`)
		}
		.keyword, .string_, .token, .combinator, .spaces {
			b.write_string(d.name)
		}
	}
}

fn (d &Def) multiplier_text() string {
	hash := if d.comma { '#' } else { '' }
	if d.min == 0 && d.max == 0 {
		return if d.comma { '#?' } else { '*' }
	}
	if d.min == 0 && d.max == 1 {
		return '?'
	}
	if d.min == 1 && d.max == 0 {
		return if d.comma { '#' } else { '+' }
	}
	if d.min == 1 && d.max == 1 {
		return ''
	}
	if d.min == d.max {
		return '${hash}{${d.min}}'
	}
	max := if d.max != 0 { d.max.str() } else { '' }
	return '${hash}{${d.min},${max}}'
}
