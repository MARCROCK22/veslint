module rules

// The types of JSDoc tags, as lib/typed.js of doctrine 2.1.0 parses them: whether it can, as a type it
// cannot parse ends its reading of the comment (rules/react_doctrine.v), and what some of them are.

enum ReaDocType {
	invalid
	name // a NameExpression
	union_
	other
}

enum ReaDocToken {
	eof
	name
	text
	number
	dot_lt // `.<`
	rest   // `...`
	mark   // one of `><(){}[],:*|?!=`, in `mark`
}

struct ReaDocTypes {
	source []rune
mut:
	index  int
	token  ReaDocToken
	mark   rune   // of a `.mark`, 0 for another token
	value  string // of a `.name`
	failed bool   // the parser throws an exception
}

// rea_doc_type parses the text in the braces: the type of a parameter or property (`param`), which can
// be `...type` and `type=`, or of another tag.
fn rea_doc_type(source []rune, param bool) ReaDocType {
	mut p := ReaDocTypes{
		source: source
	}
	p.next()
	mut typ := ReaDocType.other
	if param && p.token == .rest {
		p.next()
		p.top()
	} else {
		typ = p.top()
		if param && p.mark == `=` {
			p.next()
			typ = .other
		}
	}
	return if p.failed || p.token != .eof { .invalid } else { typ }
}

fn (p &ReaDocTypes) at(offset int) rune {
	return if p.index + offset < p.source.len { p.source[p.index + offset] } else { rune(0) }
}

fn rea_is_doc_mark(r rune) bool {
	return r in [`>`, `<`, `(`, `)`, `{`, `}`, `[`, `]`, `,`, `:`, `*`, `|`, `?`, `!`, `=`]
}

// next reads a token.
fn (mut p ReaDocTypes) next() {
	p.mark = 0
	for p.index < p.source.len && rea_is_doctrine_space(p.source[p.index]) {
		p.index++
	}
	if p.failed || p.index >= p.source.len {
		p.token = .eof
		return
	}
	r := p.source[p.index]
	if r == `'` || r == `"` {
		p.token = .text
		p.scan_text(r)
	} else if rea_is_doc_mark(r) {
		p.token = .mark
		p.mark = r
		p.index++
	} else if r == `.` && p.at(1) == `<` {
		p.token = .dot_lt
		p.index += 2
	} else if r == `.` && p.at(1) == `.` && p.at(2) == `.` {
		p.token = .rest
		p.index += 3
	} else if r == `.` && !rea_is_digit(p.at(1)) {
		p.fail()
	} else if r == `.` || r == `-` || rea_is_digit(r) {
		p.token = .number
		p.scan_number()
	} else if rea_is_line_end(r) {
		p.fail()
	} else {
		p.token = .name
		p.scan_name()
	}
}

fn rea_is_digit(r rune) bool {
	return r >= `0` && r <= `9`
}

fn (mut p ReaDocTypes) fail() {
	p.failed = true
	p.token = .eof
	p.mark = 0
}

// scan_text reads a text up to its quote; what it escapes is of no interest.
fn (mut p ReaDocTypes) scan_text(quote rune) {
	p.index++
	for p.index < p.source.len {
		r := p.source[p.index]
		p.index++
		if r == quote {
			return
		}
		if r == `\\` {
			p.index++
		}
	}
	p.fail()
}

fn (mut p ReaDocTypes) scan_digits(is_digit fn (rune) bool) int {
	start := p.index
	for p.index < p.source.len && is_digit(p.source[p.index]) {
		p.index++
	}
	return p.index - start
}

fn (mut p ReaDocTypes) scan_number() {
	if p.at(0) != `.` {
		first := p.source[p.index]
		p.index++
		if first == `0` && p.at(0) in [`x`, `X`] {
			p.index++
			digits := p.scan_digits(fn (r rune) bool {
				return rea_is_digit(r) || (r >= `a` && r <= `f`) || (r >= `A` && r <= `F`)
			})
			if digits == 0 || rea_is_doctrine_name_start(p.at(0)) {
				p.fail()
			}
			return
		}
		if first == `0` && rea_is_digit(p.at(0)) {
			p.scan_digits(fn (r rune) bool {
				return r >= `0` && r <= `7`
			})
			if rea_is_digit(p.at(0)) || rea_is_doctrine_name_start(p.at(0)) {
				p.fail()
			}
			return
		}
		p.scan_digits(rea_is_digit)
	}
	if p.at(0) == `.` {
		p.index++
		p.scan_digits(rea_is_digit)
	}
	if p.at(0) in [`e`, `E`] {
		p.index++
		if p.at(0) in [`+`, `-`] {
			p.index++
		}
		if p.scan_digits(rea_is_digit) == 0 {
			p.fail()
			return
		}
	}
	if p.index < p.source.len && rea_is_doctrine_name_start(p.at(0)) {
		p.fail()
	}
}

fn (mut p ReaDocTypes) scan_name() {
	start := p.index
	p.index++
	for p.index < p.source.len && !rea_is_doc_mark(p.source[p.index])
		&& !rea_is_doctrine_space(p.source[p.index]) && !rea_is_line_end(p.source[p.index]) {
		if p.source[p.index] == `.` {
			if p.index + 1 >= p.source.len {
				// The token is ILLEGAL: nothing takes it.
				p.fail()
				return
			}
			if p.source[p.index + 1] == `<` {
				break
			}
		}
		p.index++
	}
	p.value = p.source[start..p.index].string()
}

fn (mut p ReaDocTypes) expect(mark rune) {
	if p.mark != mark {
		p.fail()
		return
	}
	p.next()
}

// top is a type, or some with `|` between them.
fn (mut p ReaDocTypes) top() ReaDocType {
	mut typ := p.expression()
	for p.mark == `|` {
		p.next()
		p.expression()
		typ = .union_
	}
	return typ
}

// expression is parseTypeExpression.
fn (mut p ReaDocTypes) expression() ReaDocType {
	if p.mark == `?` {
		p.next()
		if p.token != .eof && p.mark !in [`,`, `=`, `}`, `)`, `|`, `]`, `>`] {
			p.basic()
		}
		return .other
	}
	if p.mark == `!` {
		p.next()
		p.basic()
		return .other
	}
	typ := p.basic()
	if p.mark in [`!`, `?`] {
		p.next()
		return .other
	}
	if p.mark == `[` {
		p.next()
		p.expect(`]`)
		return .other
	}
	return typ
}

// basic is parseBasicTypeExpression.
fn (mut p ReaDocTypes) basic() ReaDocType {
	match p.token {
		.text, .number {
			p.next()
		}
		.name {
			if p.value in ['null', 'undefined', 'true', 'false'] {
				p.next()
				return .other
			}
			if p.value == 'function' {
				before := *p
				p.function()
				if !p.failed {
					return .other
				}
				p.index = before.index
				p.token = before.token
				p.mark = before.mark
				p.value = before.value
				p.failed = false
			}
			return p.type_name()
		}
		.mark {
			match p.mark {
				`*` {
					p.next()
				}
				`(` {
					p.union_type()
					return .union_
				}
				`[` {
					p.array_type()
				}
				`{` {
					p.record_type()
				}
				else {
					p.fail()
				}
			}
		}
		else {
			p.fail()
		}
	}
	return .other
}

// type_name is a name, with the types it is applied to.
fn (mut p ReaDocTypes) type_name() ReaDocType {
	if p.token != .name {
		p.fail()
		return .other
	}
	name := p.value
	p.next()
	if p.mark == `:` && name in ['module', 'external', 'event'] {
		p.next()
		if p.token != .name {
			p.fail()
			return .other
		}
		p.next()
	}
	if p.token != .dot_lt && p.mark != `<` {
		return .name
	}
	p.next()
	p.top()
	for p.mark == `,` {
		p.next()
		p.top()
	}
	p.expect(`>`)
	return .other
}

fn (mut p ReaDocTypes) union_type() {
	p.next()
	if p.mark != `)` {
		p.expression()
		for p.mark == `|` {
			p.next()
			p.expression()
		}
	}
	p.expect(`)`)
}

fn (mut p ReaDocTypes) array_type() {
	p.next()
	for !p.failed && p.mark != `]` {
		if p.token == .rest {
			p.next()
			p.expression()
			break
		}
		p.expression()
		if p.mark != `]` {
			p.expect(`,`)
		}
	}
	p.expect(`]`)
}

fn (mut p ReaDocTypes) record_type() {
	p.next()
	if p.mark == `,` {
		p.next()
	} else {
		for !p.failed && p.mark != `}` {
			if p.token !in [.name, .text, .number] {
				p.fail()
				return
			}
			p.next()
			if p.mark == `:` {
				p.next()
				p.expression()
			}
			if p.mark != `}` {
				p.expect(`,`)
			}
		}
	}
	p.expect(`}`)
}

fn (mut p ReaDocTypes) function() {
	p.next()
	p.expect(`(`)
	if p.mark != `)` {
		if p.token == .name && p.value in ['this', 'new'] {
			p.next()
			p.expect(`:`)
			p.type_name()
			if p.mark == `,` {
				p.next()
				p.parameters()
			}
		} else {
			p.parameters()
		}
	}
	p.expect(`)`)
	if p.mark == `:` {
		p.next()
		if p.token == .name && p.value == 'void' {
			p.next()
		} else {
			p.expression()
		}
	}
}

fn (mut p ReaDocTypes) parameters() {
	mut optional := false
	for !p.failed && p.mark != `)` {
		if p.token == .rest {
			p.next()
		}
		if p.expression() == .name && p.mark == `:` {
			p.next()
			p.expression()
		}
		if p.mark == `=` {
			p.next()
			optional = true
		} else if optional {
			p.fail()
		}
		if p.mark != `)` {
			p.expect(`,`)
		}
	}
}
