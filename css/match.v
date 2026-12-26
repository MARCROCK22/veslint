module css

import jsregexp

// The matcher of css-tree (lib/lexer/match.js): it walks the graph of a definition over the tokens of
// a value and goes back on a mismatch, with the same order, the same quirks and the same limit of
// steps.

const match_iteration_limit = 150000

enum StepKind as u8 {
	token
	open
	close
}

// MatchStep is an item of the match: a token, or the start or the end of a type or a property.
struct MatchStep {
	kind  StepKind
	token int // the last token of the match when the step is `open` or `close`; -1 is none
	def   &Def = unsafe { nil }
	prev  int
}

struct SyntaxFrame {
	def   &Def = unsafe { nil }
	range &Def = unsafe { nil } // the type whose range applies
	prev  int
}

struct ThenFrame {
	next   int
	step   int
	syntax int
	prev   int
}

struct ElseFrame {
	next   int
	step   int
	syntax int
	then   int
	index  int
	prev   int
}

// OnceState is a MatchOnceBuffer or an AddMatchOnce: a state of `match_once` on the way. Its index
// changes while the alternatives that point to it wait.
struct OnceState {
	node int
	add  bool
	mask int
mut:
	index int
}

// The states that are not in the graph are the negative ones: -1 is the first of `once`.
struct Matcher {
mut:
	lexer   &Lexer = unsafe { nil }
	tokens  []Token
	index   int
	longest int
	steps   []MatchStep
	frames  []SyntaxFrame
	thens   []ThenFrame
	elses   []ElseFrame
	once    []OnceState
	// The heads of the lists, -1 for null.
	step   int
	syntax int
	then   int
	other  int
	// syntaxStash: null, a frame, or false
	stash         ElseFrame
	has_stash     bool
	stash_enabled bool
}

enum MatchEnd {
	matched
	mismatched
	limit
}

fn (mut m Matcher) advance() {
	m.index++
	for m.index < m.tokens.len && m.tokens[m.index].typ in [.white_space, .comment] {
		m.index++
	}
}

fn (mut m Matcher) take(def &Def) {
	m.steps << MatchStep{
		kind:  .token
		token: m.index
		def:   unsafe { def }
		prev:  m.step
	}
	m.step = m.steps.len - 1
	m.advance()
	m.has_stash = false
	m.stash_enabled = true
	if m.index > m.longest {
		m.longest = m.index
	}
}

@[inline]
fn (m &Matcher) last_token() int {
	return if m.step == -1 { -1 } else { m.steps[m.step].token }
}

fn (mut m Matcher) open(def &Def) {
	mut range := &Def(unsafe { nil })
	if def.has_range {
		range = unsafe { def }
	} else if m.syntax != -1 {
		range = m.frames[m.syntax].range
	}
	m.frames << SyntaxFrame{
		def:   unsafe { def }
		range: range
		prev:  m.syntax
	}
	m.syntax = m.frames.len - 1
	m.steps << MatchStep{
		kind:  .open
		token: m.last_token()
		def:   unsafe { def }
		prev:  m.step
	}
	m.step = m.steps.len - 1
}

fn (mut m Matcher) close() {
	frame := m.frames[m.syntax]
	if m.step != -1 && m.steps[m.step].kind == .open {
		m.step = m.steps[m.step].prev
	} else {
		m.steps << MatchStep{
			kind:  .close
			token: m.last_token()
			def:   frame.def
			prev:  m.step
		}
		m.step = m.steps.len - 1
	}
	m.syntax = frame.prev
}

fn (mut m Matcher) push_then(next int) {
	m.thens << ThenFrame{
		next:   next
		step:   m.step
		syntax: m.syntax
		prev:   m.then
	}
	m.then = m.thens.len - 1
}

@[inline]
fn (m &Matcher) snapshot(next int) ElseFrame {
	return ElseFrame{
		next:   next
		step:   m.step
		syntax: m.syntax
		then:   m.then
		index:  m.index
		prev:   m.other
	}
}

fn (mut m Matcher) push_else(next int) {
	m.elses << m.snapshot(next)
	m.other = m.elses.len - 1
}

fn (mut m Matcher) push_once(node int, add bool, mask int) int {
	m.once << OnceState{
		node: node
		add:  add
		mask: mask
	}
	return -m.once.len
}

// context_start: a comma cannot come after the token.
fn (m &Matcher) context_start(token int) bool {
	if token == -1 {
		return true
	}
	t := m.tokens[token]
	return t.typ in [.comma, .function, .left_paren, .left_square, .left_curly]
		|| (t.typ == .delim && t.value != '?')
}

// context_end: a comma cannot come before the token.
fn (t Token) context_end() bool {
	return t.typ in [.eof, .right_paren, .right_square, .right_curly]
		|| (t.typ == .delim && t.value == '/')
}

// equals_lowered: the text is `reference`, which is in lower case, in any case.
fn equals_lowered(text string, reference string) bool {
	return text.len == reference.len && cmp_str(text, 0, text.len, reference)
}

// in_lower_case is the text in lower case: itself when it is, as almost every text of a style sheet.
pub fn in_lower_case(text string) string {
	for c in text {
		if (c >= `A` && c <= `Z`) || c >= 0x80 {
			return jsregexp.lower_case(text)
		}
	}
	return text
}

// without_hack is a text without what follows the first `\0` or `\9`.
fn without_hack(text string) string {
	for i := 0; i + 1 < text.len; i++ {
		if text[i] == `\\` && text[i + 1] in [`0`, `9`] && !text[i..].contains_any('\n\r')
			&& !text[i..].contains('\u2028') && !text[i..].contains('\u2029') {
			return text[..i]
		}
	}
	return text
}

fn (mut m Matcher) reset(tokens []Token) {
	m.tokens = tokens
	m.index = -1
	m.longest = 0
	m.steps.clear()
	m.frames.clear()
	m.thens.clear()
	m.elses.clear()
	m.once.clear()
	m.step = -1
	m.syntax = -1
	m.then = -1
	m.other = -1
	m.has_stash = false
	m.stash_enabled = true
	m.advance()
}

// match_tokens walks the graph from a node.
fn (mut m Matcher) match_tokens(tokens []Token, start int) !MatchEnd {
	m.reset(tokens)
	mut lexer := m.lexer
	mut state := start
	for _ in 1 .. match_iteration_limit {
		if state < 0 {
			state = m.once_state(state)
			continue
		}
		node := lexer.graph[state]
		match node.kind {
			.match_ {
				if m.then == -1 {
					if m.index < m.tokens.len && (m.index != m.tokens.len - 1
						|| m.tokens[m.index].value !in ['\\0', '\\9']) {
						state = graph_mismatch
						continue
					}
					for m.syntax != -1 {
						m.close()
					}
					return .matched
				}
				frame := m.thens[m.then]
				state = frame.next
				if state == graph_disallow_empty {
					if frame.step == m.step {
						state = graph_mismatch
						continue
					}
					state = graph_match
				}
				for frame.syntax != m.syntax {
					m.close()
				}
				m.then = frame.prev
			}
			.mismatch {
				if m.has_stash {
					if m.other == -1 || m.index > m.elses[m.other].index {
						m.elses << m.stash
						m.other = m.elses.len - 1
						m.has_stash = false
						m.stash_enabled = false
					}
				} else if m.other == -1 {
					return .mismatched
				}
				frame := m.elses[m.other]
				state = frame.next
				m.then = frame.then
				m.syntax = frame.syntax
				m.step = frame.step
				m.index = frame.index
				m.other = frame.prev
			}
			.disallow_empty {
				return error('A CSS syntax definition css-tree cannot match')
			}
			.root {
				state = node.test
			}
			.if_ {
				if node.otherwise != graph_mismatch {
					m.push_else(node.otherwise)
				}
				if node.then != graph_match {
					m.push_then(node.then)
				}
				state = node.test
			}
			.match_once {
				state = m.push_once(state, false, 0)
			}
			.enum_ {
				state = graph_mismatch
				if m.index < m.tokens.len {
					name := without_hack(in_lower_case(m.tokens[m.index].value))
					state = node.names[name] or { graph_mismatch }
				}
			}
			.generic {
				range := if m.syntax == -1 {
					&Def(unsafe { nil })
				} else {
					m.frames[m.syntax].range
				}
				last := m.index + m.generic(node, range)
				if last > m.index {
					for m.index < last {
						m.take(unsafe { nil })
					}
					state = graph_match
				} else {
					state = graph_mismatch
				}
			}
			.type_, .property {
				next := if node.target != -1 { node.target } else { lexer.reference(state)! }
				if m.stash_enabled && node.kind == .type_ && m.index < m.tokens.len {
					token := m.tokens[m.index]
					if (node.name == 'custom-ident' && token.typ == .ident)
						|| (node.name == 'length' && token.value == '0') {
						if !m.has_stash {
							m.stash = m.snapshot(state)
							m.has_stash = true
						}
						state = graph_mismatch
						continue
					}
				}
				m.open(node.def)
				state = next
			}
			.keyword {
				if m.index < m.tokens.len
					&& equals_lowered(without_hack(m.tokens[m.index].value), node.name) {
					m.take(node.def)
					state = graph_match
				} else {
					state = graph_mismatch
				}
			}
			.at_keyword {
				if m.index < m.tokens.len && equals_lowered(m.tokens[m.index].value, node.name) {
					m.take(node.def)
					state = graph_match
				} else {
					state = graph_mismatch
				}
			}
			.token {
				if m.index < m.tokens.len && m.tokens[m.index].value == node.name {
					m.take(node.def)
					state = graph_match
				} else {
					state = graph_mismatch
				}
			}
			.comma {
				after_start := m.context_start(m.last_token())
				if m.index < m.tokens.len && m.tokens[m.index].typ == .comma {
					if after_start {
						state = graph_mismatch
					} else {
						m.take(node.def)
						state = if m.at(0).context_end() { graph_mismatch } else { graph_match }
					}
				} else {
					state = if after_start || m.at(0).context_end() {
						graph_match
					} else {
						graph_mismatch
					}
				}
			}
			.string_ {
				mut text := ''
				mut last := m.index
				for last < m.tokens.len && text.len < node.name.len {
					text += m.tokens[last].value
					last++
				}
				if equals_lowered(text, node.name) {
					for m.index < last {
						m.take(node.def)
					}
					state = graph_match
				} else {
					state = graph_mismatch
				}
			}
		}
	}
	return .limit
}

// once_state is a step of `a && b && …` or `a || b || …` with more than five terms.
fn (mut m Matcher) once_state(state int) int {
	i := -state - 1
	current := m.once[i]
	if current.add {
		return m.push_once(current.node, false, current.mask)
	}
	node := m.lexer.graph[current.node]
	count := node.terms.len
	if current.index == count {
		return if current.mask == 0 || node.all { graph_mismatch } else { graph_match }
	}
	if current.mask == (1 << count) - 1 {
		return graph_match
	}
	mut index := current.index
	for index < count {
		flag := 1 << index
		if current.mask & flag == 0 {
			m.push_else(state)
			m.push_then(m.push_once(current.node, true, current.mask | flag))
			m.once[i].index = index + 1
			return node.terms[index]
		}
		index++
	}
	m.once[i].index = index
	return state
}

// has_property: the first token of a node is, in the match, of a property.
fn (m &Matcher) has_property(node &Node, name string) bool {
	mut order := []int{}
	mut step := m.step
	for step != -1 {
		order << step
		step = m.steps[step].prev
	}
	mut open := []&Def{}
	for i := order.len - 1; i >= 0; i-- {
		item := m.steps[order[i]]
		match item.kind {
			.open {
				open << item.def
			}
			.close {
				open.pop()
			}
			.token {
				if same_node(m.tokens[item.token].node, node) {
					return open.any(it.kind == .property && it.name == name)
				}
			}
		}
	}
	return false
}
