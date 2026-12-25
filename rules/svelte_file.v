module rules

import estree
import offsets
import treesitter { Ident, node_field, node_kind, node_parent, node_start, position_of }
import svelte

// A .svelte file is linted as ESLint lints it with svelte-eslint-parser and typescript-eslint's
// parser: the rules see the script and the template's expressions in one Program. veslint's
// rules parse the document's lint code (svelte/lint.v): the script at the file's offsets, then
// each template expression in a neutral wrapper statement. Their source text is the file
// followed by that template part (Document.lint_text), so a node's text is its text in the
// file. Positions of the tree are offsets of the lint code: a report is moved to the file
// (Document.lint_to_file) when lint_file ends, and dropped when it is on a wrapper's character.
// The types come from tsgo, which has the virtual code svelte-eslint-parser gives
// typescript-eslint (Document.virtual_code) in a virtual twin of the file: every position sent
// to tsgo, or got from it, goes through the functions below (the lint code to the file, the file
// to the virtual code), as for a .vue file (vue_file.v).

// is_svelte_path: the file is a Svelte component, linted through svelte-eslint-parser's reading
// of it. A `.svelte.ts` module is a TypeScript file (its name ends in .ts).
pub fn is_svelte_path(path string) bool {
	return path.to_lower().ends_with('.svelte')
}

// svelte_twin_path is the path of the twin tsgo has for a .svelte file: `App.svelte.vls.ts`, a
// TypeScript file that `import './App.svelte'` does not resolve to (TypeScript tries
// `App.svelte.ts`, `.tsx`, `.d.ts` and `App.d.svelte.ts`), so the other files keep the
// `*.svelte` module declaration, as in ESLint.
pub fn svelte_twin_path(abs_path string) string {
	return abs_path + vue_twin_suffix
}

// SvelteView is the .svelte file the Checker lints (set_svelte).
struct SvelteView {
mut:
	doc     &svelte.Document = unsafe { nil }
	ts_path string // the twin, as tsgo knows it
	parsers &svelte.Parsers = unsafe { nil }
	// code_ends are the ends of the tokens of the virtual code (UTF-16), sorted: where
	// TypeScript's nodes begin. Built on first use.
	code_ends     []int
	has_code_ends bool
	// The traversal of the whole document for the svelte/* rules (svelte_template.v), built on
	// first use: its events, and the Svelte nodes in the order it enters them.
	steps      []SvelteStep
	has_steps  bool
	snodes     []int
	has_snodes bool
	// compile: the Svelte compiler's warnings (svelte_compile_warns.v), computed on first use.
	compile    ?SvcResult
	node_index ?&SvcNodeIndex
	// The document's tokens (svelte_source_tokens) and the lint tree at the file's offsets
	// (svelte_file_tree), built on first use.
	tokens    &SourceTokens  = unsafe { nil }
	file_tree &estree.EsTree = unsafe { nil }
	// The whole document as one tree, with its traversal (cna_file), built on first use.
	document_tree  &estree.EsTree = unsafe { nil }
	document_steps []estree.Step
	// The end of the last statement of the script, and the one svelte-eslint-parser gives it when
	// comments follow it (svelte_extend_last_statement); -1 without them.
	last_end     int = -1
	extended_end int = -1
	// The SvelteFunctionBindingsExpressions of the lint tree (svelte_function_bindings).
	function_bindings []int
}

// set_svelte makes the next lint_file lint `doc`, a parsed .svelte file whose text is the one
// lint_file gets, and whose twin tsgo has at `ts_path`; `parsers` parse its virtual code when
// the types are asked. lint_file forgets it when it returns.
pub fn (mut c Checker) set_svelte(doc &svelte.Document, ts_path string, parsers &svelte.Parsers) {
	c.svelte = SvelteView{
		doc:     doc
		ts_path: ts_path
		parsers: parsers
	}
}

// is_svelte: the file being linted is a .svelte file.
fn (c &Checker) is_svelte() bool {
	return c.svelte.doc != unsafe { nil }
}

// svelte_code_ends are the token ends of the virtual code (see SvelteView).
fn (mut c Checker) svelte_code_ends() []int {
	if !c.svelte.has_code_ends {
		c.svelte.has_code_ends = true
		code := c.svelte.doc.virtual_code
		if c.svelte.parsers != unsafe { nil } {
			ends := c.svelte.parsers.token_ends(code) or { []int{} }
			c.svelte.code_ends = offsets.utf16_offsets(code, ends)
		}
	}
	return c.svelte.code_ends
}

// svelte_file_to_lint maps a byte offset of the file to the lint code: the same in the script,
// the first copy of it among the template expressions; -1 elsewhere.
fn (c &Checker) svelte_file_to_lint(offset int, end bool) int {
	doc := c.svelte.doc
	if offset < 0 {
		return -1
	}
	if offset < doc.lint_start && offset < doc.src.len && offset < doc.lint_code.len
		&& doc.lint_code[offset] == doc.src[offset] {
		return offset
	}
	for s in doc.lint_segments {
		if s.file_start <= offset && (offset < s.file_start + s.len
			|| (end && offset == s.file_start + s.len)) {
			return s.pre_start + offset - s.file_start
		}
	}
	if end && offset > 0 && offset <= doc.src.len && offset - 1 < doc.lint_code.len
		&& doc.lint_code[offset - 1] == doc.src[offset - 1] {
		return offset
	}
	return -1
}

// svelte_virtual_start is where TypeScript sees the character at a byte offset of the lint code
// (UTF-16 offset of the virtual code), or -1.
fn (c &Checker) svelte_virtual_start(offset int) int {
	file := c.svelte.doc.lint_to_file(offset, false)
	if file < 0 {
		return -1
	}
	return c.svelte.doc.file_to_virtual(file)
}

// svelte_virtual_end is where TypeScript sees the end of a range ending at a byte offset of the
// lint code: after its last character.
fn (c &Checker) svelte_virtual_end(offset int) int {
	doc := c.svelte.doc
	file := doc.lint_to_file(offset, true)
	if file <= 0 {
		return -1
	}
	mut last := file - 1
	for last > 0 && doc.src[last] & 0xc0 == 0x80 {
		last--
	}
	start := doc.file_to_virtual(last)
	if start < 0 {
		return -1
	}
	piece := doc.src[last..file]
	return start + offsets.utf16_offsets(piece, [piece.len])[0]
}

// svelte_moved_paren: the `)` that ends at a byte offset of the lint code is one after the value of
// `$: name = (value)`, which svelte-eslint-parser copies as `(tmp = (value))`, with a `)` of its own
// right after the value: TypeScript has each `)` of the file one `)` before.
fn (c &Checker) svelte_moved_paren(last int) bool {
	doc := c.svelte.doc
	if last <= 0 || last > doc.lint_start || c.src[last - 1] != `)` || doc.virtual_fragments.len == 0 {
		return false
	}
	mut at := last
	for at > 0 && c.src[at - 1] in [`)`, ` `, `\t`, `\n`, `\r`] {
		at--
	}
	value_end := c.svelte_virtual_end(at)
	return value_end >= 0
		&& doc.virtual_fragments.any(it.start == value_end && it.end == value_end + 1)
}

// svelte_ts_spans is ts_spans for a .svelte file.
fn (mut c Checker) svelte_ts_spans(pairs []int) []int {
	ends := c.svelte_code_ends()
	mut out := []int{cap: pairs.len}
	for i := 0; i + 1 < pairs.len; i += 2 {
		start := c.svelte_virtual_start(pairs[i])
		last := c.tokens.last_end(pairs[i + 1])
		mut end := c.svelte_virtual_end(last)
		if end >= 0 && c.svelte_moved_paren(last) {
			end = last_end_in(ends, end - 1)
		}
		if start < 0 || end < 0 {
			out << -1
			out << -1
			continue
		}
		out << last_end_in(ends, start)
		out << end
	}
	return out
}

// svelte_lint_offset_of_ts_unit maps a UTF-16 offset of the virtual code to the lint code.
fn (c &Checker) svelte_lint_offset_of_ts_unit(unit int, end bool) int {
	file := c.svelte.doc.virtual_to_file(unit, end)
	return c.svelte_file_to_lint(file, end)
}

// svelte_es_tree is es_tree for a .svelte file: the ESTree of the lint tree.
fn (mut c Checker) svelte_es_tree(top C.vt_node) {
	doc := c.svelte.doc
	mut tree := estree.convert_with(top, c.src, false, estree.Options{
		module: true
		code:   doc.lint_code
	}) or {
		c.file_es_state = .failed
		return
	}
	if doc.before_script {
		for st in tree.list(tree.root, .body) or { []int{} } {
			tree.nodes[st].props = tree.nodes[st].props.filter(it.key != .directive)
		}
	}
	// typescript-estree parses the body of a `$:` statement as the body of a function: a string alone is
	// a directive.
	for st in tree.list(tree.root, .body) or { []int{} } {
		if tree.nodes[st].start >= doc.lint_start || tree.typ(st) != .labeled_statement {
			continue
		}
		label := tree.node(st, .label) or { continue }
		body := tree.node(st, .body) or { continue }
		expression := tree.node(body, .expression) or { continue }
		if tree.typ(body) == .expression_statement
			&& (tree.string_of(label, .name) or { '' }) == '\$' && tree.typ(expression) == .literal
			&& tree.nodes[expression].start == tree.nodes[body].start
			&& tree.get(expression, .value) is string {
			raw := c.src[tree.nodes[expression].start..tree.nodes[expression].end]
			tree.nodes[body].props << estree.Prop{
				key:  .directive
				kind: .string
				str:  raw[1..raw.len - 1]
			}
		}
	}
	if doc.lint_blocks.len > 0 {
		// The empty blocks between two scripts are no statements of the file.
		for prop in tree.nodes[tree.root].props {
			if prop.key == .body && prop.kind == .list {
				tree.lists[prop.idx] = tree.lists[prop.idx].filter(tree.nodes[it].start !in doc.lint_blocks)
			}
		}
	}
	// A template expression's parent is its Svelte node for ESLint, not the wrapper's statement:
	// a node of a placeholder type (named in `foreign`) the traversal never reaches. So is it in a
	// block of the template (`{#if}`, `{#each}`…).
	count := tree.nodes.len
	for st in 0 .. count {
		if tree.nodes[st].typ != .expression_statement || tree.nodes[st].start < doc.lint_start
			|| doc.lint_to_file(tree.nodes[st].start, false) >= 0 {
			continue
		}
		expression := tree.node(st, .expression) or { continue }
		// The expression, with its comments and parentheses, is after the `(` of the wrapper.
		target := doc.lint_parents[tree.nodes[st].start + 1] or { continue }
		parent := tree.nodes.len
		tree.nodes << estree.EsNode{
			typ:    .ts_abstract_keyword
			start:  tree.nodes[expression].start
			end:    tree.nodes[expression].end
			parent: -1
		}
		tree.nodes[expression].parent = parent
		if doc.nodes[target].function_bindings {
			c.svelte.function_bindings << expression
		}
		tree.foreign[parent] = doc.nodes[target].typ.type_name()
	}
	c.svelte_extend_last_statement(mut tree)
	tree.statement_owners = c.svelte_statement_owners(tree)
	for i, node in tree.nodes {
		if node.start >= doc.lint_start && c.svelte_wrapper_function(tree, i) {
			tree.wrapper_functions[i] = true
		}
	}
	c.file_es = tree
	c.file_es_state = .built
}

// svelte_extend_last_statement: with code in the template, the last statement of the script ends at the
// `;` svelte-eslint-parser writes after the script when it has none of its own, and the parser takes
// that `;` away up to the token or the comment before it: the comments after the statement are in it.
fn (mut c Checker) svelte_extend_last_statement(mut tree estree.EsTree) {
	doc := c.svelte.doc
	if doc.lint_segments.len == 0 {
		return
	}
	mut last := -1
	for st in tree.list(tree.root, .body) or { []int{} } {
		if tree.nodes[st].start < doc.lint_start && !c.svelte_wrapper_es_statement(tree, st) {
			last = st
		}
	}
	if last < 0 {
		return
	}
	mut end := -1
	for comment in doc.comments {
		if comment.start >= tree.nodes[last].end {
			if _, _ := c.ix_script_range(comment.start) {
				end = comment.end
			}
		}
	}
	last_end := tree.nodes[last].end
	if end >= 0 && svelte_extend_statement(mut tree, last, c.src, end) {
		c.svelte.last_end = last_end
		c.svelte.extended_end = end
	}
}

// svelte_statement_end is the end of a statement whose last token ends at `end`: the last one of a
// .svelte file's script may end after the comments that follow it (svelte_extend_last_statement).
fn (mut c Checker) svelte_statement_end(root C.vt_node, end int) int {
	if !c.is_svelte() {
		return end
	}
	c.es_tree(root, '') or { return end }
	return if end == c.svelte.last_end { c.svelte.extended_end } else { end }
}

// svelte_extend_statement moves the end of a statement that a `;` after it would be part of.
fn svelte_extend_statement(mut tree estree.EsTree, node int, src string, end int) bool {
	inner := match tree.nodes[node].typ {
		.expression_statement, .variable_declaration, .import_declaration, .export_all_declaration,
		.ts_type_alias_declaration, .ts_import_equals_declaration, .ts_export_assignment,
		.throw_statement, .do_while_statement, .debugger_statement {
			-1
		}
		.export_named_declaration {
			tree.node(node, .declaration) or { -1 }
		}
		.export_default_declaration {
			declaration := tree.node(node, .declaration) or { return false }
			if tree.nodes[declaration].typ in [.function_declaration, .class_declaration,
				.ts_interface_declaration, .ts_declare_function] {
				return false
			}
			-1
		}
		.labeled_statement, .for_statement, .for_in_statement, .for_of_statement, .while_statement {
			tree.node(node, .body) or { return false }
		}
		.if_statement {
			tree.node(node, .alternate) or { tree.node(node, .consequent) or { return false } }
		}
		else {
			return false
		}
	}
	if inner >= 0 {
		if !svelte_extend_statement(mut tree, inner, src, end) {
			return false
		}
	} else if src[tree.nodes[node].end - 1] == `;` {
		return false
	}
	tree.nodes[node].end = end
	return true
}

// svelte_move_findings moves the findings of the lint tree to the file: a report that starts on a
// wrapper's character is not ESLint's (it has no such node), nor is a fix that touches one; a
// report the file part already has (a rule that reads the text read the template's copy too)
// is kept once, and one a rule gives twice in the file part, twice.
fn (c &Checker) svelte_move_findings(findings []Finding) []Finding {
	doc := c.svelte.doc
	mut out := []Finding{cap: findings.len}
	mut seen := map[string]bool{} // whether the report kept is of the template's copy
	for f in findings {
		// The svelte/* rules report on the document (svelte_template.v): offsets of the file, but for
		// the two that are a rule of ESLint's on the lint code; so do @stylistic/indent,
		// no-restricted-syntax and the rules about names, which run on the document as ESLint does
		// (stylistic_indent.v, svelte_selectors.v, eslint_names_utils.v).
		if (f.rule.starts_with(svelte_rule_prefix)
			&& f.rule !in [svelte_prefer_const, svelte_no_inner_declarations])
			|| f.rule in [stylistic_indent, no_restricted_syntax] || f.rule in cna_document_rules {
			out << f
			continue
		}
		// The `generics` attribute's type parameters are type aliases in the lint code: what a rule
		// says of the aliases' own tokens is not ESLint's.
		if doc.lint_generics_start >= 0 && f.stmt.start_byte >= doc.lint_generics_start
			&& f.rule in svelte_generics_alias_rules {
			// The `;` between the members of a type of the attribute are its own.
			if f.rule != stylistic_semi_spacing
				|| !c.svelte_in_one_piece(f.stmt.start_byte - 1, f.stmt.end_byte) {
				continue
			}
		}
		mut start := if f.stmt.row < 0 {
			f.stmt.start_byte
		} else {
			doc.lint_to_file(f.stmt.start_byte, false)
		}
		mut end := if f.stmt.end_byte < 0 { -1 } else { doc.lint_end_to_file(f.stmt.end_byte) }
		if start < 0 && f.rule == stylistic_semi && f.has_fix && f.fix.start == f.fix.end
			&& f.fix.start == f.stmt.start_byte {
			// The `;` missing after a `{let}` declaration, where its fix inserts it; the report
			// ends at the next character of the file.
			start = doc.lint_to_file(f.stmt.start_byte, true)
			if start >= 0 && f.stmt.end_byte >= 0 && start < doc.src.len {
				end = start + utf8_char_len(doc.src[start])
			}
		}
		if start < 0 {
			continue
		}
		mut fix := f.fix
		mut has_fix := f.has_fix
		if has_fix && !f.fix_in_file {
			fix = svelte_move_fix(doc, f.fix) or {
				has_fix = false
				Fix{}
			}
		}
		mut suggestions := []Suggestion{cap: f.suggestions.len}
		for s in f.suggestions {
			mut moved_fix := s.fix
			if !f.fix_in_file {
				moved_fix = svelte_move_fix(doc, s.fix) or { continue }
			}
			suggestions << Suggestion{
				...s
				fix: moved_fix
			}
		}
		moved := Finding{
			...f
			stmt:        Ident{
				...f.stmt
				start_byte: start
				end_byte:   if end >= start { end } else { -1 }
			}
			has_fix:     has_fix
			fix:         fix
			suggestions: suggestions
		}
		in_template := f.stmt.start_byte >= doc.lint_start
		key := '${moved.rule}\x00${start}\x00${moved.stmt.end_byte}\x00${moved.message_id}\x00${moved.text}\x00${moved.data}'
		if key in seen && (in_template || seen[key]) {
			continue
		}
		seen[key] = in_template
		out << moved
	}
	return out
}

// svelte_in_one_piece: the lint code has the file's text from `start` to the character at `end`.
fn (c &Checker) svelte_in_one_piece(start int, end int) bool {
	from := c.svelte.doc.lint_to_file(start, false)
	to := c.svelte.doc.lint_to_file(end, false)
	return from >= 0 && to >= 0 && to - from == end - start
}

// svelte_move_fix moves a fix of the lint code to the file; none when it touches a wrapper.
fn svelte_move_fix(doc &svelte.Document, fix Fix) ?Fix {
	if fix.start < 0 {
		// unicode-bom's removal of the BOM, before the text.
		return fix
	}
	if fix.end == fix.start {
		// An insertion: after a character of the file, or before one.
		mut at := doc.lint_to_file(fix.start, true)
		if at < 0 {
			at = doc.lint_to_file(fix.start, false)
		}
		if at < 0 {
			return none
		}
		return Fix{
			...fix
			start: at
			end:   at
		}
	}
	start := doc.lint_to_file(fix.start, false)
	end := doc.lint_to_file(fix.end, true)
	// A range across two pieces of the lint code is not one of the file.
	if start < 0 || end < 0 || end - start != fix.end - fix.start {
		return none
	}
	return Fix{
		...fix
		start: start
		end:   end
	}
}

// svelte_merge_fixes is merge_fixes for a report of a .svelte file whose fixes are in several pieces
// of the lint code (the script and a template expression): each one moves to the file, and the text
// between them is the file's. The report says it with `fix_in_file`.
fn (c &Checker) svelte_merge_fixes(fixes []Fix) !(bool, Fix) {
	doc := c.svelte.doc
	mut moved := []Fix{cap: fixes.len}
	for fix in fixes {
		moved_fix := svelte_move_fix(doc, fix) or { return false, Fix{} }
		moved << moved_fix
	}
	return merge_fixes_in(doc.src, moved)
}

// svelte_parsing_error is ESLint's fatal problem for a .svelte file svelte-eslint-parser rejects
// (`Parsing error: <message>`, at the error's line and 0-based column): a compiler error or one of
// the converter at its offset of the file; an error of the script is the first of typescript-estree
// for the pre-virtual code (tsgo.syntax_errors), in that code's lines.
fn (mut c Checker) svelte_parsing_error() []Finding {
	problem := svelte_syntax_problem(c.svelte.doc) or { return [] }
	return [problem.finding()]
}

// ts_line_and_character is TypeScript's getLineAndCharacterOfPosition of a UTF-16 offset of a
// text: the line from 1 (lines end at CR, LF, CRLF, U+2028 and U+2029) and the character from 0.
fn ts_line_and_character(text string, unit int) (int, int) {
	mut line := 1
	mut line_start := 0
	mut u := 0
	runes := text.runes()
	for i := 0; i < runes.len && u < unit; i++ {
		r := runes[i]
		width := if r > 0xffff { 2 } else { 1 }
		if r == `\r` && i + 1 < runes.len && runes[i + 1] == `\n` {
			u++
			continue
		}
		u += width
		if r in [`\n`, `\r`, rune(0x2028), rune(0x2029)] {
			line++
			line_start = u
		}
	}
	return line, unit - line_start
}

// is_svelte_reactive_statement: a top-level `$:` statement of a .svelte file's script, which is a
// SvelteReactiveStatement for ESLint, not a LabeledStatement (the rules about labels skip it).
fn (c &Checker) is_svelte_reactive_statement(n C.vt_node) bool {
	if !c.is_svelte() || node_kind(n) != 'labeled_statement'
		|| node_start(n) >= c.svelte.doc.lint_start {
		return false
	}
	label := node_field(n, 'label') or { return false }
	parent := node_parent(n) or { return false }
	return c.text(label) == '\$' && node_kind(parent) == 'program'
}

// file_text is the text of the file: for a .svelte file, the source text without the template
// part of the lint code (what the rules that read the text, not the nodes, look at).
fn (c &Checker) file_text() string {
	if c.is_svelte() {
		return c.src[..c.svelte.doc.src.len]
	}
	return c.src
}

// svelte_binding_assignment: the assignment is the lint code's wrapper of a `bind:` directive's
// name (`[(name)+=0];`), not an assignment of the file: its right side is the wrapper's.
fn (c &Checker) svelte_binding_assignment(t &estree.EsTree, node int) bool {
	if !c.is_svelte() || t.nodes[node].start < c.svelte.doc.lint_start {
		return false
	}
	right := t.node(node, .right) or { return false }
	return c.svelte.doc.lint_to_file(t.nodes[right].start, false) < 0
}

// svelte_function_shape_rules are the rules that check what a function looks like (its
// parameters, its parentheses): the lint code's functions of {#each}, let:, {:then}, {:catch} and
// {#snippet} are not functions for ESLint (their parameters belong to a Svelte block), so their
// reports on those functions' heads are not ESLint's. The rules that look at the scopes (unused or
// shadowed variables) keep theirs, as ESLint's scopes have those parameters.
const svelte_function_shape_rules = [prefer_readonly_parameter_types,
	stylistic_space_before_function_paren, stylistic_function_paren_newline]

// svelte_drop_wrapper_function_findings drops what svelte_function_shape_rules report in the
// head (from its start to its body) of a function of the template part that is a wrapper.
fn (mut c Checker) svelte_drop_wrapper_function_findings(root C.vt_node, findings []Finding) []Finding {
	if !findings.any(it.rule in svelte_function_shape_rules) {
		return findings
	}
	doc := c.svelte.doc
	mut heads := [][2]int{}
	for f in c.nodes_of_kinds(root, ['arrow_function', 'function_declaration'], []) {
		start := node_start(f)
		if start < doc.lint_start || doc.lint_to_file(start, false) >= 0 {
			continue
		}
		body := node_field(f, 'body') or { continue }
		heads << [start, node_start(body)]!
	}
	return findings.filter(fn [heads] (f Finding) bool {
		if f.rule !in svelte_function_shape_rules {
			return true
		}
		for h in heads {
			if f.stmt.start_byte >= h[0] && f.stmt.start_byte < h[1] {
				return false
			}
		}
		return true
	})
}

// svelte_wrapper_parameter: the name is a parameter of a function of the lint code that is a
// wrapper (of {#each}, let:, {:then}, {:catch} or {#snippet}): for ESLint its parent is the Svelte
// block, not a function.
fn (c &Checker) svelte_wrapper_parameter(name C.vt_node) bool {
	if !c.is_svelte() || node_start(name) < c.svelte.doc.lint_start {
		return false
	}
	mut node := node_parent(name) or { return false }
	for node_kind(node) !in ['arrow_function', 'function_declaration'] {
		if node_kind(node) in svelte_other_functions {
			return false
		}
		node = node_parent(node) or { return false }
	}
	return c.svelte.doc.lint_to_file(node_start(node), false) < 0
}

// svelte_other_functions are the functions and signatures that are never a wrapper.
const svelte_other_functions = ['function_expression', 'generator_function',
	'generator_function_declaration', 'method_definition', 'method_signature',
	'abstract_method_signature', 'function_signature', 'function_type', 'constructor_type',
	'call_signature', 'construct_signature']

// svelte_source_tokens are the tokens and comments svelte-eslint-parser gives ESLint for the file
// (the script's, the markup's and the template expressions'), at their offsets of the file, which
// are offsets of the source text too (the lint text starts with the file): for the rules that walk
// every token or comment of the file. They have no node.
fn (mut c Checker) svelte_source_tokens() &SourceTokens {
	if c.svelte.tokens != unsafe { nil } {
		return c.svelte.tokens
	}
	doc := c.svelte.doc
	mut all := []SourceToken{cap: doc.tokens.len + doc.comments.len}
	mut tokens := []SourceToken{cap: doc.tokens.len}
	mut comments := []SourceToken{cap: doc.comments.len}
	mut i := 0
	mut j := 0
	for i < doc.tokens.len || j < doc.comments.len {
		take_comment := j < doc.comments.len
			&& (i >= doc.tokens.len || doc.comments[j].start < doc.tokens[i].start)
		given := if take_comment { doc.comments[j] } else { doc.tokens[i] }
		token := SourceToken{
			start: given.start
			end:   given.end
			kind:  sti_svelte_token_kind(given.typ)
		}
		all << token
		if take_comment {
			comments << token
			j++
		} else {
			tokens << token
			i++
		}
	}
	c.svelte.tokens = &SourceTokens{
		tokens:   tokens
		comments: comments
		all:      all
	}
	return c.svelte.tokens
}

// svelte_tag_tokens gives the tokens of the lint code with those of the names and the ends of the
// <script> tags, which svelte-eslint-parser has among them: ESLint's token queries find the `>` of the
// start tag before the first token of the script, and the `<` of the end tag after its last one. The
// empty blocks the lint code has between two scripts go.
fn (c &Checker) svelte_tag_tokens(tokens &SourceTokens, root C.vt_node) &SourceTokens {
	doc := c.svelte.doc
	mut tags := []SourceToken{}
	for script in doc.nodes {
		if script.typ != .script_element || script.start_tag < 0 {
			continue
		}
		open := doc.nodes[script.start_tag]
		content_start := open.end
		content_end := if script.end_tag >= 0 {
			doc.nodes[script.end_tag].start
		} else {
			script.end
		}
		mut in_open := []SourceToken{}
		for token in doc.tokens {
			if token.start < script.start || token.end > script.end
				|| (token.start >= content_start && token.end <= content_end) {
				continue
			}
			tag := SourceToken{
				start: token.start
				end:   token.end
				kind:  sti_svelte_token_kind(token.typ)
				node:  root
			}
			if token.start < content_start {
				in_open << tag
			} else {
				tags << tag
			}
		}
		// `<`, `script` and `>`: the attributes are not in the lint code.
		for k, tag in in_open {
			if k < 2 || k == in_open.len - 1 {
				tags << tag
			}
		}
	}
	if tags.len == 0 {
		return tokens
	}
	tags.sort(a.start < b.start)
	return &SourceTokens{
		tokens:   svelte_with_tags(tokens.tokens, tags, doc.lint_blocks)
		comments: tokens.comments
		all:      svelte_with_tags(tokens.all, tags, doc.lint_blocks)
	}
}

// svelte_with_tags puts the tokens of the tags among those of the list, and takes the blocks away.
fn svelte_with_tags(list []SourceToken, tags []SourceToken, blocks []int) []SourceToken {
	mut out := []SourceToken{cap: list.len + tags.len}
	mut next := 0
	for token in list {
		if token.start in blocks || token.start - 1 in blocks {
			continue
		}
		for next < tags.len && tags[next].start < token.start {
			out << tags[next]
			next++
		}
		out << token
	}
	for next < tags.len {
		out << tags[next]
		next++
	}
	return out
}

// svelte_file_tree is the lint tree with its nodes at their offsets of the file, for the rules that
// compare lines or places of the template with the rest of the file. A node of a wrapper is where the
// nodes in it are (-1 without any).
fn (mut c Checker) svelte_file_tree(t &estree.EsTree) &estree.EsTree {
	if c.svelte.file_tree != unsafe { nil } {
		return c.svelte.file_tree
	}
	doc := c.svelte.doc
	mut nodes := t.nodes.clone()
	for i in 0 .. nodes.len {
		if nodes[i].start < doc.lint_start {
			continue
		}
		start := doc.lint_to_file(nodes[i].start, false)
		nodes[i].start = start
		nodes[i].end = if start < 0 { -1 } else { doc.lint_end_to_file(nodes[i].end) }
	}
	for step in t.steps() {
		if !step.leave || nodes[step.node].start >= 0 {
			continue
		}
		mut start := -1
		mut end := -1
		for child in t.children(step.node) {
			if nodes[child].start < 0 {
				continue
			}
			if start < 0 || nodes[child].start < start {
				start = nodes[child].start
			}
			if nodes[child].end > end {
				end = nodes[child].end
			}
		}
		nodes[step.node].start = start
		nodes[step.node].end = end
	}
	if t.root >= 0 {
		nodes[t.root].start = 0
		nodes[t.root].end = doc.src.len
	}
	c.svelte.file_tree = &estree.EsTree{
		nodes:       nodes
		lists:       t.lists
		root:        t.root
		src:         t.src
		line_starts: t.line_starts
		line_units:  t.line_units
		visit:       t.visit
		foreign:     t.foreign.clone()
	}
	return c.svelte.file_tree
}

// file_tree is the tree of the file at the file's offsets: the tree itself, but for a .svelte file.
fn (mut c Checker) file_tree(t &estree.EsTree) &estree.EsTree {
	return if c.is_svelte() { c.svelte_file_tree(t) } else { t }
}

// file_view are file_tree and the tokens of the file as ESLint has them, at the file's offsets.
fn (mut c Checker) file_view(t &estree.EsTree) (&estree.EsTree, &SourceTokens) {
	if c.is_svelte() {
		return c.svelte_file_tree(t), c.svelte_source_tokens()
	}
	return t, c.un_tokens(t)
}

// file_comments are the comments of the file, in order (getAllComments), at the file's offsets: a
// .svelte file has some in its tags, which the lint code does not.
fn (mut c Checker) file_comments(root C.vt_node) []SourceToken {
	if c.is_svelte() {
		return c.svelte_source_tokens().comments
	}
	return c.source_tokens(root).comments
}

// comment_places is file_comments for the rules that need no token: the places of the tree's comments.
fn (mut c Checker) comment_places(root C.vt_node) []Ident {
	if c.is_svelte() {
		return c.svelte_source_tokens().comments.map(c.position_range(it.start, it.end))
	}
	if c.is_vue() && c.vue.doc.script.combined {
		return c.source_tokens(root).comments.map(c.position_range(it.start, it.end))
	}
	return c.nodes_of_kind(root, c'comment').map(position_of(it))
}

// file_offset is where the file has a byte offset of the tree (`end`: it ends a range): the offset
// itself, but in the template part of a .svelte file's lint code (and on a wrapper's character, which
// the file does not have).
fn (c &Checker) file_offset(offset int, end bool) int {
	if !c.is_svelte() || offset < c.svelte.doc.lint_start {
		return offset
	}
	at := c.svelte.doc.lint_to_file(offset, end)
	return if at < 0 { offset } else { at }
}

// file_has tells whether the character at a byte offset of the tree is in the file, not in the wrapper of
// a block or a tag of a .svelte file's template.
fn (c &Checker) file_has(offset int) bool {
	return !c.is_svelte() || offset < c.svelte.doc.lint_start
		|| c.svelte.doc.lint_to_file(offset, false) >= 0
}

// svelte_tree_in_file_order is the lint tree with the statements of its Program in the order ESLint's
// traversal visits them, that of the file: what the template has before a script comes before it.
fn (mut c Checker) svelte_tree_in_file_order(t &estree.EsTree) &estree.EsTree {
	body := t.prop(t.root, .body) or { return t }
	statements := t.lists[body.idx]
	f := c.svelte_file_tree(t)
	mut places := []int{cap: statements.len}
	mut ordered := true
	for st in statements {
		// A block that ends a script is after it.
		previous := if places.len > 0 { places.last() } else { 0 }
		places << if f.nodes[st].start < 0 { previous } else { f.nodes[st].start }
		if places.last() < previous {
			ordered = false
		}
	}
	if ordered {
		return t
	}
	mut order := []int{len: statements.len, init: index}
	order.sort_with_compare(fn [places] (a &int, b &int) int {
		return if places[*a] != places[*b] { places[*a] - places[*b] } else { *a - *b }
	})
	mut lists := t.lists.clone()
	lists[body.idx] = order.map(statements[it])
	return &estree.EsTree{
		nodes:             t.nodes
		lists:             lists
		root:              t.root
		src:               t.src
		line_starts:       t.line_starts
		line_units:        t.line_units
		visit:             t.visit
		foreign:           t.foreign
		foreign_props:     t.foreign_props
		statement_owners:  t.statement_owners
		wrapper_functions: t.wrapper_functions
	}
}

// svelte_file_fixes are the fixes of a report at the file's offsets, when the file has them all: ESLint
// merges them with the text of the file between them, also those of the script and the template.
fn (c &Checker) svelte_file_fixes(fixes []Fix) []Fix {
	doc := c.svelte.doc
	if fixes.all(it.end < doc.lint_start) {
		return fixes
	}
	mut out := []Fix{cap: fixes.len}
	for fix in fixes {
		moved := svelte_move_fix(doc, fix) or { return fixes }
		for other in out {
			if moved.start < other.end && other.start < moved.end {
				return fixes
			}
		}
		out << moved
	}
	return out
}

// svelte_generics_alias_rules are the rules that report on the tokens the lint code's type aliases
// of the `generics` attribute add (`type`, `=`, `;`), which a TSTypeParameter does not have.
const svelte_generics_alias_rules = [stylistic_space_infix_ops, stylistic_semi_spacing, stylistic_semi,
	stylistic_semi_style, stylistic_no_extra_semi, stylistic_keyword_spacing,
	stylistic_operator_linebreak, consistent_type_definitions]

// svelte_wrapper_statement: the statement is a wrapper of the lint code's template part (it starts
// with a character of its own), whose expression is in no statement for ESLint, or the empty block
// between two scripts.
fn (c &Checker) svelte_wrapper_statement(n C.vt_node) bool {
	return c.is_svelte() && c.svelte.doc.lint_to_file(node_start(n), false) < 0
}

// svelte_wrapper_es_statement is svelte_wrapper_statement for an ESTree node.
fn (c &Checker) svelte_wrapper_es_statement(t &estree.EsTree, node int) bool {
	return c.is_svelte() && c.svelte.doc.lint_to_file(t.nodes[node].start, false) < 0
}

// svelte_function_bindings: the SequenceExpression is the `() => a, (v) => b` of a `bind:` directive,
// a SvelteFunctionBindingsExpression for ESLint.
fn (c &Checker) svelte_function_bindings(t &estree.EsTree, node int) bool {
	return node in c.svelte.function_bindings && t.typ(node) == .sequence_expression
}

// svelte_wrapper_function: the function is a wrapper of the lint code (of {#each}, let:, {:then},
// {:catch} or {#snippet}): for ESLint its parameters are of a Svelte node, not of a function.
fn (c &Checker) svelte_wrapper_function(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.arrow_function_expression, .function_declaration]
		&& c.svelte_wrapper_es_statement(t, node)
}

// svelte_outer_statements: the statements of the node are for ESLint in a Svelte node (the <script>
// element, a tag or a block of the template), which is no statement list for its rules: the Program of
// the lint code, or a block of a wrapper.
fn (c &Checker) svelte_outer_statements(t &estree.EsTree, parent int) bool {
	return c.is_svelte() && (parent == t.root || c.svelte_wrapper_es_statement(t, parent))
}

// svelte_script_start is where the <script> of a .svelte file `offset` is in starts (0 without one).
fn (c &Checker) svelte_script_start(offset int) int {
	if c.is_svelte() {
		for node in c.svelte.doc.nodes {
			if node.typ == .script_element && node.start <= offset && offset < node.end {
				return node.start
			}
		}
	}
	return 0
}

// svelte_reactive_es_statement is is_svelte_reactive_statement for a node of the lint tree.
fn (c &Checker) svelte_reactive_es_statement(t &estree.EsTree, node int) bool {
	if !c.is_svelte() || node < 0 || t.typ(node) != .labeled_statement
		|| t.nodes[node].parent != t.root || t.nodes[node].start >= c.svelte.doc.lint_start {
		return false
	}
	label := t.node(node, .label) or { return false }
	return (t.string_of(label, .name) or { '' }) == '\$'
}

// SvelteModuleView is the `.svelte.ts` module the Checker lints: tsgo has its virtual code, the
// file with `inserted` bytes of declarations at byte offset `at` (svelte.ModuleVirtual); the
// positions of the file after `at` are that many units further in it.
struct SvelteModuleView {
	on       bool
	code     string
	at       int
	at_unit  int
	inserted int
}

// set_svelte_module makes the next lint_file lint a `.svelte.ts` module whose virtual code tsgo
// has (`src` is the file's text).
pub fn (mut c Checker) set_svelte_module(src string, code string, at int, inserted int) {
	c.svelte_module = SvelteModuleView{
		on:       inserted > 0
		code:     code
		at:       at
		at_unit:  offsets.utf16_offsets(src, [at])[0]
		inserted: inserted
	}
}

// svelte_module_units moves UTF-16 offsets of the file to the virtual code of a module.
fn (c &Checker) svelte_module_units(units []int) []int {
	if !c.svelte_module.on {
		return units
	}
	m := c.svelte_module
	return units.map(if it >= m.at_unit { it + m.inserted } else { it })
}

// svelte_module_file_unit moves a UTF-16 offset of a module's virtual code to the file (the
// declarations are where they are inserted).
fn (c &Checker) svelte_module_file_unit(unit int) int {
	if !c.svelte_module.on {
		return unit
	}
	m := c.svelte_module
	return if unit >= m.at_unit + m.inserted {
		unit - m.inserted
	} else if unit >= m.at_unit {
		m.at_unit
	} else {
		unit
	}
}

// svelte_module_file_byte is svelte_module_file_unit for a byte offset.
fn (c &Checker) svelte_module_file_byte(b int) int {
	if !c.svelte_module.on {
		return b
	}
	m := c.svelte_module
	return if b >= m.at + m.inserted {
		b - m.inserted
	} else if b >= m.at {
		m.at
	} else {
		b
	}
}

// svelte_wrapper_node: the node starts on a character of a wrapper of the lint code's template
// part (it has no counterpart in the virtual code, and is no node of ESLint's).
fn (c &Checker) svelte_wrapper_node(n C.vt_node) bool {
	return c.svelte_wrapper_statement(n)
}
