module svelte

import estree
import offsets
import treesitter
import tsparse

// The script side of a Svelte document: the pre-virtual code parsed by tree-sitter, its ESTree
// and tokens, and ScriptLetContext.restore — the template expressions taken out of it and put
// back in the Svelte AST with file offsets (src/context/script-let.ts restoreNodes), the
// tokens merged and the gaps filled (src/parser/index.ts extractTokens), the script statements
// given to the script elements.

// map_pos maps a byte offset of a let's text to the file through its segments (`end`: the
// offset ends a range). Outside every segment, the first segment's shift.
fn map_pos(p int, segs []Segment, end bool) int {
	for s in segs {
		if (!end && s.pre_start <= p && p < s.pre_start + s.len)
			|| (end && s.pre_start < p && p <= s.pre_start + s.len) {
			return p - s.pre_start + s.file_start
		}
	}
	if segs.len == 0 {
		return p
	}
	s := segs[0]
	return p - s.pre_start + s.file_start
}

// remap moves a subtree of `pre` to the file through segments.
fn (mut c Conv) remap(node int, segs []Segment) {
	if node < 0 {
		return
	}
	mut stack := [node]
	for stack.len > 0 {
		n := stack.pop()
		mut en := &c.doc.es.nodes[n]
		start := map_pos(en.start, segs, false)
		end := if en.end == en.start { start } else { map_pos(en.end, segs, true) }
		en.start = start
		en.end = end
		for ch in c.doc.es.children(n) {
			stack << ch
		}
	}
}

fn (c &Conv) es_node(i int, key estree.Key) int {
	if i < 0 {
		return -1
	}
	return c.doc.es.node(i, key) or { -1 }
}

fn (c &Conv) es_list(i int, key estree.Key) []int {
	if i < 0 {
		return []int{}
	}
	return c.doc.es.list(i, key) or { []int{} }
}

fn (mut c Conv) drop_prop(i int, key estree.Key) {
	mut props := c.doc.es.nodes[i].props.clone()
	props = props.filter(it.key != key)
	c.doc.es.nodes[i].props = props
}

// restore parses the pre-virtual code and builds everything that comes from the script parser.
fn (mut c Conv) restore() ! {
	mut doc := c.doc
	pre := c.pre_code()
	doc.pre = pre
	doc.pre_u16 = c.pre_code_u16()
	c.build_lint_code()
	if c.started {
		doc.separator = c.trimmed_len
		prefix := if c.trimmed_len + 2 > c.code.len { c.trimmed_len + 2 } else { c.code.len }
		doc.lets_index = new_text_index(pre[prefix..])
	}
	jsx := doc.options.jsx
	for l in c.lets {
		for seg in l.segments {
			doc.segments << seg
		}
	}
	parsed := parse_ts(if jsx { c.parsers.tsx } else { c.parsers.ts }, pre)!
	tree := parsed.rows
	doc.tree = tree
	root := treesitter.root_node(tree)
	if parsed.rejected {
		if e := c.ca.snippet_error {
			c.compiler_error(e)
			return
		}
		ts_at := if parsed.diagnostics.len > 0 {
			offsets.byte_offset(pre, parsed.diagnostics[0].pos)
		} else {
			-1
		}
		c.syntax_error(parsed.error_offset(pre), acorn_offset(pre, &parsed), ts_at)
		return
	}
	// The compiler parses the template's expressions without JSX (acorn), which the parse with
	// JSX accepts in them.
	if jsx && c.compile_expression_error() {
		return
	}
	if jsx && doc.options.program {
		// The second parse, of the virtual code, as TypeScript: its script and template parts
		// are those of the pre-virtual code.
		ts_parsed := parse_ts(c.parsers.ts, pre)!
		ts_tree := ts_parsed.rows
		if ts_parsed.rejected {
			at := ts_parsed.error_offset(pre)
			treesitter.rows_free(ts_tree)
			doc.error = ParseError{
				message:    'Parsing error.'
				index:      if at < c.code.len { at } else { c.code.len }
				ts_message: true
				pre_index:  at
			}
			doc.virtual_error = true
			return
		}
		treesitter.rows_free(ts_tree)
	}
	es := convert_es_with(&parsed, pre, jsx) or {
		doc.error = ParseError{
			message:    'Parsing error.'
			index:      0
			ts_message: true
			pre_index:  0
		}
		return
	}
	doc.es = es
	if e := c.ca.snippet_error {
		_, typescript := c.typescript_syntax()
		c.compiler_error(if typescript { typescript_hint('Unexpected token', e.pos) } else { e })
		return
	}
	if !c.ca.ts {
		at, typescript := c.typescript_syntax()
		if at >= 0 {
			c.compiler_error(if typescript {
				typescript_hint('Unexpected token', at)
			} else {
				unexpected_token(at)
			})
			return
		}
	}
	all_toks, comms := snippet_tokens(root, pre, jsx)
	toks := c.remove_inserted_semicolons(all_toks)
	pre_starts := doc.es.nodes.map(it.start)
	c.build_virtual(toks, comms)
	first_let := if c.lets.len > 0 { c.lets[0].start } else { pre.len + 1 }
	sep := c.trimmed_len
	// Script tokens and comments (before the first let, without the separator `;`).
	for t in toks {
		if t.start >= first_let {
			break
		}
		if c.started && t.start == sep + 1 && pre[t.start] == `;` {
			continue
		}
		doc.tokens << Token{
			typ:   t.typ
			start: t.start
			end:   t.end
			value: token_value(pre, t)
		}
		doc.script_token_end = t.end
	}
	for t in comms {
		if t.start >= first_let {
			break
		}
		doc.comments << c.cut_at_script_end(comment_token(pre, t, t.start, t.end))
	}
	// Match each let to its statement, in order of a pre-order walk.
	mut matched := []int{len: c.lets.len, init: -1}
	mut k := 0
	mut stack := [doc.es.root]
	for stack.len > 0 {
		n := stack.pop()
		en := doc.es.nodes[n]
		// A last script statement that took the separator ends before it again.
		if c.started && c.lets.len > 0 {
			mut e := en.end
			for e - 1 == sep || e - 1 == sep + 1 {
				e--
			}
			if e != en.end {
				doc.es.nodes[n].end = e
			}
		}
		if k < c.lets.len && c.lets[k].node_type == en.typ.type_name() && c.lets[k].start <= en.start
			&& en.end <= c.lets[k].end {
			matched[k] = n
			k++
		}
		kids := doc.es.children(n)
		for i := kids.len - 1; i >= 0; i-- {
			stack << kids[i]
		}
	}
	c.merge_generics()
	for i, l in c.lets {
		c.lets[i].matched = matched[i]
		c.restore_let(l, matched[i], toks, comms)
		if c.err != none {
			break
		}
	}
	if e := c.err {
		doc.error = e
		return
	}
	// The statements of the script.
	mut statements := []int{}
	for st in c.es_list(doc.es.root, .body) {
		if c.started && c.lets.len > 0 && doc.es.nodes[st].start >= sep {
			continue
		}
		statements << st
		// parseScriptInSvelte: a top-level `$:` statement is a SvelteReactiveStatement.
		if doc.es.nodes[st].typ == .labeled_statement {
			label := c.es_node(st, .label)
			if label >= 0 && (doc.es.string_of(label, .name) or { '' }) == '\$' {
				doc.reactive[st] = true
			}
		}
	}
	sort_tokens(mut doc.comments)
	sort_tokens(mut doc.tokens)
	c.extract_tokens()
	mut scripts := []int{}
	for b in doc.nodes[0].children {
		if doc.nodes[b].typ == .script_element {
			scripts << b
		}
	}
	mut si := 0
	for k2, script in scripts {
		sn := doc.nodes[script]
		for si < statements.len {
			st := doc.es.nodes[statements[si]]
			if sn.start <= st.start && (st.end <= sn.end || k2 == scripts.len - 1) {
				doc.nodes[script].body << statements[si]
				doc.es_parent[statements[si]] = script
				si++
				continue
			}
			break
		}
	}
	if si < statements.len {
		doc.error = ParseError{
			message: 'The script is unterminated'
			index:   doc.es.nodes[statements[si]].end
		}
		return
	}
	// The scopes of the lets' blocks.
	for i, l in c.lets {
		m := matched[i]
		if m < 0 {
			continue
		}
		c.lets[i].scope_node = match l.kind {
			.block_params {
				c.es_node(m, .expression)
			}
			.each_block {
				_, arrow := c.each_nodes(m)
				arrow
			}
			.if_block {
				c.es_node(m, .consequent)
			}
			else {
				m
			}
		}
	}
	mut an := c.an
	c.removed_declarations_scope(mut an, pre_starts)
	c.each_keys_scope(mut an, pre_starts)
	c.build_scope(&an, pre_starts)
	for script in scripts {
		if c.ca.instance >= 0 && doc.nodes[script].start == c.ca.nodes[c.ca.instance].start {
			c.props_scope(script)
		}
	}
}

// each_nodes are the nodes of the statement of an {#each}: the `Array.from((list))` call and the
// arrow function that has the body.
fn (c &Conv) each_nodes(statement int) (int, int) {
	logical := c.es_node(statement, .expression)
	return c.es_node(logical, .left), c.es_node(c.es_node(logical, .right), .callee)
}

// remove_inserted_semicolons is removeInsertedSemicolons: the `;` split_document puts between two
// scripts goes, with the empty statement it makes; a node that it ended is ended at the token
// before it. The `;` that is the body of a statement (a script that ends with `$:` or `if (a)`)
// is kept: the statement runs into the next script, and is reported as unterminated.
fn (mut c Conv) remove_inserted_semicolons(toks []SnipToken) []SnipToken {
	indexes := c.sc.inserted_semicolons
	if indexes.len == 0 {
		return toks
	}
	mut doc := c.doc
	pre := doc.pre
	is_inserted := fn [indexes, pre] (t SnipToken) bool {
		return t.start in indexes && t.end == t.start + 1 && pre[t.start] == `;`
	}
	// The end of the token before each of them, by where it ends.
	mut previous_ends := map[int]int{}
	mut previous := -1
	for t in toks {
		if !is_inserted(t) {
			previous = t.end
		} else if previous >= 0 {
			previous_ends[t.end] = previous
		}
	}
	mut order := []int{cap: doc.es.nodes.len}
	mut stack := [doc.es.root]
	for stack.len > 0 {
		n := stack.pop()
		order << n
		stack << doc.es.children(n)
	}
	mut kept_ends := map[int]bool{}
	mut removed := map[int]bool{}
	// A node comes after its children.
	for k := order.len - 1; k >= 0; k-- {
		n := order[k]
		en := doc.es.nodes[n]
		if en.typ == .empty_statement && en.start in indexes {
			if en.parent != doc.es.root {
				kept_ends[en.end] = true
			} else {
				removed[n] = true
			}
			continue
		}
		if en.end in kept_ends {
			continue
		}
		if end := previous_ends[en.end] {
			doc.es.nodes[n].end = end
		}
	}
	if removed.len > 0 {
		for p in doc.es.nodes[doc.es.root].props {
			if p.key == .body && p.kind == .list {
				doc.es.lists[p.idx] = doc.es.lists[p.idx].filter(it !in removed)
			}
		}
	}
	return toks.filter(!is_inserted(it) || it.end in kept_ends)
}

// cut_at_script_end is fixLineCommentsAtScriptEnd: markup is white space in the script code, so a
// line comment at the end of a script runs over it. In the lint code a line break ends it there.
fn (mut c Conv) cut_at_script_end(comment Token) Token {
	if comment.typ != 'Line' {
		return comment
	}
	for b in c.sc.blocks {
		if b.tag == 'script' && !b.self_closing && b.content_s <= comment.start
			&& comment.start < b.content_e {
			if comment.end <= b.content_e {
				return comment
			}
			if c.doc.lint_code[b.content_e] == ` ` {
				mut code := c.doc.lint_code.bytes()
				code[b.content_e] = `\n`
				c.doc.lint_code = code.bytestr()
			}
			return Token{
				...comment
				end:   b.content_e
				value: c.code[comment.start + 2..b.content_e]
			}
		}
	}
	return comment
}

// compiler_error is the error of the document.
fn (mut c Conv) compiler_error(e CompileError) {
	c.doc.error = ParseError{
		message: e.msg()
		index:   e.pos
		code:    e.code
	}
}

fn unexpected_token(pos int) CompileError {
	return new_compile_error('js_parse_error', 'Unexpected token', pos)
}

// typescript_syntax is where acorn stops in the template of a component without `lang="ts"` that has
// TypeScript syntax, which svelte-eslint-parser's script parser takes: the first in the file, -1 when
// there is none (type arguments of a call with arguments are comparisons for JavaScript: no error),
// and whether the template has TypeScript nodes (an optional parameter is none, nor are the type
// parameters of a snippet, which the compiler keeps as text).
fn (c &Conv) typescript_syntax() (int, bool) {
	es := &c.doc.es
	pre := c.doc.pre
	mut first := -1
	mut typescript := false
	for k, n in es.nodes {
		if n.start < c.trimmed_len || !c.in_user_text(n.start) {
			continue
		}
		mut at := -1
		if n.typ.type_name().starts_with('TS') {
			if c.in_snippet_type_parameters(k) {
				continue
			}
			typescript = true
			at = c.typescript_node_position(k)
		} else if (es.flag(k, .optional) or { false }) && c.is_parameter(k)
			&& (es.node(k, .type_annotation) or { -1 }) < 0 {
			// `(e?) =>` starts a conditional expression for JavaScript.
			at = if c.is_arrow_parameter(k) { skip_trivia(pre, n.end) } else { n.end - 1 }
		}
		if at >= 0 {
			file := map_pos(at, c.doc.segments, false)
			if first < 0 || file < first {
				first = file
			}
		}
	}
	return first, typescript
}

// typescript_node_position is where acorn stops at a TypeScript node, -1 when it does not or another
// node tells.
fn (c &Conv) typescript_node_position(k int) int {
	es := &c.doc.es
	pre := c.doc.pre
	n := es.nodes[k]
	parent := if n.parent >= 0 { es.nodes[n.parent] } else { n }
	match n.typ {
		.ts_type_annotation {
			before := js_trim_end_len(pre[..n.start]) - 1
			if parent.typ == .arrow_function_expression && !(es.flag(n.parent, .async) or { false })
				&& (es.list(n.parent, .params) or { []int{} }).len == 0 {
				// `(): T =>`: the `)` of the empty parentheses.
				return before
			}
			// `e?: T`, but `(e?: T) =>` starts a conditional expression for JavaScript.
			return if before >= 0 && pre[before] in [`?`, `!`] && !c.is_arrow_parameter(n.parent) {
				before
			} else {
				n.start
			}
		}
		.ts_as_expression, .ts_satisfies_expression {
			return skip_closing(pre, es.nodes[es.node(k, .expression) or { return -1 }].end)
		}
		.ts_non_null_expression {
			return n.end - 1
		}
		.ts_type_assertion, .ts_type_parameter_declaration {
			return n.start
		}
		.ts_type_parameter_instantiation {
			if parent.typ in [.call_expression, .new_expression] {
				return if (es.list(n.parent, .arguments) or { []int{} }).len > 0 {
					-1
				} else {
					parent.end - 1
				}
			}
			return skip_closing(pre, n.end)
		}
		else {
			return -1
		}
	}
}

// in_snippet_type_parameters: the node is in the type parameters of a {#snippet} (of a function the
// converter made).
fn (c &Conv) in_snippet_type_parameters(node int) bool {
	es := &c.doc.es
	mut n := node
	for n >= 0 {
		if es.nodes[n].typ == .ts_type_parameter_declaration {
			function := es.nodes[n].parent
			return function >= 0 && !c.in_user_text(es.nodes[function].start)
		}
		n = es.nodes[n].parent
	}
	return false
}

fn (c &Conv) is_parameter(node int) bool {
	parent := c.doc.es.nodes[node].parent
	return parent >= 0 && node in (c.doc.es.list(parent, .params) or { []int{} })
}

fn (c &Conv) is_arrow_parameter(node int) bool {
	return node >= 0 && c.is_parameter(node)
		&& c.doc.es.nodes[c.doc.es.nodes[node].parent].typ == .arrow_function_expression
}

// skip_closing is the first character of the code after `i` that is no white space, comment nor `)`.
fn skip_closing(code string, from int) int {
	mut i := skip_trivia(code, from)
	for i < code.len && code[i] == `)` {
		i = skip_trivia(code, i + 1)
	}
	return i
}

fn comment_token(src string, t SnipToken, start int, end int) Token {
	text := src[t.start..t.end]
	block := t.typ == 'Block'
	value := if block {
		text[2..text.len - 2]
	} else if text.starts_with('//') {
		text[2..]
	} else {
		// An HTML-like comment (`<!--`, `-->`).
		text
	}
	return Token{
		typ:   if block { 'Block' } else { 'Line' }
		start: start
		end:   end
		value: value
	}
}

fn sort_tokens(mut list []Token) {
	list.sort_with_compare(fn (a &Token, b &Token) int {
		if a.start != b.start {
			return a.start - b.start
		}
		return a.end - b.end
	})
}

// syntax_error records the error of a pre-virtual code its parser rejects (`at`: where,
// tsparse.Parse.error_offset; `acorn_at`: acorn_offset; `ts_at`: where TypeScript's first diagnostic
// is, or -1): a compiler error (acorn rejected a template expression) when an expression alone does
// not parse either, the first in the file (the compiler parses the template before
// svelte-eslint-parser parses the script), else typescript-eslint's error at the position in the
// pre-virtual code.
fn (mut c Conv) syntax_error(at int, acorn_at int, ts_at int) {
	if c.compile_expression_error() {
		return
	}
	for l in c.lets {
		if l.core_start >= 0 {
			// Checked above.
			continue
		}
		for s in l.segments {
			if s.pre_start <= at && at <= s.pre_start + s.len {
				part := c.code[s.file_start..s.file_start + s.len]
				if e := c.expression_error(part) {
					c.compiler_error(if e.complete && !c.in_parentheses(s.file_start, false) {
						expected_token('}', s.file_start + e.at)
					} else {
						unexpected_token(map_pos(acorn_at, l.segments, false))
					})
					return
				}
			}
		}
	}
	if ts_at in c.sc.inserted_semicolons {
		// fixInsertedSemicolonError: the script before it ends in the middle of a statement.
		c.doc.error = ParseError{
			message: 'The script is unterminated'
			index:   ts_at
		}
		return
	}
	c.doc.error = ParseError{
		message:    'Parsing error.'
		index:      if at < c.code.len { at } else { c.code.len }
		ts_message: true
		pre_index:  at
	}
}

fn expected_token(token string, pos int) CompileError {
	return new_compile_error('expected_token', 'Expected token ${token}', pos)
}

// compile_expression_error records the compiler's error for the first template expression (in
// the file) acorn rejects, which TypeScript's parser tells by parsing it alone; false when none.
fn (mut c Conv) compile_expression_error() bool {
	mut first := ?CompileError(none)
	for l in c.lets {
		if l.core_start < 0 {
			continue
		}
		if e := first {
			if l.core_start >= e.pos {
				continue
			}
		}
		if e := c.expression_error(c.code[l.core_start..l.core_end]) {
			first = if e.complete && !c.in_parentheses(l.core_start, l.setter == .each_key) {
				expected_token(if l.setter == .each_key { ')' } else { '}' }, l.core_start + e.at)
			} else if l.core_start + e.at >= l.core_end {
				unexpected_token(skip_trivia(c.code, l.core_end))
			} else {
				unexpected_token(l.core_start + e.at)
			}
		}
	}
	if e := first {
		c.compiler_error(e)
		return true
	}
	return false
}

// in_parentheses: the expression at `start` is inside parentheses (`key`: not those of an {#each} key).
fn (c &Conv) in_parentheses(start int, key bool) bool {
	mut before := js_trim_end_len(c.code[..start])
	if key && before > 0 && c.code[before - 1] == `(` {
		before = js_trim_end_len(c.code[..before - 1])
	}
	return before > 0 && c.code[before - 1] == `(`
}

// ExpressionError is the first error of an expression alone (`at`: an offset of its text).
struct ExpressionError {
	at int
	// complete: acorn reads an expression up to there, and what follows it is not the token the
	// compiler expects.
	complete bool
}

// expression_error is the first error of an expression alone, none when it parses: where TypeScript's
// first diagnostic is, which is where acorn stops, or where tree-sitter's error tells
// (expression_error_offset) when there is no diagnostic.
fn (c &Conv) expression_error(part string) ?ExpressionError {
	code := '(${part});'
	parsed := parse_ts(c.parsers.ts, code) or { return none }
	tree := parsed.rows
	defer {
		treesitter.rows_free(tree)
	}
	if !parsed.rejected {
		return none
	}
	if !c.ca.ts {
		at := type_assertion_start(part)
		if at >= 0 {
			return ExpressionError{
				at: at
			}
		}
	}
	if parsed.diagnostics.len > 0 {
		at := acorn_offset(code, &parsed) - 1
		if at >= 0 {
			return ExpressionError{
				at:       if at < part.len { at } else { part.len }
				complete: at < part.len && skip_trivia(part, 0) < at && c.expression_parses(part[..at])
			}
		}
	}
	root := treesitter.root_node(tree)
	offset := if C.vt_node_has_error(root) {
		expression_error_offset(root, code)
	} else {
		parsed.error_offset(code)
	}
	at := offset - 1
	return ExpressionError{
		at: if at < 0 {
			0
		} else if at > part.len {
			part.len
		} else {
			at
		}
	}
}

// type_assertion_start is the first `<` where an operand goes (a type assertion, JSX, the type parameters
// of an arrow function), which acorn rejects in a component without `lang="ts"`; -1 when there is none.
fn type_assertion_start(part string) int {
	mut scanner := JsScanner{
		src: part
	}
	tokens := scanner.scan_expression(0, [], []).tokens
	for k, t in tokens {
		if tok_is(part, t, '<') && (k == 0 || needs_operand(part, tokens[k - 1])
			|| (tokens[k - 1].kind == .ident
				&& part[tokens[k - 1].start..tokens[k - 1].end] in js_operator_words)) {
			return t.start
		}
	}
	return -1
}

// missing_semicolon_codes are the diagnostics of a missing `;` that TypeScript puts at the identifier
// before it (`Unexpected keyword or identifier.`, `Unknown keyword or identifier. Did you mean …?`).
const missing_semicolon_codes = [1434, 1435]

// acorn_offset is where acorn stops in a code TypeScript's parser rejects: where its first diagnostic
// is, or the token after the identifier when a `;` is missing.
fn acorn_offset(code string, parsed &tsparse.Parse) int {
	if parsed.diagnostics.len == 0 {
		return parsed.error_offset(code)
	}
	mut at := offsets.byte_offset(code, parsed.diagnostics[0].pos)
	if parsed.diagnostics[0].code !in missing_semicolon_codes {
		return at
	}
	for at < code.len && (is_word_char(code[at]) || code[at] == `$` || code[at] >= 0x80) {
		at++
	}
	return skip_trivia(code, at)
}

// expression_error_offset approximates where acorn stops in an expression tree-sitter rejects: a
// missing node's place, or the token after the first child of the first ERROR node (`<T` of a
// type assertion followed by what it does not take: `<i/>`, `<a href="x">`), else its start.
fn expression_error_offset(root C.vt_node, code string) int {
	first, last := treesitter.flat_range(root)
	mut i := first
	for i <= last {
		node := treesitter.flat_node(root, i)
		if C.vt_node_is_missing(node) {
			return treesitter.node_start(node)
		}
		if C.vt_node_is_error(node) {
			if C.vt_node_named_child_count(node) == 0 {
				return treesitter.node_start(node)
			}
			mut at := treesitter.node_end(C.vt_node_named_child(node, 0))
			for at < code.len && code[at] in [` `, `\t`, `\n`, `\r`] {
				at++
			}
			return at
		}
		// Only the subtrees with an error are entered.
		i = if C.vt_node_has_error(node) { i + 1 } else { treesitter.flat_last(root, i) + 1 }
	}
	return treesitter.node_start(root)
}

fn (c &Conv) expression_parses(part string) bool {
	parsed := parse_ts(c.parsers.ts, '(${part});') or { return false }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	return !parsed.rejected
}

// let_tokens adds the tokens and comments of a let's segments (moved to the file).
fn (mut c Conv) let_tokens(l ScriptLet, toks []SnipToken, comms []SnipToken) {
	pre := c.doc.pre
	for s in l.segments {
		lo := lower_bound_tokens(toks, s.pre_start)
		for i in lo .. toks.len {
			t := toks[i]
			if t.start >= s.pre_start + s.len {
				break
			}
			if t.end > s.pre_start + s.len {
				continue
			}
			mut inside_insertion := false
			for ins in l.insertions {
				if ins.pre_start <= t.start && t.end <= ins.pre_start + ins.len {
					inside_insertion = true
				}
			}
			if inside_insertion {
				continue
			}
			delta := s.file_start - s.pre_start
			c.doc.tokens << Token{
				typ:   t.typ
				start: t.start + delta
				end:   t.end + delta
				value: token_value(pre, t)
			}
		}
		lc := lower_bound_tokens(comms, s.pre_start)
		for i in lc .. comms.len {
			t := comms[i]
			if t.start >= s.pre_start + s.len {
				break
			}
			delta := s.file_start - s.pre_start
			c.doc.comments << comment_token(pre, t, t.start + delta, t.end + delta)
		}
	}
}

fn lower_bound_tokens(toks []SnipToken, p int) int {
	mut lo := 0
	mut hi := toks.len
	for lo < hi {
		mid := (lo + hi) / 2
		if toks[mid].start < p {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	return lo
}

fn (mut c Conv) set_parent(es int, svelte_parent int) {
	if es >= 0 {
		c.doc.es_parent[es] = svelte_parent
	}
}

// restore_let puts back the nodes of one let (its RestoreCallback).
fn (mut c Conv) restore_let(l ScriptLet, m int, toks []SnipToken, comms []SnipToken) {
	if l.kind == .prep {
		return
	}
	if m < 0 {
		c.fail('svelte: the restore of a ${l.kind} found no ${l.node_type}', 0)
		return
	}
	c.let_tokens(l, toks, comms)
	match l.kind {
		.expression {
			mut node := c.es_node(m, .expression)
			if l.typed {
				node = c.es_node(node, .expression)
			}
			c.remap(node, l.segments)
			c.set_expression(l, node)
		}
		.shorthand_property {
			obj := c.es_node(m, .expression)
			props := c.es_list(obj, .properties)
			if props.len == 0 {
				return
			}
			key := c.es_node(props[0], .key)
			value := c.es_node(props[0], .value)
			c.remap(key, l.segments)
			c.remap(value, l.segments)
			c.doc.nodes[l.target].key = eref(key)
			c.doc.nodes[l.target].value_ref = eref(value)
			c.set_parent(key, l.target)
			c.set_parent(value, l.target)
		}
		.variable_declarator {
			decls := c.es_list(m, .declarations)
			if decls.len == 0 {
				return
			}
			c.remap(decls[0], l.segments)
			c.doc.nodes[l.target].declarations = [decls[0]]
			c.set_parent(decls[0], l.target)
		}
		.declaration {
			c.remap(m, l.segments)
			c.doc.es.nodes[m].start = l.part_start
			c.doc.es.nodes[m].end = l.part_end
			c.doc.nodes[l.target].declaration = eref(m)
			c.set_parent(m, l.target)
		}
		.if_block {
			test := c.es_node(m, .test)
			c.remap(test, l.segments)
			c.doc.nodes[l.target].expression = eref(test)
			c.set_parent(test, l.target)
		}
		.each_block {
			from_call, arrow := c.each_nodes(m)
			args := c.es_list(from_call, .arguments)
			expr := if args.len > 0 { args[0] } else { -1 }
			params := c.es_list(arrow, .params)
			c.remap(expr, [l.segments[0]])
			c.doc.nodes[l.target].expression = eref(expr)
			c.set_parent(expr, l.target)
			mut seg := 1
			if l.has_context && params.len > 0 {
				c.remap(params[0], [l.segments[seg]])
				c.doc.nodes[l.target].context = eref(params[0])
				c.set_parent(params[0], l.target)
				seg++
			}
			if l.has_index && params.len > 1 {
				c.remap(params[1], [l.segments[seg]])
				c.doc.nodes[l.target].index_ref = eref(params[1])
				c.set_parent(params[1], l.target)
			}
		}
		.snippet_block {
			id := c.es_node(m, .id)
			params := c.es_list(m, .params)
			for p in params {
				ann := c.es_node(p, .type_annotation)
				if ann >= 0 && l.insertions.any(it.pre_start == c.doc.es.nodes[ann].start) {
					c.doc.es.nodes[p].end = c.doc.es.nodes[ann].start
					c.drop_prop(p, .type_annotation)
				}
			}
			c.remap(id, l.segments)
			for p in params {
				c.remap(p, l.segments)
				c.set_parent(p, l.target)
			}
			c.doc.nodes[l.target].id = eref(id)
			c.doc.nodes[l.target].params = params
			c.set_parent(id, l.target)
		}
		.generic_alias, .generic_default {
			id := c.es_node(m, .id)
			ta := c.es_node(m, .type_annotation)
			param := l.param + c.generics_offset
			if l.kind == .generic_alias {
				c.remap(id, [l.segments[0]])
				c.set_prop_node(param, .name, id)
				c.set_parent(id, -1)
				if l.has_constraint {
					c.remap(ta, [l.segments[1]])
					c.set_prop_node(param, .constraint, ta)
					// The `=` of `type T =     C;` is the `extends` keyword.
					c.doc.tokens << Token{
						typ:   'Keyword'
						start: l.part_start
						end:   l.part_start + 7
						value: 'extends'
					}
				}
			} else {
				c.remap(ta, l.segments)
				c.set_prop_node(param, .default_, ta)
			}
		}
		.block {}
		.block_params {
			arrow := c.es_node(m, .expression)
			params := c.es_list(arrow, .params)
			for i, p in params {
				if i >= l.segments.len {
					break
				}
				ann := c.es_node(p, .type_annotation)
				if c.is_ts() && ann >= 0 {
					c.doc.es.nodes[p].end = c.doc.es.nodes[ann].start
					c.drop_prop(p, .type_annotation)
				}
				c.remap(p, [l.segments[i]])
				ps := l.param_setters[i]
				match ps.field {
					0 { c.doc.nodes[ps.node].value_es = eref(p) }
					1 { c.doc.nodes[ps.node].error_es = eref(p) }
					else { c.doc.nodes[ps.node].expression = eref(p) }
				}
				c.set_parent(p, l.param_parents[i])
			}
		}
		else {}
	}
}

// set_expression applies a let's setter and checks to the node it gave.
fn (mut c Conv) set_expression(l ScriptLet, node int) {
	if node < 0 {
		return
	}
	typ := c.doc.es.nodes[node].typ
	match l.check {
		'Identifier, or MemberExpression' {
			// The name in a chain (`t?.fade`).
			name := if typ == .chain_expression { c.es_node(node, .expression) } else { node }
			nn := c.doc.es.nodes[name]
			if nn.typ !in [.identifier, .member_expression] {
				c.fail('Expected JS ${l.check}, but ${nn.typ.type_name()} found.', nn.start)
				return
			}
		}
		'compiler:Identifier' {
			// SvelteFunctionBindingsExpression counts as a SequenceExpression.
			if typ != .identifier {
				c.fail('Expected Identifier, but ${typ.type_name()} found.', c.doc.es.nodes[node].start)
				return
			}
		}
		'style_identifier' {
			if typ != .identifier {
				c.fail('Expected JS identifier or attribute value.', c.doc.es.nodes[node].start)
				return
			}
		}
		else {}
	}
	c.set_parent(node, l.target)
	match l.setter {
		.expression {
			c.doc.nodes[l.target].expression = eref(node)
			if l.binding && typ == .sequence_expression
				&& c.es_list(node, .expressions).len == 2
				&& c.is_function_bindings_text(c.doc.es.nodes[node].start) {
				c.doc.nodes[l.target].function_bindings = true
			}
		}
		.debug_identifier {
			c.doc.nodes[l.target].identifiers << node
		}
		.key_name {
			c.doc.nodes[l.target].key = eref(node)
		}
		.element_name {
			c.doc.nodes[l.target].name_ref = eref(node)
		}
		.member_object {
			c.doc.nodes[l.target].object = eref(node)
		}
		.each_key {
			c.doc.nodes[l.target].key_expr = eref(node)
		}
		.none {}
	}
}

// extract_tokens is extractTokens: every non-whitespace character of the template code that no
// token or comment covers becomes a one-character token.
fn (mut c Conv) extract_tokens() {
	mut used := []Token{cap: c.doc.tokens.len + c.doc.comments.len}
	used << c.doc.tokens
	used << c.doc.comments
	sort_tokens(mut used)
	template := c.sc.template
	mut ri := 0
	mut i := 0
	for i < template.len {
		for ri < used.len && used[ri].end <= i {
			ri++
		}
		if ri < used.len && used[ri].start <= i {
			i = used[ri].end
			continue
		}
		if is_space_at(template, i) {
			_, n := code_point_at(template, i)
			i += n
			continue
		}
		ch := template[i]
		_, n := code_point_at(template, i)
		typ := if ch.is_letter() || ch.is_digit() || ch == `_` || ch == `$` {
			'Identifier'
		} else {
			'Punctuator'
		}
		c.doc.tokens << Token{
			typ:   typ
			start: i
			end:   i + n
			value: c.code[i..i + n]
		}
		i += n
	}
	sort_tokens(mut c.doc.comments)
	sort_tokens(mut c.doc.tokens)
}

// pre_code_u16 is the pre-virtual code as svelte-eslint-parser builds it (JavaScript blanks).
fn (c &Conv) pre_code_u16() string {
	if !c.started {
		return c.sc.script_u16
	}
	lu := c.doc.index.to_u16(c.trimmed_len)
	raw := c.sc.script_u16
	l_b := u16_byte_offset(raw, lu)
	after := u16_byte_offset(raw, lu + 2)
	return raw[..l_b] + '\n;' + raw[after..] + c.render.bytestr() + c.snippet.bytestr() +
		c.generics.bytestr()
}

// has_type_info is hasTypeInfo of a compiler expression: its text parsed by tree-sitter.
fn (c &Conv) has_type_info(e int) bool {
	ex := c.ca.exprs[e]
	// An identifier (the usual handler) has none: no parse needed.
	if ex.kind == .identifier && ex.leading.len == 0 && ex.trailing.len == 0 {
		return false
	}
	text := c.code[ex.start..ex.end]
	code := '(${text});'
	parsed := parse_ts(c.parsers.ts, code) or { return false }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		return false
	}
	es := convert_es(parsed, code) or { return false }
	body := es.list(es.root, .body) or { return false }
	if body.len == 0 {
		return false
	}
	expr := es.node(body[0], .expression) or { return false }
	return type_info(&es, expr)
}

fn type_info(es &estree.EsTree, n int) bool {
	if n < 0 {
		return false
	}
	typ := es.nodes[n].typ
	name := typ.type_name()
	if name.starts_with('TS') || typ == .literal || typ == .template_literal {
		return true
	}
	match typ {
		.arrow_function_expression, .function_expression {
			for p in es.list(n, .params) or { []int{} } {
				if !type_info(es, p) {
					return false
				}
			}
			if _ := es.node(n, .return_type) {
				return true
			}
			body := es.node(n, .body) or { return false }
			if es.nodes[body].typ != .block_statement {
				return type_info(es, body)
			}
			return false
		}
		.object_expression {
			for p in es.list(n, .properties) or { []int{} } {
				if !type_info(es, p) {
					return false
				}
			}
			return true
		}
		.array_expression {
			for p in es.list(n, .elements) or { []int{} } {
				if p >= 0 && !type_info(es, p) {
					return false
				}
			}
			return true
		}
		.unary_expression, .update_expression {
			return true
		}
		.conditional_expression {
			return type_info(es, es.node(n, .consequent) or { -1 })
				&& type_info(es, es.node(n, .alternate) or { -1 })
		}
		.assignment_expression {
			return type_info(es, es.node(n, .right) or { -1 })
		}
		.sequence_expression {
			list := es.list(n, .expressions) or { []int{} }
			return list.len > 0 && type_info(es, list.last())
		}
		.identifier, .object_pattern, .array_pattern, .assignment_pattern, .rest_element {
			_ := es.node(n, .type_annotation) or { return false }
			return true
		}
		.spread_element {
			return type_info(es, es.node(n, .argument) or { -1 })
		}
		.property {
			return type_info(es, es.node(n, .value) or { -1 })
		}
		else {
			return false
		}
	}
}

// token_value is a token's `value`: its text (a PrivateIdentifier's without the `#`).
fn token_value(src string, t SnipToken) string {
	if t.typ == 'PrivateIdentifier' {
		return src[t.start + 1..t.end]
	}
	return src[t.start..t.end]
}

fn (mut c Conv) set_prop_node(i int, key estree.Key, value int) {
	for k, p in c.doc.es.nodes[i].props {
		if p.key == key {
			c.doc.es.nodes[i].props[k] = estree.Prop{
				key:  key
				kind: .node
				idx:  value
			}
			return
		}
	}
}

// merge_generics appends the ESTree of the generics parse to the document's (positions moved to
// the file) and gives the SvelteGenericsDirective its params, with the parse's tokens and
// comments that are outside them.
fn (mut c Conv) merge_generics() {
	if c.generics_tree == unsafe { nil } {
		return
	}
	mut doc := c.doc
	doc.extra_trees << c.generics_tree
	g := &c.generics_es
	off := doc.es.nodes.len
	loff := doc.es.lists.len
	c.generics_offset = off
	for n in g.nodes {
		mut dup := n
		dup.start += c.generics_at
		dup.end += c.generics_at
		if dup.parent >= 0 {
			dup.parent += off
		}
		mut props := []estree.Prop{cap: n.props.len}
		for p in n.props {
			props << match p.kind {
				.node {
					estree.Prop{
						...p
						idx: p.idx + off
					}
				}
				.list {
					estree.Prop{
						...p
						idx: p.idx + loff
					}
				}
				else {
					p
				}
			}
		}
		dup.props = props
		doc.es.nodes << dup
	}
	for list in g.lists {
		doc.es.lists << list.map(if it >= 0 { it + off } else { it })
	}
	fn_expr := c.generics_fn()
	tparams := g.node(fn_expr, .type_parameters) or { -1 }
	params := g.list(tparams, .params) or { []int{} }
	doc.nodes[c.generics_attr].generic_params = params.map(it + off)
	for p in params {
		doc.es_parent[p + off] = c.generics_attr
	}
	gcode := c.generics_code
	for t in c.generics_toks {
		doc.tokens << Token{
			typ:   t.typ
			start: t.start + c.generics_at
			end:   t.end + c.generics_at
			value: token_value(gcode, t)
		}
	}
	for t in c.generics_comms {
		doc.comments << comment_token(gcode, t, t.start + c.generics_at, t.end + c.generics_at)
	}
}
