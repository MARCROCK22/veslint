module svelte

// A port of the Svelte 5.63.0 compiler's template parser (src/compiler/phases/1-parse: index.js,
// state/{fragment,element,tag,text}.js, read/{expression,context,options,script,style}.js) as
// svelte-eslint-parser calls it: `parse(template, {modern: true})`, not loose, and as `compile` does
// (parse_component): with the scripts read, and every node of their JavaScript and of the expressions'
// kept. acorn/ reads the JavaScript.

import acorn
import estree
import jsregexp

struct CParser {
	src string // the template, trimEnd()ed
	ts  bool
	// whole: the parse of `compile`.
	whole bool
	// retry: the parse that tells whether lang="ts" is missing.
	retry bool
mut:
	index     int
	ast       CAst
	stack     []int // node indexes; -1 is the root
	fragments []int
	meta_tags map[string]bool
	// last_auto_closed_tag: tag, reason, depth (has_auto when set).
	auto_tag    string
	auto_reason string
	auto_depth  int
	has_auto    bool
	// typescript: an expression has a node of TypeScript; type_cast: Flow's `(a: T)` (only with `retry`).
	typescript bool
	type_cast  bool
}

// compiler_ts is the compiler's TypeScript mode: the first `<script …lang=…>` start tag (HTML
// comments skipped) has lang `ts` (regex_lang_attribute).
fn compiler_ts(template string) bool {
	mut i := 0
	for i < template.len {
		lt := template.index_after('<', i) or { return false }
		if at_(template, lt, '<!--') {
			e := template.index_after('-->', lt + 4) or { return false }
			i = e + 3
			continue
		}
		if at_(template, lt, '<script') && lt + 7 < template.len
			&& is_space_at(template, lt + 7) {
			if lang := script_lang_regex_match(template, lt + 7) {
				return lang == 'ts'
			}
		}
		i = lt + 1
	}
	return false
}

// script_lang_regex_match matches the rest of regex_lang_attribute after `<script` (at `i`, a
// whitespace): `\s+(?:[^>]*|(?:[^=>'"/]+=(?:"[^"]*"|'[^']*'|[^>\s]+)\s+)*)lang=(["'])?([^"'
// >]+)\1[^>]*>`. The first alternative `[^>]*` backtracks over everything up to the `>`, so
// a match is the last `lang=` before the first `>` that reads as `lang=` + value + the same
// quote (or none) + no `>` before the `>`.
fn script_lang_regex_match(t string, i int) ?string {
	gt := t.index_after('>', i) or { return none }
	// Backtracking of `[^>]*` tries the longest prefix first: the last `lang=` wins.
	mut pos := gt
	for pos > i {
		at := last_index_in(t, 'lang=', i, pos) or { return none }
		pos = at
		// `\s+` before the alternative needs at least one whitespace at i; `[^>]*` takes the rest.
		mut v := at + 5
		mut quote := u8(0)
		if v < gt && (t[v] == `"` || t[v] == `'`) {
			quote = t[v]
			v++
		}
		mut e := v
		for e < gt && t[e] != `"` && t[e] != `'` && t[e] != ` ` && t[e] != `>` {
			e++
		}
		if e > v {
			// Try the value lengths from the longest down (`[^"' >]+` backtracks).
			for end := e; end > v; end-- {
				if quote != 0 {
					if end < gt && t[end] == quote {
						return t[v..end]
					}
				} else {
					return t[v..end]
				}
			}
		}
	}
	return none
}

fn last_index_in(t string, needle string, lo int, hi int) ?int {
	mut k := hi - needle.len
	for k >= lo {
		if at_(t, k, needle) {
			return k
		}
		k--
	}
	return none
}

// compile_parse parses the template code (the file with script and style contents blanked).
fn compile_parse(template string) !CAst {
	mut ast := CAst{}
	compile_parse_into(mut ast, template, false)!
	return ast
}

// parse_component parses a component as `compile` does. With an error, `ast` has what was read before
// it: a <style> there, whose contents svelte_compiler parses, may have an earlier one.
pub fn parse_component(mut ast CAst, source string) ! {
	compile_parse_into(mut ast, source, true)!
}

fn compile_parse_into(mut ast CAst, template string, whole bool) ! {
	ts := compiler_ts(template)
	mut p := new_cparser(template, ts, whole, false)
	p.ast.var_only = ast.var_only
	defer {
		ast = p.ast
	}
	p.read_fragments() or {
		if !ts && err is CompileError && err.code in ['js_parse_error', 'expected_token'] {
			// `lang="ts"` is only suggested when the component parses with it.
			first := IError(CompileError{
				code:    err.code
				message: err.message
				pos:     err.pos
			})
			mut with_ts := new_cparser(template, true, whole, true)
			with_ts.parse() or { return first }
			if with_ts.typescript && !with_ts.type_cast {
				message := if err.code == 'js_parse_error' {
					err.message.all_before('\n')
				} else {
					'Unexpected token'
				}
				if with_ts.ast.css >= 0 {
					p.ast.ts_css = with_ts.ast.nodes[with_ts.ast.css].content_start
					p.ast.without_ts = err
				}
				return compile_error('js_parse_error', '${message} (did you forget to add `lang="ts"`?)',
					err.pos)
			}
		}
		return err
	}
	p.finish()!
}

fn new_cparser(template string, ts bool, whole bool, retry bool) CParser {
	mut p := CParser{
		src:   template[..js_trim_end_len(template)]
		ts:    ts
		whole: whole
		retry: retry
	}
	p.ast.ts = ts
	p.ast.fragment = p.ast.new_fragment()
	p.stack << -1
	p.fragments << p.ast.fragment
	return p
}

fn (mut p CParser) parse() ! {
	p.read_fragments()!
	p.finish()!
}

fn (mut p CParser) read_fragments() ! {
	for p.index < p.src.len {
		p.fragment()!
	}
}

// finish is what the compiler's parser does at the end of the template.
fn (mut p CParser) finish() ! {
	if p.stack.len > 1 {
		cur := p.stack.last()
		n := p.ast.nodes[cur]
		if n.typ == .regular_element {
			return compile_error('element_unclosed', '`<${n.name}>` was left open', n.start)
		}
		return compile_error('block_unclosed', 'Block was left open', n.start)
	}
	// The first SvelteOptions leaves the fragment and becomes root.options.
	root_nodes := p.ast.fragments[p.ast.fragment]
	for k, idx in root_nodes {
		if p.ast.nodes[idx].typ == .svelte_options {
			mut nodes := root_nodes.clone()
			nodes.delete(k)
			p.ast.fragments[p.ast.fragment] = nodes
			p.read_options(idx)!
			p.ast.options = idx
			break
		}
	}
}

fn (mut p CParser) fragment() ! {
	if p.match_('<') {
		p.element()!
	} else if p.match_('{') {
		p.tag()!
	} else {
		p.text()
	}
}

// ---------------------------------------------------------------------------------------------
// Parser helpers (index.js).

@[inline]
fn (p &CParser) match_(s string) bool {
	if s.len == 1 {
		return p.index < p.src.len && p.src[p.index] == s[0]
	}
	return p.src.len - p.index >= s.len && p.src[p.index..p.index + s.len] == s
}

fn (mut p CParser) eat(s string) bool {
	if p.match_(s) {
		p.index += s.len
		return true
	}
	return false
}

fn (mut p CParser) eat_required(s string) ! {
	if !p.eat(s) {
		return compile_error('expected_token', 'Expected token ${s}', p.index)
	}
}

// is_svelte_whitespace is the compiler's is_whitespace (by UTF-16 code: also 160, 5760, 8192
// to 8202, 8232, 8233, 8239, 8287, 12288, 65279).
fn is_svelte_whitespace(src string, i int) (bool, int) {
	if i >= src.len {
		return false, 0
	}
	c := src[i]
	if c < 0x80 {
		return c == ` ` || (c >= 9 && c <= 13), 1
	}
	cp, n := code_point_at(src, i)
	return is_js_space(cp), n
}

fn (mut p CParser) allow_whitespace() {
	for p.index < p.src.len {
		ok, n := is_svelte_whitespace(p.src, p.index)
		if !ok {
			break
		}
		p.index += n
	}
}

fn (mut p CParser) require_whitespace() ! {
	ok, _ := is_svelte_whitespace(p.src, p.index)
	if !ok {
		return compile_error('expected_whitespace', 'Expected whitespace', p.index)
	}
	p.allow_whitespace()
}

// read_until reads up to the first match of a set of stop strings (each a literal), as
// read_until with a simple regex; unexpected_eof at the end.
fn (mut p CParser) read_until_any(stops []string) !string {
	if p.index >= p.src.len {
		return compile_error('unexpected_eof', 'Unexpected end of input', p.src.len)
	}
	start := p.index
	mut i := start
	for i < p.src.len {
		for s in stops {
			if p.src.len - i >= s.len && p.src[i..i + s.len] == s {
				p.index = i
				return p.src[start..i]
			}
		}
		i++
	}
	p.index = p.src.len
	return p.src[start..]
}

// read_until_ws_slash_gt is read_until(/(\s|\/|>)/).
fn (mut p CParser) read_until_ws_slash_gt() !string {
	if p.index >= p.src.len {
		return compile_error('unexpected_eof', 'Unexpected end of input', p.src.len)
	}
	start := p.index
	mut i := start
	for i < p.src.len {
		c := p.src[i]
		if c == `/` || c == `>` {
			break
		}
		ok, n := is_js_ws(p.src, i)
		if ok {
			break
		}
		i += n
	}
	p.index = i
	return p.src[start..i]
}

// is_js_ws is the regex `\s` at i, and the length of the character.
fn is_js_ws(src string, i int) (bool, int) {
	c := src[i]
	if c < 0x80 {
		return c == ` ` || (c >= 9 && c <= 13), 1
	}
	cp, n := code_point_at(src, i)
	return is_js_space(cp), n
}

// read_until_token_end is read_until(/[\s=/>"']/).
fn (mut p CParser) read_until_token_end() !string {
	if p.index >= p.src.len {
		return compile_error('unexpected_eof', 'Unexpected end of input', p.src.len)
	}
	start := p.index
	mut i := start
	for i < p.src.len {
		c := p.src[i]
		if c == `=` || c == `/` || c == `>` || c == `"` || c == `'` {
			break
		}
		ok, n := is_js_ws(p.src, i)
		if ok {
			break
		}
		i += n
	}
	p.index = i
	return p.src[start..i]
}

// read_identifier is Parser.read_identifier: acorn's identifier characters (astral too).
fn (mut p CParser) read_identifier() !(string, int, int) {
	start := p.index
	mut end := start
	cp, n := code_point_at(p.src, p.index)
	if n > 0 && is_id_start(cp) {
		end += n
		for end < p.src.len {
			c2, n2 := code_point_at(p.src, end)
			if !is_id_part(c2) {
				break
			}
			end += n2
		}
		name := p.src[start..end]
		p.index = end
		if name in reserved_words {
			return compile_error('unexpected_reserved_word', "'${name}' is a reserved word in JavaScript and cannot be used here",
				start)
		}
		return name, start, end
	}
	return '', start, end
}

// is_id_start / is_id_part are acorn's isIdentifierStart/isIdentifierChar.
@[inline]
fn is_id_start(cp u32) bool {
	return acorn.is_identifier_start(int(cp))
}

@[inline]
fn is_id_part(cp u32) bool {
	return acorn.is_identifier_char(int(cp))
}

fn (p &CParser) current() int {
	return p.stack.last()
}

fn (p &CParser) current_type() CType {
	c := p.stack.last()
	return if c < 0 { CType.root } else { p.ast.nodes[c].typ }
}

fn (mut p CParser) pop() {
	p.fragments.pop()
	p.stack.pop()
}

fn (mut p CParser) append(n CNode) int {
	idx := p.ast.add(n)
	f := p.fragments.last()
	p.ast.fragments[f] << idx
	return idx
}

// ---------------------------------------------------------------------------------------------
// Text (state/text.js) and character references (utils/html.js).

fn (mut p CParser) text() {
	start := p.index
	for p.index < p.src.len && p.src[p.index] != `<` && p.src[p.index] != `{` {
		p.index++
	}
	raw := p.src[start..p.index]
	p.append(CNode{
		typ:   .text
		start: start
		end:   p.index
		raw:   raw
		data:  decode_character_references(raw, false)
	})
}

const windows_1252 = [8364, 129, 8218, 402, 8222, 8230, 8224, 8225, 710, 8240, 352, 8249, 338,
	141, 381, 143, 144, 8216, 8217, 8220, 8221, 8226, 8211, 8212, 732, 8482, 353, 8250, 339, 157,
	382, 376]

// entity_index lists, for each first byte, the indexes of the entity names that start with it,
// in order.
const entity_index = build_entity_index()

fn build_entity_index() [][]int {
	mut idx := [][]int{len: 128}
	for k, name in entity_names {
		idx[name[0]] << k
	}
	return idx
}

// decode_character_references is the compiler's decode_character_references: the first
// alternative of the entity regex that matches at each `&` (numeric, then the names in order;
// in attribute values a name without `;` must be followed by a non-word character other than
// `=`).
fn decode_character_references(html string, is_attr bool) string {
	if !html.contains('&') {
		return html
	}
	mut out := []u8{cap: html.len}
	mut i := 0
	for i < html.len {
		c := html[i]
		if c != `&` {
			out << c
			i++
			continue
		}
		mut matched := false
		mut code := i64(0)
		mut second := 0
		mut mend := 0
		j := i + 1
		if j < html.len && html[j] == `#` {
			mut k := j + 1
			if k < html.len && html[k] in [`x`, `X`] && k + 1 < html.len && is_hex(html[k + 1]) {
				k++
				ds := k
				for k < html.len && is_hex(html[k]) {
					k++
				}
				code = parse_int_saturated(html[ds..k], 16)
				matched = true
			} else if k < html.len && html[k].is_digit() {
				ds := k
				for k < html.len && html[k].is_digit() {
					k++
				}
				code = parse_int_saturated(html[ds..k], 10)
				matched = true
			}
			if matched {
				if k < html.len && html[k] == `;` {
					k++
				}
				mend = k
			}
		}
		if !matched && j < html.len && html[j] < 0x80 {
			for e in entity_index[html[j]] {
				name := entity_names[e]
				if html.len - j < name.len || html[j..j + name.len] != name {
					continue
				}
				if is_attr && !name.ends_with(';') {
					after := j + name.len
					if after < html.len && (is_word_char(html[after]) || html[after] == `=`) {
						continue
					}
				}
				matched = true
				code = entity_codes[e]
				second = entity_second_codes[name] or { 0 }
				mend = j + name.len
				break
			}
		}
		if !matched {
			out << c
			i++
			continue
		}
		if second > 0 {
			out << rune(code).str().bytes()
			out << rune(second).str().bytes()
		} else {
			out << rune(validate_code(code, is_attr)).str().bytes()
		}
		i = mend
	}
	return out.bytestr()
}

fn is_hex(c u8) bool {
	return c.is_digit() || (c >= `a` && c <= `f`) || (c >= `A` && c <= `F`)
}

fn is_word_char(c u8) bool {
	return c.is_letter() || c.is_digit() || c == `_`
}

fn parse_int_saturated(digits string, base int) i64 {
	mut v := i64(0)
	for d in digits {
		dv := if d.is_digit() {
			int(d - `0`)
		} else if d >= `a` {
			int(d - `a`) + 10
		} else {
			int(d - `A`) + 10
		}
		v = v * base + dv
		if v > 0x7fffffff {
			return 0x7fffffff
		}
	}
	return v
}

// validate_code replaces the code points HTML does not allow in a numeric character reference.
fn validate_code(code i64, is_attr bool) u32 {
	// A line feed is white space in the content, but counts in an attribute's value.
	if code == 10 && !is_attr {
		return 32
	}
	if code == 0 {
		return 0xfffd
	}
	if code >= 128 && code <= 159 {
		return u32(windows_1252[code - 128])
	}
	if (code >= 55296 && code <= 57343) || code > 0x10ffff {
		return 0xfffd
	}
	return u32(code)
}

// ---------------------------------------------------------------------------------------------
// Expressions (read/expression.js, acorn.js).

// reader is an acorn parser of the template from `at` on. Without `whole`, it takes the place of the
// nodes the one before made.
fn (mut p CParser) reader(at int) &acorn.Parser {
	if !p.whole {
		p.ast.js.clear()
	}
	mut a := acorn.new_parser(p.src, at, p.ts, p.ast.js)
	a.comments_before = p.ast.comments.len
	return a
}

// take gives the template's tree the nodes and the comments of what acorn read.
fn (mut p CParser) take(mut a acorn.Parser, node int) {
	a.add_comments(node)
	for c in a.comments {
		p.ast.comments << CComment{
			block: c.block
			start: c.start
			end:   c.end
			value: acorn.comment_value(p.src, c)
		}
	}
	p.ast.js = unsafe { a.nodes }
}

// js_error is what the compiler makes of an error of acorn: what runs to the end of the source
// is an end of input, not a stray token.
fn (p &CParser) js_error(err IError) IError {
	if err is acorn.SyntaxError {
		if err.pos == p.src.len {
			return compile_error('unexpected_eof', 'Unexpected end of input', p.src.len)
		}
		return compile_error('js_parse_error', err.message, err.pos)
	}
	return err
}

// look_for_typescript notes the TypeScript of an expression that is in the tree.
fn (mut p CParser) look_for_typescript(a &acorn.Parser, node int) {
	if p.retry {
		typescript, type_cast := a.typescript(node)
		p.typescript = p.typescript || typescript
		p.type_cast = p.type_cast || type_cast
	}
}

// expr_of is the CExpr of an expression or a pattern acorn read.
fn (mut p CParser) expr_of(a &acorn.Parser, node int) CExpr {
	typ := a.type_of(node)
	mut e := CExpr{
		typ:      typ
		node:     if p.whole { node } else { -1 }
		start:    a.start_of(node)
		end:      a.end_of(node)
		leading:  a.nodes[node].leading.clone()
		trailing: a.nodes[node].trailing.clone()
	}
	e.kind = match typ {
		'Identifier' {
			ExprKind.identifier
		}
		'SequenceExpression' {
			ExprKind.sequence
		}
		'CallExpression' {
			ExprKind.call
		}
		'ChainExpression' {
			if a.type_of(a.get(node, .expression)) == 'CallExpression' {
				ExprKind.chain_call
			} else {
				ExprKind.other
			}
		}
		'ObjectPattern' {
			ExprKind.object_pattern
		}
		'ArrayPattern' {
			ExprKind.array_pattern
		}
		else {
			ExprKind.other
		}
	}
	match typ {
		'Identifier' {
			e.name = a.text(node, .name)
		}
		'Literal' {
			e.name = a.text(node, .value)
		}
		'SequenceExpression' {
			for item in a.list(node, .expressions) {
				e.elems << p.ast.add_expr(p.expr_of(a, item))
			}
		}
		else {}
	}
	return e
}

// read_expression is read/expression.js.
fn (mut p CParser) read_expression() !int {
	if e := p.read_simple_expression() {
		return p.ast.add_expr(e)
	}
	mut a := p.reader(p.index)
	node := p.read_with_acorn(mut a, false)!
	p.look_for_typescript(a, node)
	return p.ast.add_expr(p.expr_of(a, node))
}

// read_with_acorn reads an expression (`each`: of an `{#each}` block), without its parentheses, and
// moves past it and the comments after it.
fn (mut p CParser) read_with_acorn(mut a acorn.Parser, each bool) !int {
	node := a.parse_expression_at(each) or { return p.js_error(err) }
	p.take(mut a, node)
	p.index = a.end_of(node)
	if p.ast.comments.len > 0 && p.ast.comments.last().end > p.index {
		p.index = p.ast.comments.last().end
	}
	return a.remove_parens(node)
}

// read_simple_expression reads an identifier or a chain `a.b.c` followed by `}`, which most are,
// without acorn.
fn (mut p CParser) read_simple_expression() ?CExpr {
	if p.whole {
		return none
	}
	src := p.src
	mut start := p.index
	for start < src.len && src[start] in [` `, `\t`, `\n`, `\r`] {
		start++
	}
	mut end := word_end(src, start)
	if end < 0 || src[start..end] in reserved_words {
		return none
	}
	mut member := false
	for end < src.len && src[end] == `.` {
		end = word_end(src, end + 1)
		if end < 0 {
			return none
		}
		member = true
	}
	mut after := end
	for after < src.len && src[after] in [` `, `\t`, `\n`, `\r`] {
		after++
	}
	if after >= src.len || src[after] != `}` {
		return none
	}
	p.index = end
	return CExpr{
		kind:  if member { ExprKind.other } else { ExprKind.identifier }
		typ:   if member { 'MemberExpression' } else { 'Identifier' }
		start: start
		end:   end
		name:  if member { '' } else { src[start..end] }
	}
}

// word_end is the end of the identifier at `start`, -1 when there is none.
fn word_end(src string, start int) int {
	cp, n := code_point_at(src, start)
	if n == 0 || !is_id_start(cp) {
		return -1
	}
	mut end := start + n
	for end < src.len {
		c, len := code_point_at(src, end)
		if !is_id_part(c) {
			break
		}
		end += len
	}
	return end
}

// read_pattern is read/context.js: an identifier (with an optional type annotation) or a
// `{…}`/`[…]` pattern.
fn (mut p CParser) read_pattern() !int {
	mut ex := CExpr{}
	name, s, e := p.read_identifier()!
	if name != '' {
		ex = CExpr{
			kind:  .identifier
			typ:   'Identifier'
			start: s
			end:   e
			name:  name
			names: [name]
		}
	} else {
		if !p.match_('{') && !p.match_('[') {
			return compile_error('expected_pattern', 'Expected identifier or destructure pattern',
				p.index)
		}
		mut a := p.reader(p.index)
		node := a.parse_pattern_at() or { return p.js_error(err) }
		p.take(mut a, node)
		p.look_for_typescript(a, node)
		ex = p.expr_of(a, node)
		mut ids := []int{}
		a.binding_names(node, mut ids)
		ex.names = ids.map(a.text(it, .name))
		p.index = ex.end
	}
	start := p.index
	p.allow_whitespace()
	if p.ts && p.match_(':') {
		mut a := p.reader(p.index)
		node := a.parse_type_annotation_at() or { return p.js_error(err) }
		p.take(mut a, node)
		p.typescript = true
		p.index = a.end_of(node)
		ex.ann_start = start
		ex.ann_end = p.index
		if name == '' {
			ex.end = p.index
			if p.whole {
				p.ast.js[ex.node].end = p.index
			}
		}
	} else {
		p.index = start
	}
	return p.ast.add_expr(ex)
}

// declarator_end is get_declarator_end: the parser is past the parentheses around the value of a
// `{@const}`, which ends at `init_end` without them, and past the comments after them, which are not
// of the declarator.
fn (p &CParser) declarator_end(init_end int) int {
	comments := p.ast.comments
	mut end := p.index
	mut i := comments.len - 1
	for end > init_end {
		for i >= 0 && comments[i].end > end {
			i--
		}
		if i >= 0 && comments[i].end == end && comments[i].start >= init_end {
			end = comments[i].start
			continue
		}
		before := init_end + js_trim_end_len(p.src[init_end..end])
		if before == end {
			break
		}
		end = before
	}
	return end
}

// discard_comments forgets the comments from `index` on, when the parser goes back to read them again.
fn (mut p CParser) discard_comments(index int) {
	for p.ast.comments.len > 0 && p.ast.comments.last().start >= index {
		p.ast.comments.pop()
	}
}

// ---------------------------------------------------------------------------------------------
// Elements (state/element.js).

const root_only_meta_tags = ['svelte:head', 'svelte:options', 'svelte:window', 'svelte:document',
	'svelte:body']

const meta_tag_names = ['svelte:head', 'svelte:options', 'svelte:window', 'svelte:document',
	'svelte:body', 'svelte:element', 'svelte:component', 'svelte:self', 'svelte:fragment',
	'svelte:boundary']

const meta_tag_types = [CType.svelte_head, .svelte_options, .svelte_window, .svelte_document,
	.svelte_body, .svelte_element, .svelte_component, .svelte_self, .svelte_fragment, .svelte_boundary]

const void_element_names = ['area', 'base', 'br', 'col', 'command', 'embed', 'hr', 'img', 'input',
	'keygen', 'link', 'meta', 'param', 'source', 'track', 'wbr']

fn is_void(name string) bool {
	return name in void_element_names || jsregexp.lower_case(name) == '!doctype'
}

// closing_tag_omitted is html-tree-validation.js closing_tag_omitted.
fn closing_tag_omitted(current string, next string) bool {
	direct := match current {
		'li' { ['li'] }
		'thead', 'tbody' { ['tbody', 'tfoot'] }
		'tfoot' { ['tbody'] }
		'tr' { ['tr', 'tbody'] }
		'td', 'th' { ['td', 'th', 'tr'] }
		else { []string{} }
	}
	if direct.len > 0 {
		return next in direct
	}
	descendant := match current {
		'dt', 'dd' {
			['dt', 'dd']
		}
		'p' {
			['address', 'article', 'aside', 'blockquote', 'div', 'dl', 'fieldset', 'footer', 'form',
				'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'header', 'hgroup', 'hr', 'main', 'menu', 'nav',
				'ol', 'p', 'pre', 'section', 'table', 'ul']
		}
		'rt', 'rp' {
			['rt', 'rp']
		}
		'optgroup' {
			['optgroup']
		}
		'option' {
			['option', 'optgroup']
		}
		else {
			return false
		}
	}
	return next in descendant
}

// is_valid_element_name: `^![a-zA-Z]+$`, `^[a-zA-Z][a-zA-Z0-9]*:[a-zA-Z][a-zA-Z0-9-]*[a-zA-Z0-9]$`
// or REGEX_VALID_TAG_NAME.
fn is_valid_element_name(name string) bool {
	if name.len > 1 && name[0] == `!` {
		mut ok := true
		for c in name[1..] {
			if !c.is_letter() {
				ok = false
				break
			}
		}
		if ok {
			return true
		}
	}
	if colon := name.index(':') {
		pre := name[..colon]
		post := name[colon + 1..]
		if pre.len > 0 && pre[0].is_letter() && pre.bytes().all(it.is_alnum()) && post.len >= 2
			&& post[0].is_letter() && post[post.len - 1].is_alnum()
			&& post.bytes().all(it.is_alnum() || it == `-`) {
			return true
		}
	}
	// REGEX_VALID_TAG_NAME: [a-zA-Z][a-zA-Z0-9]* then optionally `-` and name characters.
	if name.len == 0 || !name[0].is_letter() {
		return false
	}
	mut i := 1
	for i < name.len && name[i].is_alnum() {
		i++
	}
	if i == name.len {
		return true
	}
	if name[i] != `-` {
		return false
	}
	i++
	for i < name.len {
		cp, n := code_point_at(name, i)
		ok := (cp < 0x80 && (u8(cp).is_alnum() || u8(cp) in [`.`, `-`, `_`])) || cp == 0xb7
			|| (cp >= 0xc0 && cp <= 0xd6) || (cp >= 0xd8 && cp <= 0xf6)
			|| (cp >= 0xf8 && cp <= 0x37d) || (cp >= 0x37f && cp <= 0x1fff)
			|| (cp >= 0x200c && cp <= 0x200d) || (cp >= 0x203f && cp <= 0x2040)
			|| (cp >= 0x2070 && cp <= 0x218f) || (cp >= 0x2c00 && cp <= 0x2fef)
			|| (cp >= 0x3001 && cp <= 0xd7ff) || (cp >= 0xf900 && cp <= 0xfdcf)
			|| (cp >= 0xfdf0 && cp <= 0xfffd) || (cp >= 0x10000 && cp <= 0xeffff)
		if !ok {
			return false
		}
		i += n
	}
	return true
}

const component_name_pattern = r'^(?:\p{Lu}[$\u200c\u200d\p{ID_Continue}.]*|\p{ID_Start}[$\u200c\u200d\p{ID_Continue}]*(?:\.[$\u200c\u200d\p{ID_Continue}]+)+)$'

// is_valid_component_name is regex_valid_component_name: an upper-case letter then identifier
// characters and dots, or identifier segments joined by dots (at least two).
fn is_valid_component_name(name string) bool {
	if name.bytes().any(it >= 0x80) {
		regex := jsregexp.js_regex_new(component_name_pattern, 'u') or { return false }
		return regex.test(estree.utf16_units(name)) or { false }
	}
	if name == '' || !name.bytes().all(it.is_alnum() || it in [`$`, `_`, `.`]) {
		return false
	}
	return name[0].is_capital() || (name[0].is_letter() && name.contains('.')
		&& !name.contains('..') && !name.ends_with('.'))
}

fn (p &CParser) parent_is_head() bool {
	mut i := p.stack.len
	for i > 0 {
		i--
		idx := p.stack[i]
		if idx < 0 {
			continue
		}
		t := p.ast.nodes[idx].typ
		if t == .svelte_head {
			return true
		}
		if t == .regular_element || t == .component {
			return false
		}
	}
	return false
}

fn (p &CParser) parent_is_shadowroot_template() bool {
	mut i := p.stack.len
	for i > 0 {
		i--
		idx := p.stack[i]
		if idx < 0 {
			continue
		}
		n := p.ast.nodes[idx]
		if n.typ == .regular_element {
			for a in n.attributes {
				an := p.ast.nodes[a]
				if an.typ == .attribute && an.name == 'shadowrootmode' {
					return true
				}
			}
		}
	}
	return false
}

fn (mut p CParser) element() ! {
	start := p.index
	p.index++
	mut parent := p.current()
	if p.eat('!--') {
		data := p.read_until_any(['-->'])!
		p.eat_required('-->')!
		p.append(CNode{
			typ:   .comment
			start: start
			end:   p.index
			data:  data
		})
		return
	}
	if p.eat('/') {
		name := p.read_until_ws_slash_gt()!
		p.allow_whitespace()
		p.eat_required('>')!
		if is_void(name) {
			return compile_error('void_element_invalid_content', 'Void elements cannot have children or closing tags',
				start)
		}
		for {
			pn := if parent < 0 {
				CNode{
					typ: .root
				}
			} else {
				p.ast.nodes[parent]
			}
			if pn.typ.is_element() && pn.name == name {
				break
			}
			if pn.typ == .regular_element {
				if !p.has_auto || p.auto_tag != name {
					frag := p.ast.fragments[pn.fragment]
					p.ast.warnings << CWarning{
						code:  'element_implicitly_closed'
						start: pn.start
						end:   if frag.len > 0 { p.ast.nodes[frag[0]].start } else { start }
						args:  ['</${name}>', '</${pn.name}>']
					}
				}
			}
			if pn.typ != .regular_element {
				if p.has_auto && p.auto_tag == name {
					return compile_error('element_invalid_closing_tag_autoclosed', '`</${name}>` attempted to close element that was already automatically closed by `<${p.auto_reason}>` (cannot nest `<${p.auto_reason}>` inside `<${name}>`)',
						start)
				}
				return compile_error('element_invalid_closing_tag', '`</${name}>` attempted to close an element that was not open',
					start)
			}
			p.ast.nodes[parent].end = start
			p.pop()
			parent = p.current()
		}
		p.ast.nodes[parent].end = p.index
		p.pop()
		if p.has_auto && p.stack.len < p.auto_depth {
			p.has_auto = false
		}
		return
	}
	name_start := p.index
	name := p.read_until_ws_slash_gt()!
	if name.starts_with('svelte:') && name !in meta_tag_names {
		return compile_error('svelte_meta_invalid_tag', 'Valid `<svelte:...>` tag names are ${js_list(meta_tag_names)}',
			name_start)
	}
	if !is_valid_element_name(name) && !is_valid_component_name(name) {
		return compile_error('tag_invalid_name', 'Expected a valid element or component name. Components must have a valid variable name or dot notation expression',
			name_start)
	}
	parent_type := p.current_type()
	if name in root_only_meta_tags {
		if name in p.meta_tags {
			return compile_error('svelte_meta_duplicate', 'A component can only have one `<${name}>` element',
				start)
		}
		if parent_type != .root {
			return compile_error('svelte_meta_invalid_placement', '`<${name}>` tags cannot be inside elements or blocks',
				start)
		}
		p.meta_tags[name] = true
	}
	mi := meta_tag_names.index(name)
	typ := if mi >= 0 {
		meta_tag_types[mi]
	} else if is_valid_component_name(name) {
		CType.component
	} else if name == 'title' && p.parent_is_head() {
		CType.title_element
	} else if name == 'slot' && !p.parent_is_shadowroot_template() {
		CType.slot_element
	} else {
		CType.regular_element
	}
	mut el := CNode{
		typ:      typ
		start:    start
		end:      -1
		name:     name
		fragment: p.ast.new_fragment()
	}
	p.allow_whitespace()
	if parent >= 0 && p.ast.nodes[parent].typ == .regular_element
		&& closing_tag_omitted(p.ast.nodes[parent].name, name) {
		pfrag := p.ast.fragments[p.ast.nodes[parent].fragment]
		p.ast.warnings << CWarning{
			code:  'element_implicitly_closed'
			start: p.ast.nodes[parent].start
			end:   if pfrag.len > 0 { p.ast.nodes[pfrag[0]].start } else { start }
			args:  ['<${name}>', '</${p.ast.nodes[parent].name}>']
		}
		p.ast.nodes[parent].end = start
		p.pop()
		p.auto_tag = p.ast.nodes[parent].name
		p.auto_reason = name
		p.auto_depth = p.stack.len
		p.has_auto = true
	}
	mut unique_names := []string{}
	current := p.current()
	top_script_or_style := (name == 'script' || name == 'style') && current < 0
	for {
		attr := if top_script_or_style {
			p.read_static_attribute()!
		} else {
			p.read_attribute()!
		}
		if attr < 0 {
			break
		}
		an := p.ast.nodes[attr]
		if an.typ in [.attribute, .bind_directive, .style_directive, .class_directive] {
			t := if an.typ == .bind_directive { CType.attribute } else { an.typ }
			key := '${int(t)}:${an.name}'
			if key in unique_names {
				return compile_error('attribute_duplicate', 'Attributes need to be unique',
					an.start)
			} else if an.name != 'this' {
				unique_names << key
			}
		}
		el.attributes << attr
		p.allow_whitespace()
	}
	if el.typ == .svelte_component {
		mut found := -1
		for k, a in el.attributes {
			if p.ast.nodes[a].typ == .attribute && p.ast.nodes[a].name == 'this' {
				found = k
				break
			}
		}
		if found < 0 {
			return compile_error('svelte_component_missing_this', "`<svelte:component>` must have a 'this' attribute",
				start)
		}
		def := el.attributes[found]
		el.attributes.delete(found)
		dn := p.ast.nodes[def]
		if !p.is_expression_attribute(dn) {
			return compile_error('svelte_component_invalid_this', 'Invalid component definition — must be an `{expression}`',
				dn.start)
		}
		el.expression = p.attribute_expression(dn)
	}
	if el.typ == .svelte_element {
		mut found := -1
		for k, a in el.attributes {
			if p.ast.nodes[a].typ == .attribute && p.ast.nodes[a].name == 'this' {
				found = k
				break
			}
		}
		if found < 0 {
			return compile_error('svelte_element_missing_this', "`<svelte:element>` must have a 'this' attribute with a value",
				start)
		}
		def := el.attributes[found]
		el.attributes.delete(found)
		dn := p.ast.nodes[def]
		if dn.value_kind == .true_ {
			return compile_error('svelte_element_missing_this', "`<svelte:element>` must have a 'this' attribute with a value",
				dn.start)
		}
		if !p.is_expression_attribute(dn) {
			p.ast.warnings << CWarning{
				code:  'svelte_element_invalid_this'
				start: dn.start
				end:   dn.end
			}
			chunk := p.ast.nodes[dn.value[0]]
			if chunk.typ == .text {
				el.expression = p.ast.add_expr(CExpr{
					kind:      .literal
					start:     chunk.start
					end:       chunk.end
					raw:       "'${chunk.raw}'"
					name:      chunk.data
					synthetic: true
				})
			} else {
				el.expression = chunk.expression
			}
		} else {
			el.expression = p.attribute_expression(dn)
		}
	}
	if top_script_or_style {
		p.eat_required('>')!
		if name == 'script' {
			script := p.read_script(start, el.attributes)!
			sn := p.ast.nodes[script]
			if sn.script_module {
				if p.ast.module >= 0 {
					return compile_error('script_duplicate', 'A component can have a single top-level `<script>` element and/or a single top-level `<script module>` element',
						start)
				}
				p.ast.module = script
			} else {
				if p.ast.instance >= 0 {
					return compile_error('script_duplicate', 'A component can have a single top-level `<script>` element and/or a single top-level `<script module>` element',
						start)
				}
				p.ast.instance = script
			}
		} else {
			style := p.read_style(start, el.attributes)!
			if p.ast.css >= 0 {
				return compile_error('style_duplicate', 'A component can have a single top-level `<style>` element',
					start)
			}
			p.ast.css = style
		}
		return
	}
	idx := p.append(el)
	self_closing := p.eat('/') || is_void(name)
	p.eat_required('>')!
	if self_closing {
		p.ast.nodes[idx].end = p.index
	} else if name == 'textarea' {
		nodes := p.read_sequence_textarea()!
		p.ast.fragments[p.ast.nodes[idx].fragment] = nodes
		p.read_closing_textarea()
		p.ast.nodes[idx].end = p.index
	} else if name == 'script' || name == 'style' {
		cstart := p.index
		close_tag := '</${name}>'
		close_index := p.src.index_after(close_tag, p.index) or { -1 }
		cend := if close_index == -1 { p.src.len } else { close_index }
		data := p.src[cstart..cend]
		p.index = cend
		text := p.ast.add(CNode{
			typ:   .text
			start: cstart
			end:   cend
			data:  data
			raw:   data
		})
		p.ast.fragments[p.ast.nodes[idx].fragment] << text
		p.eat_required(close_tag)!
		p.ast.nodes[idx].end = p.index
	} else {
		p.stack << idx
		p.fragments << p.ast.nodes[idx].fragment
	}
}

fn js_list(items []string) string {
	if items.len == 1 {
		return items[0]
	}
	if items.len == 2 {
		return '${items[0]} or ${items[1]}'
	}
	return '${items[..items.len - 1].join(', ')} or ${items.last()}'
}

// is_expression_attribute: an Attribute whose value is one ExpressionTag (alone, or the only
// item of an array).
fn (p &CParser) is_expression_attribute(n CNode) bool {
	if n.typ != .attribute {
		return false
	}
	if n.value_kind == .node {
		return true
	}
	return n.value_kind == .array && n.value.len == 1
		&& p.ast.nodes[n.value[0]].typ == .expression_tag
}

fn (p &CParser) attribute_expression(n CNode) int {
	return p.ast.nodes[n.value[0]].expression
}

// read_closing_textarea reads /<\/textarea(\s[^>]*)?>/iy.
fn (mut p CParser) closing_textarea_at(i int) int {
	if p.src.len - i < 10 || ascii_lower(p.src[i..i + 10]) != '</textarea' {
		return -1
	}
	mut k := i + 10
	if k < p.src.len && p.src[k] == `>` {
		return k + 1
	}
	ok, _ := is_js_ws(p.src, k)
	if k < p.src.len && ok {
		gt := p.src.index_after('>', k) or { return -1 }
		return gt + 1
	}
	return -1
}

fn (mut p CParser) read_closing_textarea() {
	e := p.closing_textarea_at(p.index)
	if e >= 0 {
		p.index = e
	}
}

fn (mut p CParser) read_sequence_textarea() ![]int {
	return p.read_sequence(fn (mut p CParser) bool {
		return p.closing_textarea_at(p.index) >= 0
	}, 'inside <textarea>')
}

fn (mut p CParser) read_static_attribute() !int {
	start := p.index
	name := p.read_until_token_end()!
	if name == '' {
		return -1
	}
	mut kind := AttrValue.true_
	mut value := []int{}
	if p.eat('=') {
		p.allow_whitespace()
		// /(?:"([^"]*)"|'([^'])*'|([^>\s]+))/y
		mut raw := ''
		if p.index < p.src.len && p.src[p.index] == `"` {
			e := p.src.index_after('"', p.index + 1) or { -1 }
			if e >= 0 {
				raw = p.src[p.index..e + 1]
			}
		} else if p.index < p.src.len && p.src[p.index] == `'` {
			e := p.src.index_after("'", p.index + 1) or { -1 }
			if e >= 0 {
				raw = p.src[p.index..e + 1]
			}
		}
		if raw == '' {
			mut e := p.index
			for e < p.src.len && p.src[e] != `>` {
				ok, n := is_js_ws(p.src, e)
				if ok {
					break
				}
				e += n
			}
			raw = p.src[p.index..e]
		}
		if raw == '' {
			return compile_error('expected_attribute_value', 'Expected attribute value',
				p.index)
		}
		p.index += raw.len
		quoted := raw[0] == `"` || raw[0] == `'`
		inner := if quoted { raw[1..raw.len - 1] } else { raw }
		t := p.ast.add(CNode{
			typ:   .text
			start: p.index - inner.len - if quoted { 1 } else { 0 }
			end:   if quoted { p.index - 1 } else { p.index }
			raw:   inner
			data:  decode_character_references(inner, true)
		})
		kind = .array
		value = [t]
	}
	if p.index < p.src.len && (p.src[p.index] == `"` || p.src[p.index] == `'`) {
		return compile_error('expected_token', 'Expected token =', p.index)
	}
	return p.ast.add(CNode{
		typ:        .attribute
		start:      start
		end:        p.index
		name:       name
		value_kind: kind
		value:      value
	})
}

fn (mut p CParser) read_comment() ?CComment {
	start := p.index
	if p.eat('//') {
		if p.index >= p.src.len {
			// read_until at the end throws unexpected_eof; reported by the caller.
			return none
		}
		e := p.src.index_after('\n', p.index) or { p.src.len }
		value := p.src[p.index..e]
		p.index = e
		return CComment{
			block: false
			start: start
			end:   e
			value: value
		}
	}
	if p.eat('/*') {
		e := p.src.index_after('*/', p.index) or { p.src.len }
		value := p.src[p.index..e]
		p.index = e
		p.eat('*/')
		return CComment{
			block: true
			start: start
			end:   p.index
			value: value
		}
	}
	return none
}

fn get_directive_type(name string) ?CType {
	return match name {
		'use' { CType.use_directive }
		'animate' { CType.animate_directive }
		'bind' { CType.bind_directive }
		'class' { CType.class_directive }
		'style' { CType.style_directive }
		'on' { CType.on_directive }
		'let' { CType.let_directive }
		'in', 'out', 'transition' { CType.transition_directive }
		else { none }
	}
}

fn (mut p CParser) read_attribute() !int {
	for {
		c := p.read_comment() or { break }
		p.ast.comments << c
		p.allow_whitespace()
	}
	start := p.index
	if p.eat('{') {
		p.allow_whitespace()
		if p.eat('@attach') {
			p.require_whitespace()!
			ex := p.read_expression()!
			p.allow_whitespace()
			p.eat_required('}')!
			return p.ast.add(CNode{
				typ:        .attach_tag
				start:      start
				end:        p.index
				expression: ex
			})
		}
		if p.eat('...') {
			ex := p.read_expression()!
			p.allow_whitespace()
			p.eat_required('}')!
			return p.ast.add(CNode{
				typ:        .spread_attribute
				start:      start
				end:        p.index
				expression: ex
			})
		}
		name, s, e := p.read_identifier()!
		if name == '' {
			return compile_error('attribute_empty_shorthand', 'Attribute shorthand cannot be empty',
				start)
		}
		p.allow_whitespace()
		p.eat_required('}')!
		ex := p.ast.add_expr(CExpr{
			kind:  .identifier
			typ:   'Identifier'
			start: s
			end:   e
			name:  name
		})
		tag := p.ast.add(CNode{
			typ:        .expression_tag
			start:      s
			end:        e
			expression: ex
		})
		return p.ast.add(CNode{
			typ:        .attribute
			start:      start
			end:        p.index
			name:       name
			value_kind: .node
			value:      [tag]
		})
	}
	name := p.read_until_token_end()!
	if name == '' {
		return -1
	}
	mut end := p.index
	p.allow_whitespace()
	colon := name.index(':') or { -1 }
	dtype := if colon >= 0 { get_directive_type(name[..colon]) } else { none }
	mut kind := AttrValue.true_
	mut value := []int{}
	if p.eat('=') {
		p.allow_whitespace()
		if p.match_('/>') {
			cs := p.index
			p.index++
			value = [
				p.ast.add(CNode{
					typ:   .text
					start: cs
					end:   cs + 1
					raw:   '/'
					data:  '/'
				}),
			]
			kind = .array
			end = p.index
		} else {
			kind, value = p.read_attribute_value()!
			end = p.index
		}
	} else if p.index < p.src.len && (p.src[p.index] == `"` || p.src[p.index] == `'`) {
		return compile_error('expected_token', 'Expected token =', p.index)
	}
	if t := dtype {
		parts := name[colon + 1..].split('|')
		directive_name := parts[0]
		modifiers := parts[1..].clone()
		if directive_name == '' {
			return compile_error('directive_missing_name', '`${name}` name cannot be empty',
				start)
		}
		if t == .style_directive {
			return p.ast.add(CNode{
				typ:        t
				start:      start
				end:        end
				name:       directive_name
				modifiers:  modifiers
				value_kind: kind
				value:      value
			})
		}
		mut expression := -1
		if kind != .true_ && value.len > 0 {
			first := p.ast.nodes[value[0]]
			contains_text := value.len > 1 || first.typ == .text
			if contains_text {
				return compile_error('directive_invalid_value', 'Directive value must be a JavaScript expression enclosed in curly braces',
					first.start)
			}
			expression = first.expression
		}
		mut d := CNode{
			typ:        t
			start:      start
			end:        end
			name:       directive_name
			modifiers:  modifiers
			expression: expression
		}
		if t == .transition_directive {
			dir := name[..colon]
			d.intro = dir == 'in' || dir == 'transition'
			d.outro = dir == 'out' || dir == 'transition'
		}
		if (t == .bind_directive || t == .class_directive) && expression < 0 {
			d.expression = p.ast.add_expr(CExpr{
				kind:      .identifier
				start:     start + colon + 1
				end:       end
				name:      directive_name
				synthetic: true
			})
		}
		return p.ast.add(d)
	}
	return p.ast.add(CNode{
		typ:        .attribute
		start:      start
		end:        end
		name:       name
		value_kind: kind
		value:      value
	})
}

fn (mut p CParser) read_attribute_value() !(AttrValue, []int) {
	quote := if p.eat("'") {
		u8(`'`)
	} else if p.eat('"') {
		u8(`"`)
	} else {
		u8(0)
	}
	if quote != 0 && p.eat(quote.ascii_str()) {
		t := p.ast.add(CNode{
			typ:   .text
			start: p.index - 1
			end:   p.index - 1
		})
		return AttrValue.array, [t]
	}
	value := p.read_value_sequence(quote) or {
		if err is CompileError && err.code == 'js_parse_error' && err.pos > 0
			&& p.src.len > err.pos && p.src[err.pos - 1..err.pos + 1] == '/>' {
			// acorn's "Unterminated regular expression" of the `/>` of the tag.
			return compile_error('expected_token', 'Expected token ${if quote != 0 {
				quote.ascii_str()
			} else {
				'}'
			}}', err.pos)
		}
		return err
	}
	if value.len == 0 && quote == 0 {
		return compile_error('expected_attribute_value', 'Expected attribute value', p.index)
	}
	if quote != 0 {
		p.index++
	}
	if quote != 0 || value.len > 1 || p.ast.nodes[value[0]].typ == .text {
		return AttrValue.array, value
	}
	return AttrValue.node, value
}

fn (mut p CParser) read_value_sequence(quote u8) ![]int {
	if quote == 0 {
		return p.read_sequence(fn (mut p CParser) bool {
			if p.match_('/>') {
				return true
			}
			if p.index >= p.src.len {
				return false
			}
			c := p.src[p.index]
			ok, _ := is_js_ws(p.src, p.index)
			return ok || c in [`"`, `'`, `=`, `<`, `>`, `\``]
		}, 'in attribute value')
	}
	if quote == `"` {
		return p.read_sequence(fn (mut p CParser) bool {
			return p.index < p.src.len && p.src[p.index] == `"`
		}, 'in attribute value')
	}
	return p.read_sequence(fn (mut p CParser) bool {
		return p.index < p.src.len && p.src[p.index] == `'`
	}, 'in attribute value')
}

fn (mut p CParser) read_sequence(done fn (mut p CParser) bool, location string) ![]int {
	mut chunk_start := p.index
	mut chunks := []int{}
	for p.index < p.src.len {
		index := p.index
		if done(mut p) {
			if p.index > chunk_start {
				raw := p.src[chunk_start..p.index]
				chunks << p.ast.add(CNode{
					typ:   .text
					start: chunk_start
					end:   p.index
					raw:   raw
					data:  decode_character_references(raw, true)
				})
			}
			return chunks
		} else if p.eat('{') {
			if p.match_('#') {
				i := p.index - 1
				p.index++
				nm := p.read_lower_name()
				return compile_error('block_invalid_placement', '{#${nm} ...} block cannot be ${location}',
					i)
			} else if p.match_('@') {
				i := p.index - 1
				p.index++
				nm := p.read_lower_name()
				return compile_error('tag_invalid_placement', '{@${nm} ...} tag cannot be ${location}',
					i)
			}
			if p.index - 1 > chunk_start {
				raw := p.src[chunk_start..p.index - 1]
				chunks << p.ast.add(CNode{
					typ:   .text
					start: chunk_start
					end:   p.index - 1
					raw:   raw
					data:  decode_character_references(raw, true)
				})
			}
			p.allow_whitespace()
			ex := p.read_expression()!
			p.allow_whitespace()
			p.eat_required('}')!
			chunks << p.ast.add(CNode{
				typ:        .expression_tag
				start:      index
				end:        p.index
				expression: ex
			})
			chunk_start = p.index
		} else {
			p.index++
		}
	}
	return compile_error('unexpected_eof', 'Unexpected end of input', p.src.len)
}

// read_lower_name is read_until(/[^a-z]/).
fn (mut p CParser) read_lower_name() string {
	start := p.index
	for p.index < p.src.len && p.src[p.index] >= `a` && p.src[p.index] <= `z` {
		p.index++
	}
	return p.src[start..p.index]
}

// read_script is read/script.js (without `whole` the content is blank: no JavaScript to parse).
fn (mut p CParser) read_script(start int, attributes []int) !int {
	script_start := p.index
	// read_until(/<\/script\s*>/)
	mut i := p.index
	mut close_start := -1
	mut close_end := -1
	for i < p.src.len {
		if p.src[i] == `<` && at_(p.src, i, '</script') {
			mut k := i + 8
			for k < p.src.len {
				ok, n := is_js_ws(p.src, k)
				if !ok {
					break
				}
				k += n
			}
			if k < p.src.len && p.src[k] == `>` {
				close_start = i
				close_end = k + 1
				break
			}
		}
		i++
	}
	if close_start < 0 {
		return compile_error('element_unclosed', '`<script>` was left open', p.src.len)
	}
	p.index = close_end
	mut program := -1
	if p.whole {
		mut a := acorn.new_parser(p.src[..close_start], script_start, p.ts, p.ast.js)
		a.var_only = p.ast.var_only
		a.comments_before = p.ast.comments.len
		program = a.parse_program() or {
			if err is acorn.SyntaxError {
				return compile_error('js_parse_error', err.message, err.pos)
			}
			return err
		}
		p.take(mut a, program)
		p.look_for_typescript(a, program)
	}
	mut module := false
	for a in attributes {
		an := p.ast.nodes[a]
		if an.name in ['server', 'client', 'worker', 'test', 'default'] {
			return compile_error('script_reserved_attribute', 'The `${an.name}` attribute is reserved and cannot be used',
				an.start)
		}
		if an.name !in ['context', 'generics', 'lang', 'module'] {
			p.ast.warnings << CWarning{
				code:  'script_unknown_attribute'
				start: an.start
				end:   an.end
			}
		}
		if an.name == 'module' {
			if an.value_kind != .true_ {
				return compile_error('script_invalid_attribute_value', 'If the `${an.name}` attribute is supplied, it must be a boolean attribute',
					an.start)
			}
			module = true
		}
		if an.name == 'context' {
			if an.value_kind == .true_ || an.value.len != 1
				|| p.ast.nodes[an.value[0]].typ != .text {
				return compile_error('script_invalid_context', 'If the context attribute is supplied, its value must be "module"',
					an.start)
			}
			if p.ast.nodes[an.value[0]].data != 'module' {
				return compile_error('script_invalid_context', 'If the context attribute is supplied, its value must be "module"',
					an.start)
			}
			module = true
		}
	}
	return p.ast.add(CNode{
		typ:           .script
		start:         start
		end:           p.index
		attributes:    attributes
		script_module: module
		content_start: script_start
		content_end:   close_start
		program:       program
	})
}

// read_style is read/style.js for a blank content: everything up to `</style`, then `\s*>`. The content
// a component has with `whole` is svelte_compiler's to parse (css_parse.v).
fn (mut p CParser) read_style(start int, attributes []int) !int {
	content_start := p.index
	// The content is blank (svelte-eslint-parser blanks it); whitespace up to `</style`.
	for p.index < p.src.len && !p.match_('</style') {
		if p.whole {
			p.index++
			continue
		}
		ok, n := is_js_ws(p.src, p.index)
		if !ok {
			// Not blank (a <style> the splitter did not take): the CSS parser would read it;
			// what it says is not ported.
			return compile_error('css_expected_identifier', 'Expected a valid CSS identifier',
				p.index)
		}
		p.index += n
	}
	content_end := p.index
	p.eat_required('</style')!
	for p.index < p.src.len {
		ok, n := is_js_ws(p.src, p.index)
		if !ok {
			break
		}
		p.index += n
	}
	if p.index < p.src.len && p.src[p.index] == `>` {
		p.index++
	}
	return p.ast.add(CNode{
		typ:           .style_sheet
		start:         start
		end:           p.index
		attributes:    attributes
		content_start: content_start
		content_end:   content_end
	})
}

// read_options is read/options.js (the checks that can fail on the attributes).
fn (mut p CParser) read_options(idx int) ! {
	n := p.ast.nodes[idx]
	for a in n.attributes {
		an := p.ast.nodes[a]
		if an.typ != .attribute {
			return compile_error('svelte_options_invalid_attribute', '`<svelte:options>` can only receive static attributes',
				an.start)
		}
		match an.name {
			'runes', 'immutable', 'preserveWhitespace', 'accessors' {
				v := p.boolean_value(an)!
				if an.name == 'runes' {
					p.ast.nodes[idx].runes = v
					p.ast.nodes[idx].has_runes = true
				}
			}
			'tag' {
				return compile_error('svelte_options_deprecated_tag', '"tag" option is deprecated — use "customElement" instead',
					an.start)
			}
			'customRenderer' {
				if !p.is_string_or_null(an) {
					return compile_error('svelte_options_invalid_attribute_value', 'Value must be a string or null, if specified',
						an.start)
				}
			}
			'customElement' {
				if an.value_kind == .true_ {
					return compile_error('svelte_options_invalid_customelement', '"customElement" must be a string literal defining a valid custom element name or an object of the form { tag?: string; shadow?: "open" | "none" | `ShadowRootInit`; props?: { [key: string]: { attribute?: string; reflect?: boolean; type: .. } } }',
						an.start)
				}
			}
			'namespace' {
				v := p.static_text(an) or { '' }
				if v !in ['http://www.w3.org/2000/svg', 'http://www.w3.org/1998/Math/MathML', 'html',
					'mathml', 'svg'] {
					return compile_error('svelte_options_invalid_attribute_value', 'Value must be "html", "mathml" or "svg", if specified',
						an.start)
				}
			}
			'css' {
				v := p.static_text(an) or { '' }
				if v != 'injected' {
					return compile_error('svelte_options_invalid_attribute_value', 'Value must be "injected", if specified',
						an.start)
				}
			}
			else {
				return compile_error('svelte_options_unknown_attribute', "`<svelte:options>` unknown attribute '${an.name}'",
					an.start)
			}
		}
	}
	nodes := p.ast.fragments[n.fragment]
	if nodes.len > 0 {
		return compile_error('svelte_meta_invalid_content', '<${n.name}> cannot have children',
			p.ast.nodes[nodes[0]].start)
	}
}

// is_string_or_null: a value `customRenderer` takes (text, or a string or `null` in braces).
fn (p &CParser) is_string_or_null(an CNode) bool {
	if an.value_kind == .true_ || an.value.len != 1 {
		return false
	}
	chunk := p.ast.nodes[an.value[0]]
	if chunk.typ == .text {
		return true
	}
	return p.literal_text(chunk.expression) == 'null' || p.is_string_literal(chunk.expression)
}

// literal_text is the text of a Literal, '' for any other expression.
fn (p &CParser) literal_text(expression int) string {
	ex := p.ast.exprs[expression]
	return if ex.typ == 'Literal' { p.src[ex.start..ex.end] } else { '' }
}

fn (p &CParser) is_string_literal(expression int) bool {
	text := p.literal_text(expression)
	return text != '' && text[0] in [`'`, `"`]
}

// static_text is get_static_value for a text value.
fn (p &CParser) static_text(an CNode) ?string {
	if an.value_kind == .array && an.value.len == 1 && p.ast.nodes[an.value[0]].typ == .text {
		return p.ast.nodes[an.value[0]].data
	}
	if an.value_kind != .true_ && an.value.len == 1 {
		expression := p.ast.nodes[an.value[0]].expression
		if p.is_string_literal(expression) {
			return p.ast.exprs[expression].name
		}
	}
	return none
}

// boolean_value is get_boolean_value: `true`, `{true}` or `{false}`.
fn (p &CParser) boolean_value(an CNode) !bool {
	if an.value_kind == .true_ {
		return true
	}
	if an.value.len == 1 && p.ast.nodes[an.value[0]].typ == .expression_tag {
		text := p.literal_text(p.ast.nodes[an.value[0]].expression)
		if text == 'true' {
			return true
		}
		if text == 'false' {
			return false
		}
	}
	return compile_error('svelte_options_invalid_attribute_value', 'Value must be true or false, if specified',
		an.start)
}

// ---------------------------------------------------------------------------------------------
// Tags and blocks (state/tag.js).

fn (mut p CParser) tag() ! {
	start := p.index
	p.index++
	p.allow_whitespace()
	if p.eat('#') {
		return p.open()
	}
	if p.eat(':') {
		return p.next()
	}
	if p.eat('@') {
		return p.special()
	}
	if p.match_('/') {
		if !p.match_('/*') && !p.match_('//') {
			p.index++
			return p.close()
		}
	}
	if p.read_declaration(start)! {
		return
	}
	ex := p.read_expression()!
	p.allow_whitespace()
	p.eat_required('}')!
	p.append(CNode{
		typ:        .expression_tag
		start:      start
		end:        p.index
		expression: ex
	})
}

const declaration_tag_invalid_type = 'Declaration tags must be `let` or `const` declarations'

// read_declaration reads `{let …}` / `{const …}` (and rejects var, interface, enum, type X = …).
fn (mut p CParser) read_declaration(tag_start int) !bool {
	start := p.index
	for kw in ['var', 'interface', 'enum'] {
		if p.match_word(kw) {
			return compile_error('declaration_tag_invalid_type', declaration_tag_invalid_type,
				start)
		}
	}
	// `type` is a name too: the statement tells.
	if !p.match_word('let') && !p.match_word('const') && !p.match_word('type') {
		return false
	}
	mut a := p.reader(start)
	node := a.parse_statement_at() or { return p.js_error(err) }
	typ := a.type_of(node)
	if typ == 'ExpressionStatement' {
		return false
	}
	kind := a.text(node, .kind)
	if typ != 'VariableDeclaration' || kind !in ['let', 'const'] {
		return compile_error('declaration_tag_invalid_type', declaration_tag_invalid_type,
			a.start_of(node))
	}
	p.take(mut a, node)
	p.look_for_typescript(a, node)
	end := a.end_of(node)
	p.index = end
	p.allow_whitespace()
	p.eat_required('}')!
	p.append(CNode{
		typ:         .declaration_tag
		start:       tag_start
		end:         p.index
		decl_kind:   kind
		decl_start:  start
		decl_end:    end
		declaration: if p.whole { node } else { -1 }
	})
	return true
}

// match_word is /word\b/y.
fn (p &CParser) match_word(word string) bool {
	return p.match_(word) && !(p.index + word.len < p.src.len
		&& is_word_char(p.src[p.index + word.len]))
}

fn (mut p CParser) open() ! {
	mut start := p.index - 2
	for p.src[start] != `{` {
		start--
	}
	if p.eat('if') {
		p.require_whitespace()!
		test := p.read_expression()!
		consequent := p.ast.new_fragment()
		idx := p.append(CNode{
			typ:        .if_block
			start:      start
			end:        -1
			expression: test
			consequent: consequent
		})
		p.allow_whitespace()
		p.eat_required('}')!
		p.stack << idx
		p.fragments << consequent
		return
	}
	if p.eat('each') {
		p.require_whitespace()!
		expression, context, index, has_index, key := p.read_each_head()!
		body := p.ast.new_fragment()
		idx := p.append(CNode{
			typ:        .each_block
			start:      start
			end:        -1
			expression: expression
			body:       body
			context:    context
			index:      index
			has_index:  has_index
			key:        key
		})
		p.stack << idx
		p.fragments << body
		return
	}
	if p.eat('await') {
		p.require_whitespace()!
		expression := p.read_expression()!
		p.allow_whitespace()
		mut n := CNode{
			typ:        .await_block
			start:      start
			end:        -1
			expression: expression
		}
		mut frag := 0
		if p.eat('then') {
			if p.match_ws_curly() {
				p.allow_whitespace()
			} else {
				p.require_whitespace()!
				n.await_value = p.read_pattern()!
				p.allow_whitespace()
			}
			n.then = p.ast.new_fragment()
			frag = n.then
		} else if p.eat('catch') {
			if p.match_ws_curly() {
				p.allow_whitespace()
			} else {
				p.require_whitespace()!
				n.await_error = p.read_pattern()!
				p.allow_whitespace()
			}
			n.catch_ = p.ast.new_fragment()
			frag = n.catch_
		} else {
			n.pending = p.ast.new_fragment()
			frag = n.pending
		}
		p.eat_required('}')!
		idx := p.append(n)
		p.fragments << frag
		p.stack << idx
		return
	}
	if p.eat('key') {
		p.require_whitespace()!
		expression := p.read_expression()!
		p.allow_whitespace()
		p.eat_required('}')!
		frag := p.ast.new_fragment()
		idx := p.append(CNode{
			typ:        .key_block
			start:      start
			end:        -1
			expression: expression
			body:       frag
		})
		p.stack << idx
		p.fragments << frag
		return
	}
	if p.eat('snippet') {
		p.require_whitespace()!
		name, s, e := p.read_identifier()!
		if name == '' {
			return compile_error('expected_identifier', 'Expected an identifier', p.index)
		}
		id := p.ast.add_expr(CExpr{
			kind:  .identifier
			typ:   'Identifier'
			start: s
			end:   e
			name:  name
		})
		p.allow_whitespace()
		mut type_params := ''
		mut has_type_params := false
		if p.ts && p.match_('<') {
			mut a := p.reader(p.index)
			node := a.parse_type_parameters_at() or { return p.js_error(err) }
			p.take(mut a, node)
			end := a.end_of(node)
			type_params = p.src[p.index + 1..end - 1]
			has_type_params = true
			p.index = end
			p.allow_whitespace()
		}
		p.eat_required('(')!
		params := p.snippet_params()!
		p.allow_whitespace()
		p.eat_required('}')!
		body := p.ast.new_fragment()
		idx := p.append(CNode{
			typ:             .snippet_block
			start:           start
			end:             -1
			expression:      id
			type_params:     type_params
			has_type_params: has_type_params
			parameters:      params
			body:            body
		})
		p.stack << idx
		p.fragments << body
		return
	}
	return compile_error('expected_block_type', "Expected 'if', 'each', 'await', 'key' or 'snippet'",
		p.index)
}

// match_ws_curly is /\s*}/y.
fn (p &CParser) match_ws_curly() bool {
	mut k := p.index
	for k < p.src.len {
		ok, n := is_js_ws(p.src, k)
		if !ok {
			break
		}
		k += n
	}
	return k < p.src.len && p.src[k] == `}`
}

// snippet_params reads the parameters of a snippet after the `(`: patterns (with a type annotation, `?`),
// `… = default`, `...rest`.
fn (mut p CParser) snippet_params() ![]int {
	mut a := p.reader(p.index - 1)
	node := a.parse_parameters_at() or { return p.js_error(err) }
	p.take(mut a, node)
	p.look_for_typescript(a, node)
	mut out := []int{}
	for param in a.list(node, .params) {
		mut e := p.expr_of(a, param)
		annotation := a.get(param, .type_annotation)
		if annotation >= 0 {
			e.ann_start = a.start_of(annotation)
			e.ann_end = a.end_of(annotation)
		}
		out << p.ast.add_expr(e)
	}
	p.index = a.end_of(node)
	return out
}

// read_each_head reads `expr as context, index (key)}` after `{#each `.
fn (mut p CParser) read_each_head() !(int, int, string, bool, int) {
	mut expression := CExpr{}
	if e := p.read_simple_expression() {
		expression = e
		p.allow_whitespace()
	} else {
		mut a := p.reader(p.index)
		mut node := p.read_with_acorn(mut a, true)!
		p.allow_whitespace()
		// {#each} blocks must declare a context – {#each list as item}
		if !p.match_('as') {
			if a.type_of(node) == 'SequenceExpression' {
				node = a.list(node, .expressions)[0]
			}
			// this could be a TypeScript assertion that was erroneously eaten.
			without, type_start := a.take_back_assertion(node)
			node = without
			if type_start >= 0 {
				// The parentheses may end after the expression.
				p.index = type_start - 2
				for p.src[p.index..p.index + 2] != 'as' {
					p.index--
				}
				p.discard_comments(p.index)
			}
		}
		p.look_for_typescript(a, node)
		expression = p.expr_of(a, node)
	}
	mut context := -1
	mut index := ''
	mut has_index := false
	mut key := -1
	if p.eat('as') {
		p.require_whitespace()!
		context = p.read_pattern()!
	} else {
		// {#each Array.from({ length: 10 }), i} is read as a sequence expression.
		p.index = expression.end
	}
	p.allow_whitespace()
	if p.eat(',') {
		p.allow_whitespace()
		index, _, _ = p.read_identifier()!
		has_index = true
		if index == '' {
			return compile_error('expected_identifier', 'Expected an identifier', p.index)
		}
		p.allow_whitespace()
	}
	if p.eat('(') {
		p.allow_whitespace()
		key = p.read_expression()!
		p.allow_whitespace()
		p.eat_required(')')!
		p.allow_whitespace()
	}
	p.eat_required('}')!
	return p.ast.add_expr(expression), context, index, has_index, key
}

fn (mut p CParser) next() ! {
	start := p.index - 1
	block := p.current()
	btype := p.current_type()
	if btype == .if_block {
		if !p.eat('else') {
			return compile_error('expected_token', 'Expected token {:else} or {:else if}',
				start)
		}
		if p.eat('if') {
			return compile_error('block_invalid_elseif', "'elseif' should be 'else if'", start)
		}
		if p.ast.nodes[block].alternate >= 0 {
			return compile_error('block_duplicate_clause', '{:else} cannot appear more than once within a block',
				start)
		}
		p.allow_whitespace()
		p.fragments.pop()
		alt := p.ast.new_fragment()
		p.ast.nodes[block].alternate = alt
		p.fragments << alt
		if p.eat('if') {
			p.require_whitespace()!
			expression := p.read_expression()!
			p.allow_whitespace()
			p.eat_required('}')!
			mut elseif_start := start - 1
			for p.src[elseif_start] != `{` {
				elseif_start--
			}
			consequent := p.ast.new_fragment()
			child := p.append(CNode{
				typ:        .if_block
				start:      elseif_start
				end:        -1
				elseif:     true
				expression: expression
				consequent: consequent
			})
			p.stack << child
			p.fragments.pop()
			p.fragments << consequent
		} else {
			p.allow_whitespace()
			p.eat_required('}')!
		}
		return
	}
	if btype == .each_block {
		if !p.eat('else') {
			return compile_error('expected_token', 'Expected token {:else}', start)
		}
		if p.ast.nodes[block].fallback >= 0 {
			return compile_error('block_duplicate_clause', '{:else} cannot appear more than once within a block',
				start)
		}
		p.allow_whitespace()
		p.eat_required('}')!
		fb := p.ast.new_fragment()
		p.ast.nodes[block].fallback = fb
		p.fragments.pop()
		p.fragments << fb
		return
	}
	if btype == .await_block {
		if p.eat('then') {
			if p.ast.nodes[block].then >= 0 {
				return compile_error('block_duplicate_clause', '{:then} cannot appear more than once within a block',
					start)
			}
			if !p.eat('}') {
				p.require_whitespace()!
				value := p.read_pattern()!
				p.ast.nodes[block].await_value = value
				p.allow_whitespace()
				p.eat_required('}')!
			}
			f := p.ast.new_fragment()
			p.ast.nodes[block].then = f
			p.fragments.pop()
			p.fragments << f
			return
		}
		if p.eat('catch') {
			if p.ast.nodes[block].catch_ >= 0 {
				return compile_error('block_duplicate_clause', '{:catch} cannot appear more than once within a block',
					start)
			}
			if !p.eat('}') {
				p.require_whitespace()!
				value := p.read_pattern()!
				p.ast.nodes[block].await_error = value
				p.allow_whitespace()
				p.eat_required('}')!
			}
			f := p.ast.new_fragment()
			p.ast.nodes[block].catch_ = f
			p.fragments.pop()
			p.fragments << f
			return
		}
		return compile_error('expected_token', 'Expected token {:then ...} or {:catch ...}',
			start)
	}
	return compile_error('block_invalid_continuation_placement', '{:...} block is invalid at this position (did you forget to close the preceding element or block?)',
		start)
}

fn (mut p CParser) close() ! {
	start := p.index - 1
	mut block := p.current()
	btype := p.current_type()
	match btype {
		.if_block {
			p.eat_required('if')!
			p.allow_whitespace()
			p.eat_required('}')!
			for p.ast.nodes[block].elseif {
				p.ast.nodes[block].end = p.index
				p.stack.pop()
				block = p.current()
			}
			p.ast.nodes[block].end = p.index
			p.pop()
			return
		}
		.each_block {
			p.eat_required('each')!
		}
		.key_block {
			p.eat_required('key')!
		}
		.await_block {
			p.eat_required('await')!
		}
		.snippet_block {
			p.eat_required('snippet')!
		}
		else {
			return compile_error('block_unexpected_close', 'Unexpected block closing tag',
				start)
		}
	}
	p.allow_whitespace()
	p.eat_required('}')!
	p.ast.nodes[block].end = p.index
	p.pop()
}

fn (mut p CParser) special() ! {
	mut start := p.index
	for p.src[start] != `{` {
		start--
	}
	if p.eat('html') {
		p.require_whitespace()!
		expression := p.read_expression()!
		p.allow_whitespace()
		p.eat_required('}')!
		p.append(CNode{
			typ:        .html_tag
			start:      start
			end:        p.index
			expression: expression
		})
		return
	}
	if p.eat('debug') {
		mut identifiers := []int{}
		if p.match_ws_curly() {
			p.allow_whitespace()
			p.index++
		} else {
			expression := p.read_expression()!
			ex := p.ast.exprs[expression]
			identifiers = if ex.kind == .sequence { ex.elems } else { [expression] }
			for id in identifiers {
				if p.ast.exprs[id].kind != .identifier {
					return compile_error('debug_tag_invalid_arguments', '{@debug ...} arguments must be identifiers, not arbitrary expressions',
						p.ast.exprs[id].start)
				}
			}
			p.allow_whitespace()
			p.eat_required('}')!
		}
		p.append(CNode{
			typ:         .debug_tag
			start:       start
			end:         p.index
			identifiers: identifiers
		})
		return
	}
	if p.eat('const') {
		p.require_whitespace()!
		id := p.read_pattern()!
		p.allow_whitespace()
		p.eat_required('=')!
		p.allow_whitespace()
		expression_start := p.index
		init := p.read_expression()!
		ie := p.ast.exprs[init]
		declarator_end := p.declarator_end(ie.end)
		if ie.kind == .sequence && !p.src[expression_start..ie.start].contains('(') {
			return compile_error('const_tag_invalid_expression', '{@const ...} must consist of a single variable declaration',
				ie.start)
		}
		p.allow_whitespace()
		p.eat_required('}')!
		p.append(CNode{
			typ:            .const_tag
			start:          start
			end:            p.index
			decl_id:        id
			decl_init:      init
			declarator_end: declarator_end
			decl_start:     start + 2
			decl_end:       p.index - 1
		})
		return
	}
	if p.eat('render') {
		p.require_whitespace()!
		expression := p.read_expression()!
		ex := p.ast.exprs[expression]
		if ex.kind != .call && ex.kind != .chain_call {
			return compile_error('render_tag_invalid_expression', '`{@render ...}` tags can only contain call expressions',
				ex.start)
		}
		p.allow_whitespace()
		p.eat_required('}')!
		p.append(CNode{
			typ:        .render_tag
			start:      start
			end:        p.index
			expression: expression
		})
		return
	}
	return compile_error('expected_tag', "Expected 'html', 'render', 'attach', 'const', or 'debug'",
		p.index)
}
