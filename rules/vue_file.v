module rules

import estree
import offsets
import treesitter { TokenEnds }
import vue

// A .vue file is linted as ESLint lints it with vue-eslint-parser: the rules see the script as
// that parser gives it (the tree of the masked script, so the nodes have the positions of the
// file; the whole file as the source text; the script's tokens and comments), and the types come
// from tsgo, which has the code typescript-eslint type-checks for the script (ScriptInfo.code) in
// a virtual TypeScript twin of the file. The positions of the twin are not those of the file:
// every position veslint sends to tsgo, or gets from it, goes through the functions below, which
// are the identity for any other file.

// vue_twin_suffix makes the name of the twin of a .vue file: `App.vue.vls.ts`, a file TypeScript
// lints as TypeScript and that an `import './App.vue'` does not resolve to (TypeScript tries
// `App.vue.ts`, `App.vue.tsx`, `App.vue.d.ts` and `App.d.vue.ts`), so the other files keep seeing
// the `*.vue` shim, as they do in ESLint.
pub const vue_twin_suffix = '.vls.ts'

// is_vue_path: the file is a Vue SFC, linted through vue-eslint-parser's reading of it.
pub fn is_vue_path(path string) bool {
	return path.to_lower().ends_with('.vue')
}

// vue_twin_path is the path of the twin tsgo has for a .vue file.
pub fn vue_twin_path(abs_path string) string {
	return abs_path + vue_twin_suffix
}

// VueView is the .vue file the Checker lints (set_vue), with what maps its positions to the twin.
struct VueView {
mut:
	doc     &vue.Document = unsafe { nil }
	ts_path string // the twin, as tsgo knows it
	// shifted: the lines of `sourceCode.lines` (text_lines) are not those the parser counts, which only end
	// at a line feed: the file has a CR, a U+2028 or a U+2029 that ends a line alone.
	shifted    bool
	text_lines offsets.LineStarts
	// line_feeds: `shifted`, also while a wrapper rule lints a snippet of the template (without `doc`).
	line_feeds bool
	// pug_tokens is the token store of a template the tokenizer of pug read (vue_tokens.v).
	pug_tokens &VindStore = unsafe { nil }
	// code_ends are the ends of the tokens of the twin's text (bytes), sorted: where TypeScript's
	// nodes begin (their `pos` includes the leading trivia). Built on first use, per file.
	code_ends     []int
	has_code_ends bool
	// The traversal of the template (vue_template.v), built on first use.
	steps      []VueStep
	has_steps  bool
	vnodes     []int
	has_vnodes bool
	// What the wrapper rules make of each snippet (vue_wrap.v), built on first use.
	wrap_cache map[int]VueWrapCached
	// The snippets each set of flags of the wrapper rules visits (vue_wrap_snippets).
	wrap_snippets map[int][]VueWrapSnippet
	// The VExpressionContainer of each snippet (vue_wrap_containers), built on first use.
	wrap_containers     map[int]int
	has_wrap_containers bool
}

// file_token_ends_of are the token ends of the file from those of its tree (TokenEnds): for a
// .vue file, without the `;` the masked script has between two scripts (vue-eslint-parser drops
// it, and a statement that ends with it ends at the token before it).
fn (c &Checker) file_token_ends_of(ends TokenEnds) TokenEnds {
	if !c.is_vue() || c.vue.doc.script.split_offsets.len == 0 {
		return ends
	}
	split := c.vue.doc.script.split_offsets
	return TokenEnds{
		ends: ends.ends.filter(it - 1 !in split)
	}
}

// set_vue makes the next lint_file lint `doc`, a parsed .vue file whose text is the one lint_file
// gets, and whose twin tsgo has at `ts_path`. lint_file forgets it when it returns.
pub fn (mut c Checker) set_vue(doc &vue.Document, ts_path string) {
	shifted := offsets.ends_lines_otherwise(doc.src)
	c.vue = VueView{
		doc:        doc
		ts_path:    ts_path
		shifted:    shifted
		line_feeds: shifted
		text_lines: if shifted { offsets.line_starts(doc.src) } else { offsets.LineStarts{} }
	}
	if doc.pug {
		c.vue.pug_tokens = &VindStore{
			...new_vind_store(doc, doc.tokens, doc.comments, false)
		}
	}
}

// index_file builds the token ends (file_token_ends_of) and the node index of the tree of the file
// being linted, from one walk of the tree.
fn (mut c Checker) index_file(root C.vt_node) {
	index, ends := treesitter.new_node_index_and_token_ends(root)
	c.tokens = c.file_token_ends_of(ends)
	c.node_index = index
}

// is_vue: the file being linted is a .vue file.
fn (c &Checker) is_vue() bool {
	return c.vue.doc != unsafe { nil }
}

// is_typescript_file ports eslint-plugin-unicorn's isTypeScriptFile(context.physicalFilename): the
// name ends in .ts, .mts, .cts or .tsx, which every file veslint lints has but a .vue file.
fn (c &Checker) is_typescript_file() bool {
	return !c.is_vue() && !c.is_svelte()
}

// is_ts_script_kind: TypeScript reads the file as ScriptKind TS or TSX. A .vue file is of the
// kind TypeScript gives an extra extension (Deferred) in the project service, and TS in the
// programs typescript-eslint makes for `parserOptions.project`. So is a .svelte file. The first file
// the project service opens of a project, before its program has the others, is TS too: that is
// the order of the files, which veslint only follows in a project of one file. Without a program
// typescript-eslint parses any extension it does not know as TS or TSX.
fn (c &Checker) is_ts_script_kind() bool {
	return (!c.is_vue() && !c.is_svelte()) || c.project_programs || c.project_of_one_file
		|| !c.scope_setup.type_information
}

// is_typescript_source ports eslint-plugin-unicorn's isTypeScriptSource(node, context).
fn (c &Checker) is_typescript_source() bool {
	return c.is_typescript_file() || c.is_ts_script_kind()
}

// parser_line_starts are the lines the parser of the file counts for the `loc` of its nodes, tokens
// and comments: those of vue-eslint-parser only end at a line feed, where sourceCode.lines also end at
// CR, U+2028 and U+2029.
fn (c &Checker) parser_line_starts(source string) offsets.LineStarts {
	return if c.is_vue() || c.vue.line_feeds {
		offsets.line_feed_starts(source)
	} else {
		offsets.line_starts(source)
	}
}

// parser_breaks_line: what is before the text and after it are on different lines for the parser
// (parser_line_starts): their `loc.line` is not the same.
fn (c &Checker) parser_breaks_line(text string) bool {
	return if c.vue.line_feeds { text.contains('\n') } else { es_has_line_break(text) }
}

// parser_column is `loc.start.column` of the node or token at a byte offset.
fn (c &Checker) parser_column(offset int) int {
	return if c.vue.shifted { c.vue.doc.loc(offset).column } else { utf16_column(c.src, offset) }
}

// parser_line_start is where `sourceCode.lines[loc.start.line - 1]` starts in the file, for the node or
// token at a byte offset: its own line, but in a .vue file with a line that does not end at a line feed
// before it (parser_line_starts), where it is an earlier one.
fn (c &Checker) parser_line_start(offset int) int {
	if !c.vue.shifted {
		return offsets.line_start_before(c.src, offset)
	}
	start := c.vue.text_lines.start_of(c.vue.doc.loc(offset).line - 1)
	return if start < 0 { c.src.len } else { start }
}

// parser_line_text is `sourceCode.lines[loc.start.line - 1]`, the text of the line parser_line_start
// gives without its line break.
fn (c &Checker) parser_line_text(offset int) string {
	start := c.parser_line_start(offset)
	mut end := start
	for end < c.src.len && offsets.line_break_len(c.src, end) == 0 {
		end++
	}
	return c.src[start..end]
}

// parser_line_before is `sourceCode.lines[line - 1].slice(0, column)` for the place of a node or token at
// a byte offset (parser_line_start).
fn (c &Checker) parser_line_before(offset int) string {
	if !c.vue.shifted {
		return c.src[c.parser_line_start(offset)..offset]
	}
	text := c.parser_line_text(offset)
	mut left := c.vue.doc.loc(offset).column
	mut end := 0
	for end < text.len && left > 0 {
		size := utf8_char_len(text[end])
		left -= if size == 4 { 2 } else { 1 }
		end += size
	}
	return text[..end]
}

// parser_line_after is `sourceCode.lines[line - 1].slice(column)` for the place of a node or token at a
// byte offset (parser_line_start).
fn (c &Checker) parser_line_after(offset int) string {
	return c.parser_line_text(offset)[c.parser_line_before(offset).len..]
}

// parser_index is `sourceCode.getIndexFromLoc(loc.start)` for the node or token at a byte offset: the
// offset itself, but in a .vue file whose lines the parser counts in another way (parser_line_start).
fn (c &Checker) parser_index(offset int) int {
	return if c.vue.shifted {
		c.parser_line_start(offset) + c.parser_line_before(offset).len
	} else {
		offset
	}
}

// parser_next_line_start is `sourceCode.getIndexFromLoc({ line: loc.start.line + 1, column: 0 })` for
// the node or token at a byte offset, the end of the file when it has no other line.
fn (c &Checker) parser_next_line_start(offset int) int {
	mut end := c.parser_line_start(offset)
	for end < c.src.len {
		size := offsets.line_break_len(c.src, end)
		if size > 0 {
			return end + size
		}
		end++
	}
	return end
}

// ends_with_parser_line makes the place of a report that starts at a node end at
// `{ line, column: sourceCode.lines[line - 1].length }`, with the line of that start.
fn (c &Checker) ends_with_parser_line(finding Finding, start int) Finding {
	if !c.vue.shifted {
		return finding
	}
	at := c.vue.doc.loc(start)
	return Finding{
		...finding
		text_loc:         false
		text_loc_end:     false
		line_loc:         true
		fixed_line:       at.line
		fixed_column:     at.column + 1
		fixed_end_line:   at.line
		fixed_end_column: utf16_length_of(c.parser_line_text(start)) + 1
	}
}

// parse_text is the text tree-sitter parsed: the masked script of a .vue file (same length as the
// file), the lint code of a .svelte file (svelte_file.v), the source of any other.
fn (c &Checker) parse_text() string {
	if c.is_svelte() {
		return c.svelte.doc.lint_code
	}
	return if c.is_vue() { c.vue.doc.script.masked } else { c.src }
}

// ts_text is the text tsgo has for the file being linted.
fn (c &Checker) ts_text() string {
	if c.is_svelte() {
		return c.svelte.doc.virtual_code
	}
	if c.svelte_module.on {
		return c.svelte_module.code
	}
	return if c.is_vue() { c.vue.doc.script.code } else { c.src }
}

// vue_code_ends are the token ends of the twin's text (see VueView).
fn (mut c Checker) vue_code_ends() []int {
	if !c.vue.has_code_ends {
		c.vue.code_ends = c.vue.doc.script.synthetic_token_ends(c.tokens.ends)
		c.vue.has_code_ends = true
	}
	return c.vue.code_ends
}

// ts_spans gives, for each pair (start, end) of byte offsets of the file (where a node's first
// token starts and where its range ends), the range TypeScript gives the node in the text tsgo
// has: `pos` is the end of the token before it, `end` the end of its last token, in UTF-16 units.
// A node the twin does not have gets -1.
fn (mut c Checker) ts_spans(pairs []int) []int {
	if c.is_svelte() {
		return c.svelte_ts_spans(pairs)
	}
	if !c.is_vue() {
		mut bytes := []int{cap: pairs.len}
		for i := 0; i + 1 < pairs.len; i += 2 {
			bytes << c.tokens.last_end(pairs[i])
			bytes << c.tokens.last_end(pairs[i + 1])
		}
		mut units := c.svelte_module_units(offsets.utf16_offsets(c.src, bytes))
		if c.svelte_module.on {
			// The first token after a module's leading white space follows the declarations.
			m := c.svelte_module
			for i := 0; i + 1 < pairs.len; i += 2 {
				if pairs[i] >= m.at && units[i] < m.at_unit + m.inserted {
					units[i] = m.at_unit + m.inserted
				}
			}
		}
		return units
	}
	ends := c.vue_code_ends()
	script := &c.vue.doc.script
	mut bytes := []int{cap: pairs.len}
	for i := 0; i + 1 < pairs.len; i += 2 {
		mut start := script.file_to_synthetic(pairs[i], false)
		if start < 0 && c.src[pairs[i]..].starts_with('export') {
			// The synthetic code has the declarations a <script setup> exports without their
			// `export`: TypeScript's node starts at what follows.
			start = script.file_to_synthetic(pairs[i] + 'export'.len, false)
		}
		end := script.file_to_synthetic(c.tokens.last_end(pairs[i + 1]), true)
		if start < 0 || end < 0 {
			bytes << -1
			bytes << -1
			continue
		}
		bytes << last_end_in(ends, start)
		bytes << end
	}
	return c.code_units(bytes)
}

// ts_offsets converts byte offsets of the file to UTF-16 offsets of the text tsgo has (-1 for an
// offset the twin does not have).
fn (c &Checker) ts_offsets(bytes []int) []int {
	if c.is_svelte() {
		return bytes.map(c.svelte_virtual_start(it))
	}
	if !c.is_vue() {
		return c.svelte_module_units(offsets.utf16_offsets(c.src, bytes))
	}
	script := &c.vue.doc.script
	return c.code_units(bytes.map(script.file_to_synthetic(it, false)))
}

// code_units converts byte offsets of the twin's text to UTF-16 ones, -1 staying -1.
fn (c &Checker) code_units(bytes []int) []int {
	code := c.vue.doc.script.code
	units := offsets.utf16_offsets(code, bytes.map(if it < 0 { 0 } else { it }))
	mut out := []int{len: bytes.len}
	for i, b in bytes {
		out[i] = if b < 0 { -1 } else { units[i] }
	}
	return out
}

// file_offset_of_ts_unit converts a UTF-16 offset of the text tsgo has (a TypeScript position) to
// a byte offset of the file.
fn (c &Checker) file_offset_of_ts_unit(unit int) int {
	if c.is_svelte() {
		return c.svelte_lint_offset_of_ts_unit(unit, false)
	}
	if !c.is_vue() {
		return offsets.byte_offset(c.src, c.svelte_module_file_unit(unit))
	}
	return c.file_offset_of_ts_byte(offsets.byte_offset(c.vue.doc.script.code, unit))
}

// file_offset_of_ts_byte converts a byte offset of the text tsgo has to a byte offset of the
// file, as vue-eslint-parser moves the positions typescript-estree gives.
fn (c &Checker) file_offset_of_ts_byte(b int) int {
	if c.is_svelte() {
		code := c.svelte.doc.virtual_code
		return c.svelte_lint_offset_of_ts_unit(offsets.utf16_offsets(code, [b])[0], false)
	}
	if !c.is_vue() {
		return c.svelte_module_file_byte(b)
	}
	return c.vue.doc.script.synthetic_to_file(b, false)
}

// file_offset_of_ts_end is file_offset_of_ts_byte for the end of a range.
fn (c &Checker) file_offset_of_ts_end(b int) int {
	if c.is_svelte() {
		code := c.svelte.doc.virtual_code
		return c.svelte_lint_offset_of_ts_unit(offsets.utf16_offsets(code, [b])[0], true)
	}
	if !c.is_vue() {
		return c.svelte_module_file_byte(b)
	}
	return c.vue.doc.script.synthetic_to_file(b, true)
}

// vue_es_tree takes the ESTree of a .vue file from its document, which converted it from the same
// tree, as vue-eslint-parser gives it: the Program has the range of the script (not the file's),
// and the source text is the whole file.
fn (mut c Checker) vue_es_tree(root C.vt_node) {
	script := &c.vue.doc.script
	source := if script.has_es {
		script.es
	} else if script.tree == unsafe { nil } {
		// No script, or an empty one: lint_file parsed the masked file, which has no code.
		estree.convert_with(root, script.masked, false, estree.Options{ module: true }) or {
			c.file_es_state = .failed
			return
		}
	} else {
		// A script with syntax errors.
		c.file_es_state = .failed
		return
	}
	// The lines of vue-eslint-parser's locations end only at a line feed.
	mut line_units := [0]
	line_units << c.vue.doc.line_terminators
	mut tree := estree.EsTree{
		...source
		nodes:       source.nodes.clone()
		src:         c.src
		line_starts: c.vue.doc.line_starts.clone()
		line_units:  line_units
		text_lines:  c.vue.text_lines.all()
	}
	tree.nodes[tree.root].start = script.program_start
	tree.nodes[tree.root].end = script.program_end
	c.file_es = tree
	c.file_es_state = .built
}

// vue_tag_tokens gives the tokens of a .vue file as vue-eslint-parser has them: without the `;`
// the masked script has between two scripts, and with the `<script>` and `</script>` punctuators
// it puts among them, one for each tag of the scripts (their range is the tag's): ESLint's token
// queries find them before the first token of the script and after its last one.
// Its comments end where they do for vue-eslint-parser (ScriptInfo.comment_end).
fn (c &Checker) vue_tag_tokens(tokens &SourceTokens, root C.vt_node) &SourceTokens {
	script := &c.vue.doc.script
	tags := script.tokens.filter(it.typ == 'Punctuator' && it.value in ['<script>', '</script>'])
	if tags.len == 0 && script.split_offsets.len == 0 {
		return tokens
	}
	mut all := tokens.all.filter(it.start !in script.split_offsets)
	mut only := tokens.tokens.filter(it.start !in script.split_offsets)
	mut comments := tokens.comments.clone()
	if script.combined {
		for i, comment in comments {
			end := script.comment_end(comment.start, comment.end)
			if end < comment.end {
				shorter := SourceToken{
					...comment
					end: end
				}
				all[source_tokens_index(all, comment.start)] = shorter
				comments[i] = shorter
			}
		}
	}
	for tag in tags {
		token := SourceToken{
			start: tag.start
			end:   tag.end
			kind:  .punctuator
			node:  root
		}
		all.insert(source_tokens_index(all, tag.start), token)
		only.insert(source_tokens_index(only, tag.start), token)
	}
	return &SourceTokens{
		tokens:   only
		comments: comments
		all:      all
	}
}

// last_end_in is TokenEnds.last_end on a sorted list of ends: the last one at or before `offset`.
fn last_end_in(ends []int, offset int) int {
	mut lo := 0
	mut hi := ends.len
	for lo < hi {
		mid := (lo + hi) / 2
		if ends[mid] <= offset {
			lo = mid + 1
		} else {
			hi = mid
		}
	}
	return if lo == 0 { 0 } else { ends[lo - 1] }
}

// vue_parsing_error is ESLint's fatal problem for a .vue file whose script TypeScript's parser
// or typescript-estree rejects (tsgo.syntax_errors): one with syntax errors (ScriptInfo.has_error),
// or whose <script setup> exports a type next to a <script> (ScriptInfo.type_export:
// vue-eslint-parser's rewrite of the export is code TypeScript rejects). It is the first error
// (`Parsing error: <message>`), at the line and 0-based column fixErrorLocation gives its offset.
// Nothing when there is none in the code: tree-sitter's grammar alone failed, and veslint lints on
// with a warning, as for a .ts file.
fn (mut c Checker) vue_parsing_error() []Finding {
	problem := vue_syntax_problem(c.vue.doc) or { return [] }
	return [problem.finding()]
}
