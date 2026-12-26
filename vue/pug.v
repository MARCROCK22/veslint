module vue

import jsregexp
import treesitter
import tsparse

// A port of vue-eslint-parser-template-tokenizer-pug 1.0.0, the template tokenizer
// `parserOptions.templateTokenizer: { pug: 'vue-eslint-parser-template-tokenizer-pug' }` gives
// vue-eslint-parser: it turns the tokens of pug-lexer (pug_lexer.v) into the start tags, end tags,
// texts and mustaches the tree builder (parser.v) takes, and the tokens and comments of the
// document. Positions are UTF-16 offsets of the file until a token is made; those the tokenizer
// gives one unit off are kept.

// pug_tokenizer is the package this ports.
pub const pug_tokenizer = 'vue-eslint-parser-template-tokenizer-pug'

const pug_void_elements = ['area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link',
	'meta', 'param', 'source', 'track', 'wbr']

const pug_token_types = {
	'tag':                     'PugTag'
	':':                       'PugBlockExpansion'
	'start-attributes':        'PugStartAttributes'
	'end-attributes':          'PugEndAttributes'
	'attribute':               'PugAttribute'
	'indent':                  'PugIndent'
	'outdent':                 'PugOutdent'
	'newline':                 'PugNewline'
	'eos':                     'PugEndOfSource'
	'id':                      'PugId'
	'class':                   'PugClass'
	'text':                    'PugText'
	'dot':                     'PugDot'
	'start-pipeless-text':     'PugStartPipelessText'
	'end-pipeless-text':       'PugEndPipelessText'
	'start-pug-interpolation': 'PugStartTagInterpolation'
	'end-pug-interpolation':   'PugEndTagInterpolation'
	'filter':                  'PugFilter'
	'code':                    'PugCode'
	'if':                      'PugIf'
	'else':                    'PugElse'
	'else-if':                 'PugElseIf'
	'case':                    'PugCase'
	'when':                    'PugWhen'
	'each':                    'PugEach'
	'while':                   'PugWhile'
	'default':                 'PugDefault'
	'include':                 'PugInclude'
	'path':                    'PugPath'
	'extends':                 'PugExtends'
	'block':                   'PugBlock'
	'interpolated-code':       'PugInterpolatedCode'
	'mixin':                   'PugMixin'
	'call':                    'PugCall'
	'comment':                 'HTMLComment'
}

// PugRange is a range of the file in UTF-16 units.
struct PugRange {
	start int
	end   int
}

// PugTag is what a level of the stack has: a start tag, or what stands for a text, a comment or a
// `#[`, which closes nothing (`inert`).
struct PugTag {
mut:
	name         string
	self_closing bool
	inert        bool
}

// PugLevel is an item of tagStack: a tag alone, a list of them (the first is the last here) or the
// guard of a pipeless text.
struct PugLevel {
mut:
	list  bool
	guard bool
	tags  []PugTag
}

@[heap]
struct PugTokenizer {
mut:
	doc  &Document  = unsafe { nil }
	tz   &Tokenizer = unsafe { nil } // the one of the file, which has the errors
	toks []PugToken
	next int
	// tokens are the document's tokens of the template.
	tokens []Token
	buffer []IToken
	stack  []PugLevel // tagStack, whose first is the last here
	// line_offsets are the offsets of the lines of the file (split at line feeds).
	line_offsets []int
}

// new_pug_tokenizer reads the tokens of a template text whose first character is at `line` and
// `column` (from 0) of the file. An error of pug-lexer leaves no token.
fn new_pug_tokenizer(mut doc Document, mut tz Tokenizer, text string, parsers &Parsers, line int, column int) !&PugTokenizer {
	mut t := &PugTokenizer{
		doc:          doc
		tz:           unsafe { &tz }
		line_offsets: [0]
	}
	for i, c in doc.src {
		if c == `\n` {
			t.line_offsets << doc.index.to_u16(i + 1)
		}
	}
	mut lexer := new_pug_lexer(text, parsers, false, line, column + 1)
	lexer.read() or {
		if err is PugError {
			tz.errors << ParseError{
				message: err.text
				code:    err.reason
				index:   doc.index.to_byte(t.offset(PugPosition{err.line, err.column}))
				line:    err.line
				column:  err.column - 1
			}
			return t
		}
		return err
	}
	t.toks = lexer.tokens
	return t
}

fn (t &PugTokenizer) offset(p PugPosition) int {
	return t.line_offsets[int_min(p.line, t.line_offsets.len) - 1] + p.column - 1
}

fn (t &PugTokenizer) range(tok PugToken) PugRange {
	return PugRange{t.offset(tok.start), t.offset(tok.end)}
}

fn (t &PugTokenizer) byte(u int) int {
	return if u < 0 { 0 } else { t.doc.index.to_byte(u) }
}

fn (t &PugTokenizer) char_at(u int) u8 {
	b := t.byte(u)
	return if u >= 0 && b < t.doc.src.len { t.doc.src[b] } else { u8(0) }
}

fn (mut t PugTokenizer) add_token(typ string, value string, start int, end int) {
	t.tokens << Token{
		typ:   typ
		value: value
		start: t.byte(start)
		end:   t.byte(end)
	}
}

fn (t &PugTokenizer) peek() string {
	return if t.next < t.toks.len { t.toks[t.next].typ } else { '' }
}

fn (mut t PugTokenizer) take() PugToken {
	t.next++
	return t.toks[t.next - 1]
}

fn (t &PugTokenizer) is_eos() bool {
	for i in t.next .. t.toks.len {
		if t.toks[i].typ == 'eos' {
			return true
		}
		if t.toks[i].typ != 'outdent' {
			return false
		}
	}
	return true
}

fn (mut t PugTokenizer) error(code string, message string, at PugToken) {
	t.tz.errors << ParseError{
		message: message
		code:    code
		index:   t.byte(t.offset(at.start))
		line:    at.start.line
		column:  at.start.column - 1
	}
}

// record is recordToken: the range of what separates the lines starts at their line breaks.
fn (mut t PugTokenizer) record(tok PugToken) PugRange {
	mut range := t.range(tok)
	mut value := tok.val
	if tok.typ in ['newline', 'indent', 'outdent', 'end-pug-interpolation', 'end-pipeless-text'] {
		mut start := range.start
		mut end := range.end
		if !t.is_eos() {
			start--
		} else if tok.typ !in ['newline', 'indent'] && t.char_at(start) == `\n` {
			end++
		}
		for t.char_at(start - 1) == `\n` {
			start--
		}
		range = PugRange{start, end}
		from, to := t.byte(int_min(start, end)), t.byte(int_max(start, end))
		value = t.doc.src[int_min(from, t.doc.src.len)..int_min(to, t.doc.src.len)]
	}
	t.add_token(pug_token_types[tok.typ] or { '' }, value, range.start, range.end)
	return range
}

// next_token is nextToken: false at the end, and at what the tokenizer does not read.
fn (mut t PugTokenizer) next_token() !(IToken, bool) {
	for t.buffer.len == 0 {
		typ := t.peek()
		match typ {
			'' {
				return IToken{}, false
			}
			'eos' {
				range := t.range(t.take())
				t.close_level(range, false)!
			}
			'id', 'class', 'tag' {
				return t.start_tag(), true
			}
			'text' {
				t.text()
			}
			'newline', 'end-pug-interpolation' {
				range := t.record(t.take())
				t.close_level(range, false)!
				// A `|` closes no tag.
				if typ == 'newline' {
					t.guard_text()
				}
				t.open_list()
			}
			'end-pipeless-text', 'outdent' {
				clear := typ == 'end-pipeless-text'
				range := t.record(t.take())
				t.close_level(range, clear)!
				// The last outdent in a row closes two levels.
				if t.peek() != 'outdent' {
					t.close_level(range, clear)!
				}
				if typ == 'outdent' {
					t.guard_text()
				}
				t.open_list()
			}
			'indent' {
				t.record(t.take())
				t.guard_text()
				t.open_list()
			}
			'start-pipeless-text' {
				t.record(t.take())
				t.stack << PugLevel{
					guard: true
				}
			}
			'start-pug-interpolation' {
				t.open_list()
				t.record(t.take())
				t.add_tag(PugTag{ inert: true })
			}
			'filter' {
				t.record(t.take())
				if t.peek() != 'start-pipeless-text' {
					t.error('INVALID_TOKEN', 'unexpected token "${t.peek()}" after filter', t.toks[t.next])
				}
				// Nothing but text: to the end of the pipeless text.
				for {
					if t.next >= t.toks.len {
						return pug_crash("Cannot read properties of null (reading 'type')")
					}
					if t.take().typ == 'end-pipeless-text' {
						break
					}
				}
				if t.peek() == 'outdent' {
					range := t.record(t.take())
					if t.peek() != 'outdent' {
						t.close_level(range, false)!
					}
				}
			}
			'comment' {
				t.comment()
				t.stack << PugLevel{
					tags: [PugTag{ inert: true }]
				}
			}
			'mixin', 'call', 'code', 'if', 'else', 'else-if', 'case', 'when', 'default', 'each',
			'while', 'include', 'path', 'extends', 'block', 'interpolated-code' {
				// What pug runs is not linted.
				t.skip_level()!
				t.open_list()
			}
			else {
				t.error('INVALID_TOKEN', 'unexpected token "${typ}"', t.toks[t.next])
				return IToken{}, false
			}
		}
	}
	first := t.buffer[0]
	t.buffer.delete(0)
	return first, true
}

fn (mut t PugTokenizer) open_list() {
	t.stack << PugLevel{
		list: true
	}
}

// guard_text puts the text that follows on the stack, so that it closes no tag.
fn (mut t PugTokenizer) guard_text() {
	if t.peek() == 'text' {
		t.stack << PugLevel{
			tags: [PugTag{ inert: true }]
		}
	}
}

// add_tag is addTagToStack.
fn (mut t PugTokenizer) add_tag(tag PugTag) {
	if t.stack.len > 0 && t.stack.last().list {
		t.stack[t.stack.len - 1].tags << tag
	} else {
		t.stack << PugLevel{
			tags: [tag]
		}
	}
}

// close_level is closeAllTagsOnSameLevel: end tags at `range`.
fn (mut t PugTokenizer) close_level(range PugRange, clear_guard bool) ! {
	if t.stack.len == 0 {
		return
	}
	for t.stack.len > 0 && t.stack.last().list && t.stack.last().tags.len == 0 {
		t.stack.pop()
	}
	if clear_guard {
		if t.stack.len == 0 {
			return pug_crash("Cannot read properties of undefined (reading 'guard')")
		}
		if t.stack.last().guard {
			t.stack.pop()
		}
	}
	if t.stack.len == 0 || t.stack.last().guard {
		return
	}
	level := t.stack.pop()
	for i := level.tags.len - 1; i >= 0; i-- {
		tag := level.tags[i]
		if tag.inert {
			return
		}
		if tag.self_closing {
			continue
		}
		t.buffer << IToken{
			typ:   .end_tag
			name:  jsregexp.lower_case(tag.name)
			start: t.byte(range.start)
			end:   t.byte(range.end)
		}
	}
}

// start_tag is parseTag and fillTag: a tag (a `div` when it starts with its id or a class) with its
// ids, classes and attributes.
fn (mut t PugTokenizer) start_tag() IToken {
	first := t.take()
	name := if first.typ == 'tag' { first.val } else { 'div' }
	range := t.record(first)
	mut end := range.end
	mut self_closing := name in pug_void_elements
	mut attributes := []int{}
	for {
		match t.peek() {
			'id', 'class' {
				end = t.record(t.take()).end
			}
			'start-attributes' {
				t.record(t.take())
				for t.peek() == 'attribute' {
					tok := t.take()
					if tok.name == '' {
						continue
					}
					attributes << t.attribute(tok)
					at := t.range(tok).end
					if t.char_at(at) == `,` {
						t.add_token('PugAttributeSeparator', ',', at, at + 1)
					}
				}
				// pug-lexer always ends them.
				end = t.record(t.take()).end
			}
			else {
				break
			}
		}
	}
	tag := PugTag{
		name:         name
		self_closing: self_closing
	}
	t.add_tag(tag)
	match t.peek() {
		'dot', ':' {
			t.record(t.take())
			t.stack[t.stack.len - 1].list = true
		}
		'slash' {
			t.take()
			self_closing = true
			last := t.stack.len - 1
			t.stack[last].tags[t.stack[last].tags.len - 1].self_closing = true
		}
		'text', 'interpolated-code', 'newline', 'indent', 'outdent', 'eos', 'start-pipeless-text',
		'end-pug-interpolation' {
		}
		else {
			t.error('INVALID_TOKEN',
				'Unexpected token `${t.peek()}` expected `text`, `interpolated-code`, `code`, `:`, `slash`, `newline` or `eos`',
				t.toks[t.next])
		}
	}
	return IToken{
		typ:          .start_tag
		start:        t.byte(range.start)
		end:          t.byte(end)
		name:         jsregexp.lower_case(name)
		raw_name:     name
		self_closing: self_closing
		attributes:   attributes
	}
}

fn pug_is_quote(c u8) bool {
	return c in [`'`, `"`, `\``]
}

// attribute is parseAttribute: a VAttribute of the document.
fn (mut t PugTokenizer) attribute(tok PugToken) int {
	range := t.range(tok)
	name_end := range.start + utf16_length(tok.name)
	attr := t.doc.add_node(VNode{
		typ:   .v_attribute
		start: t.byte(range.start)
		end:   t.byte(range.end)
	})
	key := t.doc.add_node(VNode{
		typ:      .v_identifier
		start:    t.byte(range.start)
		end:      t.byte(name_end)
		parent:   attr
		name:     tok.name
		raw_name: tok.name
	})
	t.doc.nodes[attr].key = key
	t.add_token('PugIdentifier', tok.name, range.start, name_end)
	if !tok.has_val {
		return attr
	}
	t.add_token('PugAssociation', '=', name_end, name_end + 1)
	val := tok.val
	value := if val.len >= 2 && pug_is_quote(val[0]) && pug_is_quote(val[val.len - 1]) {
		val[1..val.len - 1]
	} else {
		val
	}
	// Where the value is in the file; its literal starts one unit before (at the quote), but for a
	// value of several lines.
	at := if value == '' {
		name_end + 1 + if pug_is_quote(val[0]) { 1 } else { 0 }
	} else if found := t.doc.src.index_after(value, t.byte(name_end)) {
		t.doc.index.to_u16(found)
	} else {
		-1
	}
	start := at - if val.contains('\n') { 0 } else { 1 }
	t.add_token('PugLiteral', value, start, range.end)
	literal := t.doc.add_node(VNode{
		typ:    .v_literal
		start:  t.byte(start)
		end:    t.byte(range.end)
		parent: attr
		text:   value
	})
	t.doc.nodes[attr].value = literal
	return attr
}

// text is parseText and findMustacheTokens: the texts and the mustaches (/{{(.*?)}}/) of a text. The
// texts beside a mustache start one unit before what they have.
fn (mut t PugTokenizer) text() {
	tok := t.take()
	text := tok.val
	range := t.range(tok)
	mut last := 0
	mut found := false
	mut from := 0
	for {
		open, close := pug_mustache(text, from) or { break }
		found = true
		before := range.start + utf16_length(text[..open])
		if open > last {
			t.text_piece(text[last..open], range.start + utf16_length(text[..last]) - 1, before - 1)
		}
		inner := text[open + 2..close]
		inner_end := before + 2 + utf16_length(inner)
		t.add_token('VExpressionStart', '{{', before, before + 2)
		t.add_token('PugText', inner, before + 2, inner_end)
		t.add_token('VExpressionEnd', '}}', inner_end, inner_end + 2)
		t.buffer << IToken{
			typ:         .mustache
			value:       inner
			start:       t.byte(before)
			end:         t.byte(inner_end + 2)
			open_end:    t.byte(before + 2)
			close_start: t.byte(inner_end)
		}
		if t.char_at(inner_end + 2) == `\n` {
			end := t.byte(inner_end + 2)
			t.doc.late_ends[place_key(t.byte(inner_end), end)] = true
			t.doc.late_ends[place_key(t.byte(before), end)] = true
		}
		last = close + 2
		from = last
	}
	if !found {
		t.text_piece(text, range.start, range.end)
	} else if last < text.len {
		t.text_piece(text[last..], range.start + utf16_length(text[..last]) - 1, range.end)
	}
}

fn (mut t PugTokenizer) text_piece(value string, start int, end int) {
	t.add_token('PugText', value, start, end)
	t.buffer << IToken{
		typ:   .text
		value: value
		start: t.byte(start)
		end:   t.byte(end)
	}
}

// pug_mustache is /{{(.*?)}}/ from `from` on: where its `{{` and its `}}` are.
fn pug_mustache(text string, from int) ?(int, int) {
	mut open := text.index_after('{{', from)?
	for {
		close := text.index_after('}}', open + 2)?
		inner := text[open + 2..close]
		if !inner.contains_any('\n\r') && !inner.contains('\u2028') && !inner.contains('\u2029') {
			return open, close
		}
		open = text.index_after('{{', open + 1)?
	}
	return none
}

// comment is parseComment: a comment, with the lines indented under it.
fn (mut t PugTokenizer) comment() {
	tok := t.take()
	range := t.range(tok)
	mut value := tok.val
	mut end := range.end
	if t.peek() == 'start-pipeless-text' {
		for t.take().typ != 'end-pipeless-text' {
		}
		end = t.range(t.toks[t.next - 1]).end
		if end > range.end {
			value += t.doc.src[t.byte(range.end)..int_min(t.byte(end), t.doc.src.len)]
		}
	}
	t.doc.comments << Token{
		typ:   'HTMLComment'
		value: value
		start: t.byte(range.start)
		end:   t.byte(end)
	}
}

// skip_level is skipIndentLevel: over what is indented under the token, or the rest of its line.
fn (mut t PugTokenizer) skip_level() ! {
	mut level := 0
	for {
		if t.next >= t.toks.len {
			return
		}
		tok := t.take()
		if tok.typ == 'eos' {
			return
		}
		range := t.record(tok)
		match tok.typ {
			'indent', 'start-pipeless-text' {
				level++
			}
			'outdent', 'end-pipeless-text' {
				level--
				if level <= 0 {
					t.close_expansion(range)!
					if t.peek() != 'outdent' {
						t.close_level(range, false)!
					}
					return
				}
			}
			'newline' {
				if level <= 0 {
					t.close_expansion(range)!
					return
				}
			}
			else {}
		}
	}
}

// close_expansion closes the tags of a block expansion (`a: b`) the skipped token was in.
fn (mut t PugTokenizer) close_expansion(range PugRange) ! {
	if t.stack.len > 0 && t.stack.last().list && t.stack.last().tags.len > 0 {
		t.close_level(range, false)!
	}
}

// ---- The tree builder's part ----

// process_template_text is processTemplateText: the text of a <template lang="pug"> goes through the
// tokenizer, whose tokens take the place of the text's.
fn (mut p SfcParser) process_template_text(token IToken) ! {
	if p.pug_depth > 100 {
		// A text right under the <template> is read as pug again, for ever when it is a space.
		return pug_crash('Maximum call stack size exceeded')
	}
	loc := loc_in(p.tz.line_terminators, p.doc.utf16(token.start))
	mut pug := new_pug_tokenizer(mut p.doc, mut p.tz, token.value, p.parsers, loc.line, loc.column)!
	outer := p.pug
	expression_enabled, namespace, state := p.tz.expression_enabled, p.tz.namespace, p.tz.state
	p.pug = pug
	p.doc.pug = true
	p.pug_depth++
	p.tz.expression_enabled = true
	p.tz.namespace = .html
	for {
		next, found := pug.next_token()!
		if !found {
			break
		}
		p.build(next)!
	}
	p.pug = outer
	p.pug_depth--
	p.tz.expression_enabled = expression_enabled
	p.tz.namespace = namespace
	p.tz.state = state
	if outer != unsafe { nil } {
		mut under := unsafe { outer }
		pug_splice(mut under.tokens, token, pug.tokens)
	} else {
		pug_splice(mut p.doc.tokens, token, pug.tokens)
	}
}

// pug_splice puts the tokens in the place of those of the text.
fn pug_splice(mut tokens []Token, text IToken, with []Token) {
	index := sorted_index_by_start(tokens, text.start)
	count := sorted_last_index_by_end(tokens, text.end) - index
	if count > 0 {
		tokens.delete_many(index, count)
	}
	tokens.insert(index, with)
}

// ---- The expressions pug-lexer accepts ----

// What the parser of is-expression 4.0.0 (acorn 7, ECMAScript 2019) does not read: the syntax of
// later versions and TypeScript's.
const pug_later_nodes = ['optional_chain', 'import', 'await_expression', 'public_field_definition',
	'class_static_block', 'private_property_identifier', 'non_null_expression', 'as_expression',
	'satisfies_expression', 'type_assertion', 'type_annotation', 'type_arguments', 'type_parameters',
	'instantiation_expression', 'decorator', 'accessibility_modifier', 'override_modifier',
	'enum_declaration', 'interface_declaration', 'type_alias_declaration', 'internal_module', 'module',
	'ambient_declaration', 'abstract_class_declaration', 'function_signature', 'optional_parameter',
	'implements_clause', 'html_comment', '??', '??=', '||=', '&&=']

fn pug_is_expression(parsers &Parsers, code string) bool {
	pug_expression_error(parsers, code) or { return true }
	return false
}

// pug_expression_error is where the code stops being an expression of ECMAScript 2019 without line
// comments (isExpression), if it is not one.
fn pug_expression_error(parsers &Parsers, code string) ?int {
	if code.len >= 2 && code[0] in [`"`, `'`] && code[1..].index(code[..1]) or { -1 } == code.len - 2
		&& !code.contains_any('\\\n') {
		return none
	}
	text := '(${code}\n)'
	parsed := tsparse.parse(parsers.ts, text, 'an expression of a pug template') or { return 0 }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	inside := fn [code] (offset int) int {
		return int_max(0, int_min(offset - 1, code.len))
	}
	if parsed.rejected || treesitter.tree_has_error(parsed.rows) {
		return inside(parsed.error_offset(text))
	}
	root := treesitter.root_node(parsed.rows)
	first, last := treesitter.flat_range(root)
	mut whole := false
	for i in first .. last + 1 {
		node := treesitter.flat_node(root, i)
		kind := treesitter.node_kind(node)
		start, end := treesitter.node_start(node), treesitter.node_end(node)
		if kind == 'parenthesized_expression' && start == 0 {
			// `a) + (b` is not an expression.
			if end == text.len {
				whole = true
			}
		} else if kind in pug_later_nodes || (kind == 'comment' && text[start..end].starts_with('//'))
			|| (kind == 'number' && (text[start..end].contains('_') || text[end - 1] == `n`)) {
			if kind != 'await_expression' || !code.contains('async') {
				return inside(start)
			}
		}
	}
	return if whole { none } else { code.len }
}
