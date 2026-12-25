module rules

import estree
import time
import x.json2

// Port of the `@stylistic/padding-line-between-statements` rule of @stylistic/eslint-plugin 6.1.1,
// with its options (a list of `blankLine`, `prev` and `next`, whose statements are types or
// selectors with a `lineMode`) and its fixes. The selectors run on the esquery module.

const spls_messages = {
	'unexpectedBlankLine': 'Unexpected blank line before this statement.'
	'expectedBlankLine':   'Expected blank line before this statement.'
}

// SplsMatcher is a type of statement, or a selector with its lineMode.
struct SplsMatcher {
	text        string
	is_selector bool
	line_mode   string
}

struct SplsConfig {
	blank_line string
	previous   []SplsMatcher
	next       []SplsMatcher
}

fn spls_matchers(value json2.Any) []SplsMatcher {
	if value is []json2.Any {
		mut out := []SplsMatcher{}
		for item in value {
			out << spls_matchers(item)
		}
		return out
	}
	if value is map[string]json2.Any {
		return [
			SplsMatcher{
				text:        spls_string(value, 'selector')
				is_selector: true
				line_mode:   spls_string(value, 'lineMode')
			},
		]
	}
	if value is string {
		return [SplsMatcher{
			text: value
		}]
	}
	return []
}

fn spls_string(object map[string]json2.Any, key string) string {
	return sty_option_string([object[key] or { json2.Any('') }], 0, '')
}

fn spls_options(given []json2.Any) ![]SplsConfig {
	mut out := []SplsConfig{}
	for option in given {
		if option is map[string]json2.Any {
			out << SplsConfig{
				blank_line: spls_string(option, 'blankLine')
				previous:   spls_matchers(option['prev'] or { json2.Any(json2.Null{}) })
				next:       spls_matchers(option['next'] or { json2.Any(json2.Null{}) })
			}
		}
	}
	return out
}

// The nodes whose statements have a scope of their own, and those the rule verifies as statements
// too when it enters them.
const spls_scopes = [estree.NodeType.program, .block_statement, .switch_statement, .switch_case,
	.static_block, .ts_interface_body, .ts_module_block, .ts_type_literal, .ts_declare_function,
	.ts_method_signature]
const spls_verified_scopes = [estree.NodeType.switch_case, .ts_declare_function, .ts_method_signature]

const spls_parents = [estree.NodeType.block_statement, .program, .static_block, .switch_case,
	.switch_statement, .ts_interface_body, .ts_module_block, .ts_type_literal]

struct SplsPair {
	previous int
	next     int
}

struct SplsCtx {
	c       &Checker
	t       &estree.EsTree
	tokens  &SourceTokens
	configs []SplsConfig
	// The nodes each selector matches, by spls_match_key.
	matched map[string]bool
}

fn (mut c Checker) lint_stylistic_padding_line_between_statements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	configs := spls_options(c.rule_options(stylistic_padding_line_between_statements))!
	if configs.len == 0 {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	mut selectors := []string{}
	for config in configs {
		for matchers in [config.previous, config.next] {
			for matcher in matchers {
				if matcher.is_selector && matcher.text !in selectors {
					selectors << matcher.text
				}
			}
		}
	}
	mut matched := map[string]bool{}
	if selectors.len > 0 {
		for m in c.selector_matches(t, selectors)! {
			matched[spls_match_key(m.node, selectors[m.selector])] = true
		}
	}
	x := SplsCtx{
		c:       c
		t:       t
		tokens:  c.un_tokens(t)
		configs: configs
		matched: matched
	}
	for pair in x.pairs(selectors)! {
		stats.checked++
		x.verify(pair, mut findings)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn spls_match_key(node int, selector string) string {
	return '${node} ${selector}'
}

// pairs are the pairs of consecutive statements (pendingPairs). A selector with the name of one of
// the listeners of the rule takes its place, as the object of listeners has one per name.
fn (x &SplsCtx) pairs(selectors []string) ![]SplsPair {
	t := x.t
	mut pairs := []SplsPair{}
	if 'Program:exit' in selectors {
		return pairs
	}
	// The previous statement of each scope, -1 before the first one.
	mut scopes := []int{}
	for step in t.steps() {
		node := step.node
		typ := t.typ(node)
		name := typ.type_name()
		if step.leave {
			if typ in spls_scopes && scopes.len > 0 && '${name}:exit' !in selectors {
				scopes.pop()
			}
			continue
		}
		is_statement := (name.ends_with('Statement') || name.ends_with('Declaration'))
			&& ':statement' !in selectors
		is_scope := typ in spls_scopes && name !in selectors
		if is_statement || (is_scope && typ in spls_verified_scopes) {
			parent := t.nodes[node].parent
			if parent >= 0 && t.typ(parent) in spls_parents
				&& !x.c.svelte_outer_statements(t, parent) {
				if scopes.len == 0 {
					return error("Cannot read properties of null (reading 'prevNode')")
				}
				if scopes.last() >= 0 {
					pairs << SplsPair{
						previous: scopes.last()
						next:     node
					}
				}
				scopes[scopes.len - 1] = node
			}
		}
		if is_scope {
			scopes << -1
		}
	}
	return pairs
}

// verify is the check of a pair of verifyPendingPairs.
fn (x &SplsCtx) verify(pair SplsPair, mut findings []Finding) {
	match x.padding_type(pair) {
		'never' { x.verify_never(pair, mut findings) }
		'always' { x.verify_always(pair, mut findings) }
		else {}
	}
}

// padding_type ports getPaddingType: the last configuration that matches decides.
fn (x &SplsCtx) padding_type(pair SplsPair) string {
	for i := x.configs.len - 1; i >= 0; i-- {
		if x.matches(pair.previous, x.configs[i].previous)
			&& x.matches(pair.next, x.configs[i].next) {
			return x.configs[i].blank_line
		}
	}
	return 'any'
}

// matches ports match.
fn (x &SplsCtx) matches(statement int, matchers []SplsMatcher) bool {
	mut node := statement
	for x.t.typ(node) == .labeled_statement {
		node = x.t.node(node, .body) or { break }
	}
	for matcher in matchers {
		if matcher.is_selector {
			if spls_match_key(node, matcher.text) !in x.matched {
				continue
			}
			single_line := slay_is_single_line(x.t, node)
			if (matcher.line_mode == 'singleline' && !single_line)
				|| (matcher.line_mode == 'multiline' && single_line) {
				continue
			}
			return true
		}
		if x.is_type(node, matcher.text) {
			return true
		}
	}
	return false
}

// is_type is the test of a type of StatementTypes.
fn (x &SplsCtx) is_type(node int, name string) bool {
	if name.starts_with('singleline-') {
		return slay_is_single_line(x.t, node) && x.is_type(node, name['singleline-'.len..])
	}
	if name.starts_with('multiline-') {
		return !slay_is_single_line(x.t, node) && x.is_type(node, name['multiline-'.len..])
	}
	t := x.t
	typ := t.typ(node)
	return match name {
		'*' {
			true
		}
		'block-like' {
			x.is_block_like(node)
		}
		'exports' {
			x.is_cjs_export(node)
		}
		'require' {
			x.is_cjs_require(node)
		}
		'directive' {
			x.is_directive_prologue(node)
		}
		'expression' {
			typ == .expression_statement && !x.is_directive_prologue(node)
		}
		'iife' {
			x.is_iife(node)
		}
		'block' {
			typ == .block_statement
		}
		'empty' {
			typ == .empty_statement
		}
		'function' {
			typ == .function_declaration
		}
		'ts-method' {
			typ == .ts_method_signature
		}
		'function-overload' {
			typ == .ts_declare_function
		}
		'using' {
			typ == .variable_declaration
				&& (t.string_of(node, .kind) or { '' }) in ['using', 'await using']
		}
		'cjs-export' {
			x.is_cjs_export_text(node)
		}
		'cjs-import' {
			x.is_cjs_import_text(node)
		}
		'return' {
			typ == .return_statement
		}
		'break' {
			typ == .break_statement
		}
		'continue' {
			typ == .continue_statement
		}
		'debugger' {
			typ == .debugger_statement
		}
		'do' {
			typ == .do_while_statement
		}
		'for' {
			typ in [.for_statement, .for_in_statement, .for_of_statement]
		}
		'if' {
			typ == .if_statement
		}
		'import' {
			typ == .import_declaration
		}
		'switch' {
			typ == .switch_statement
		}
		'throw' {
			typ == .throw_statement
		}
		'try' {
			typ == .try_statement
		}
		'while' {
			typ == .while_statement
		}
		'with' {
			typ == .with_statement
		}
		// The first word of the statement tells these ones: `declare`, `abstract`, `const enum` or a
		// decorator make it another.
		'export' {
			typ in [.export_all_declaration, .export_default_declaration, .export_named_declaration]
				&& x.starts_with_word(node, name)
		}
		'var', 'let', 'const' {
			typ == .variable_declaration && x.starts_with_word(node, name)
		}
		'type' {
			typ == .ts_type_alias_declaration && x.starts_with_word(node, name)
		}
		'case' {
			typ == .switch_case && x.starts_with_word(node, name)
		}
		'default' {
			typ in [.switch_case, .export_default_declaration] && x.starts_with_word(node, name)
		}
		'class' {
			typ == .class_declaration && x.starts_with_word(node, name)
		}
		'enum' {
			typ == .ts_enum_declaration && x.starts_with_word(node, name)
		}
		'interface' {
			typ == .ts_interface_declaration && x.starts_with_word(node, name)
		}
		else {
			false
		}
	}
}

// starts_with_word is `sourceCode.getFirstToken(node)?.value === keyword`.
fn (x &SplsCtx) starts_with_word(node int, word string) bool {
	token := x.tokens.after(x.t.nodes[node].start, false) or { return false }
	return x.c.token_text(token) == word
}

// is_iife ports isIIFEStatement.
fn (x &SplsCtx) is_iife(node int) bool {
	t := x.t
	if t.typ(node) != .expression_statement {
		return false
	}
	mut expression := es_tree_skip_chain(t, t.node(node, .expression) or { return false })
	if t.typ(expression) == .unary_expression {
		expression = es_tree_skip_chain(t, t.node(expression, .argument) or { return false })
	}
	if t.typ(expression) != .call_expression {
		return false
	}
	mut callee := t.node(expression, .callee) or { return false }
	for t.typ(callee) == .sequence_expression {
		items := t.list(callee, .expressions) or { return false }
		callee = items.last()
	}
	return t.typ(callee) in [.arrow_function_expression, .function_declaration, .function_expression]
}

// is_cjs_require ports isCJSRequire.
fn (x &SplsCtx) is_cjs_require(node int) bool {
	mut call := x.first_init(node) or { return false }
	for x.t.typ(call) == .member_expression {
		call = x.t.node(call, .object) or { return false }
	}
	return x.t.typ(call) == .call_expression
		&& es_tree_is_specific_id(x.t, x.t.node(call, .callee) or { -1 }, 'require')
}

// first_init is the initializer of the first variable of a declaration.
fn (x &SplsCtx) first_init(node int) ?int {
	if x.t.typ(node) != .variable_declaration {
		return none
	}
	declarations := x.t.list(node, .declarations)?
	if declarations.len == 0 {
		return none
	}
	return x.t.node(declarations[0], .init)
}

// is_block_like ports isBlockLikeStatement.
fn (x &SplsCtx) is_block_like(node int) bool {
	t := x.t
	if t.typ(node) == .do_while_statement {
		body := t.node(node, .body) or { -1 }
		if body >= 0 && t.typ(body) == .block_statement {
			return true
		}
	}
	if x.is_iife(node) {
		return true
	}
	last := x.c.slay_last_token_not_semicolon(t, x.tokens, node) or { return false }
	if !x.c.token_is(last, '}') {
		return false
	}
	owner := sty_node_by_range_index(t, last.start)
	return owner >= 0 && t.typ(owner) in [.block_statement, .switch_statement]
}

// is_directive ports isDirective.
fn (x &SplsCtx) is_directive(node int) bool {
	t := x.t
	parent := t.nodes[node].parent
	if t.typ(node) != .expression_statement || parent < 0 {
		return false
	}
	// isTopLevelExpressionStatement
	if t.typ(parent) != .program {
		holder := t.nodes[parent].parent
		if t.typ(parent) != .block_statement || holder < 0
			|| t.typ(holder) !in [.arrow_function_expression, .function_declaration,
				.function_expression] {
			return false
		}
	}
	expression := t.node(node, .expression) or { return false }
	return t.typ(expression) == .literal && t.get(expression, .value) is string
		&& !x.c.un_is_parenthesized(t, x.tokens, expression)
}

// is_directive_prologue ports isDirectivePrologue.
fn (x &SplsCtx) is_directive_prologue(node int) bool {
	if !x.is_directive(node) {
		return false
	}
	for sibling in x.t.list(x.t.nodes[node].parent, .body) or { return false } {
		if sibling == node {
			break
		}
		if !x.is_directive(sibling) {
			return false
		}
	}
	return true
}

// assigned is the left side of a statement that is an assignment.
fn (x &SplsCtx) assigned(node int) ?int {
	if x.t.typ(node) != .expression_statement {
		return none
	}
	expression := x.t.node(node, .expression)?
	if x.t.typ(expression) != .assignment_expression {
		return none
	}
	return x.t.node(expression, .left)
}

// is_cjs_export ports isCJSExport.
fn (x &SplsCtx) is_cjs_export(node int) bool {
	t := x.t
	mut left := x.assigned(node) or { return false }
	if t.typ(left) != .member_expression {
		return false
	}
	mut object := t.node(left, .object) or { return false }
	for t.typ(object) == .member_expression {
		left = object
		object = t.node(left, .object) or { return false }
	}
	return es_tree_is_specific_id(t, object, 'exports')
		|| (es_tree_is_specific_id(t, object, 'module')
			&& es_tree_is_specific_id(t, t.node(left, .property) or { -1 }, 'exports'))
}

// is_cjs_export_text is CJS_EXPORT on the text of the left side of an assignment:
// `/^(?:module\s*\.\s*)?exports(?:\s*\.|\s*\[|$)/u`.
fn (x &SplsCtx) is_cjs_export_text(node int) bool {
	left := x.assigned(node) or { return false }
	mut text := x.c.src[x.t.nodes[left].start..x.t.nodes[left].end]
	if text.starts_with('module') {
		text = text['module'.len..]
		text = text[slay_space_prefix(text)..]
		if !text.starts_with('.') {
			return false
		}
		text = text[1..]
		text = text[slay_space_prefix(text)..]
	}
	if !text.starts_with('exports') {
		return false
	}
	text = text['exports'.len..]
	rest := text[slay_space_prefix(text)..]
	return text == '' || rest.starts_with('.') || rest.starts_with('[')
}

// is_cjs_import_text is CJS_IMPORT on the text of the first initializer: `/^require\(/u`.
fn (x &SplsCtx) is_cjs_import_text(node int) bool {
	init := x.first_init(node) or { return false }
	return x.c.src[x.t.nodes[init].start..x.t.nodes[init].end].starts_with('require(')
}

// actual_last_token ports getActualLastToken: not the semicolon of a style without them.
fn (x &SplsCtx) actual_last_token(node int) ?SourceToken {
	semicolon := un_last_token(x.t, x.tokens, node)?
	previous := x.tokens.before(semicolon.start, false) or { return semicolon }
	next := x.tokens.after(semicolon.end, false) or { return semicolon }
	if previous.start >= x.t.nodes[node].start && x.c.token_is(semicolon, ';')
		&& !sty_same_line(x.t, previous, semicolon) && sty_same_line(x.t, semicolon, next) {
		return previous
	}
	return semicolon
}

// padding_lines ports getPaddingLineSequences: the tokens and comments with blank lines between.
fn (x &SplsCtx) padding_lines(pair SplsPair) [][]SourceToken {
	mut out := [][]SourceToken{}
	mut previous := x.actual_last_token(pair.previous) or { return out }
	next_start := x.t.nodes[pair.next].start
	if x.t.line_of(next_start) - x.t.line_of(previous.end) < 2 {
		return out
	}
	for previous.start < next_start {
		token := x.tokens.after(previous.end, true) or { break }
		if x.t.line_of(token.start) - x.t.line_of(previous.end) >= 2 {
			out << [previous, token]
		}
		previous = token
	}
	return out
}

// report is the report of a statement, whose place ends with its first line (getReportLoc).
fn (x &SplsCtx) report(node int, message_id string, fix ?Fix) Finding {
	n := x.t.nodes[node]
	single_line := slay_is_single_line(x.t, node)
	mut end := n.end
	if !single_line {
		end, _ = sntr_line_end(x.c.src, n.start)
	}
	finding := Finding{
		stmt:         x.c.position_range(n.start, end)
		message_id:   message_id
		text_loc_end: !single_line
		has_fix:      fix != none
		fix:          fix or { Fix{} }
	}
	return if single_line { finding } else { x.c.ends_with_parser_line(finding, n.start) }
}

// verify_never ports verifyForNever.
fn (x &SplsCtx) verify_never(pair SplsPair, mut findings []Finding) {
	padding := x.padding_lines(pair)
	if padding.len == 0 {
		return
	}
	mut fix := ?Fix(none)
	if padding.len == 1 {
		start := padding[0][0].end
		end := padding[0][1].start
		fix = fix_replace_range(start, end, spls_without_padding(x.c.src[start..end]))
	}
	findings << x.report(pair.next, 'unexpectedBlankLine', fix)
}

// spls_without_padding replaces PADDING_LINE_SEQUENCE, `/^(\s*?LT)\s*LT(\s*;?)$/u` with LT a class of
// characters (a CRLF is two of them), by its two groups: the text up to its first line terminator
// and what follows the last one.
fn spls_without_padding(text string) string {
	if !slay_is_white_spaces(text) {
		return text
	}
	mut first_end := -1
	mut last_start := -1
	mut last_end := -1
	mut i := 0
	for i < text.len {
		length := utf8_char_len(text[i])
		if text[i] in [`\r`, `\n`] || text[i..i + length] in ['\u2028', '\u2029'] {
			if first_end < 0 {
				first_end = i + length
			}
			last_start = i
			last_end = i + length
		}
		i += length
	}
	if first_end < 0 || last_start < first_end {
		return text
	}
	return text[..first_end] + text[last_end..]
}

// verify_always ports verifyForAlways.
fn (x &SplsCtx) verify_always(pair SplsPair, mut findings []Finding) {
	if x.padding_lines(pair).len > 0 {
		return
	}
	mut previous := x.actual_last_token(pair.previous) or { return }
	next_start := x.t.nodes[pair.next].start
	// The blank line goes after the trailing comments of the previous statement.
	mut following := next_start
	for token in x.tokens.inside(previous.end, next_start, true) {
		if !sty_same_line(x.t, previous, token) {
			following = token.start
			break
		}
		previous = token
	}
	text := if sty_same_line_offsets(x.t, previous.end, following) { '\n\n' } else { '\n' }
	findings << x.report(pair.next, 'expectedBlankLine', fix_insert_at(previous.end, text))
}
