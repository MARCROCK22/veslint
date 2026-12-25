module rules

import estree
import json2
import jsregexp
import regexpp
import treesitter
import tsgo { SignatureResponse, SymbolResponse, TypeResponse, handle_index, handle_path }
import vue

// Helpers of eslint-plugin-unicorn 81.0.2 (rules/utils, rules/fix, rules/ast and rules/shared), with
// those of unicorn_utils.v, unicorn_utils_types.v and unicorn_utils_c.v. Offsets are bytes of the
// source.

// UnbRange is a range of the source, in bytes.
struct UnbRange {
	start int
	end   int
}

// unb_node_range is the range of an ESTree node.
fn unb_node_range(t &estree.EsTree, node int) UnbRange {
	return UnbRange{t.nodes[node].start, t.nodes[node].end}
}

// unb_comment_value is the value of a comment token: its text without `//`, `/*` and `*/`.
fn (c &Checker) unb_comment_value(comment SourceToken) string {
	text := c.src[comment.start..comment.end]
	return match comment.kind {
		.block_comment {
			// Only a .css file can end inside a comment.
			if text.len >= 4 && text.ends_with('*/') {
				text[2..text.len - 2]
			} else {
				uncss_slice_units(text, 2, -2)
			}
		}
		else { text[2..] }
	}
}

// unb_is_disable_or_enable_directive ports isEslintDisableOrEnableDirective (utils/
// eslint-directive.js): the comment is one of the directives of sourceCode.getDisableDirectives()
// (a `disable`, `enable`, `disable-line` or `disable-next-line` one).
fn (c &Checker) unb_is_disable_or_enable_directive(comment SourceToken) bool {
	if comment.kind == .shebang_comment {
		return false
	}
	label, _, _ := parse_directive(c.unb_comment_value(comment)) or { return false }
	if label !in ['eslint-disable', 'eslint-enable', 'eslint-disable-line', 'eslint-disable-next-line'] {
		return false
	}
	if comment.kind == .line_comment && label !in ['eslint-disable-line', 'eslint-disable-next-line'] {
		return false
	}
	// A multi-line `eslint-disable-line` is a problem, not a directive.
	if label == 'eslint-disable-line' && es_has_line_break(c.src[comment.start..comment.end]) {
		return false
	}
	return true
}

// unb_would_remove_comments ports wouldRemoveComments (utils/comments.js): replacing or removing
// the range would remove a comment that is inside it and outside every preserved range (with
// `ignore_directives`, disable and enable directives do not count).
fn (c &Checker) unb_would_remove_comments(tokens &SourceTokens, replaced UnbRange, preserved []UnbRange, ignore_directives bool) bool {
	for comment in tokens.comments_inside(replaced.start, replaced.end) {
		if comment.end > replaced.end {
			continue
		}
		if preserved.any(comment.start >= it.start && comment.end <= it.end) {
			continue
		}
		if ignore_directives && c.unb_is_disable_or_enable_directive(comment) {
			continue
		}
		return true
	}
	return false
}

// unb_has_non_directive_comment ports hasNonDirectiveComment (utils/comments.js).
fn (c &Checker) unb_has_non_directive_comment(tokens &SourceTokens, replaced UnbRange, preserved []UnbRange) bool {
	return c.unb_would_remove_comments(tokens, replaced, preserved, true)
}

// unb_parenthesized_range is getParenthesizedRange as an UnbRange.
fn (c &Checker) unb_parenthesized_range(t &estree.EsTree, tokens &SourceTokens, node int) UnbRange {
	start, end := c.un_parenthesized_range(t, tokens, node)
	return UnbRange{start, end}
}

// unb_linebreak ports getLinebreak (utils/get-linebreak.js): the first line ending of the file, or
// `\n` for a file of one line.
fn (c &Checker) unb_linebreak() string {
	for i := 0; i < c.src.len; i++ {
		match c.src[i] {
			`\r` {
				return if i + 1 < c.src.len && c.src[i + 1] == `\n` { '\r\n' } else { '\r' }
			}
			`\n` {
				return '\n'
			}
			0xe2 {
				// U+2028 and U+2029: E2 80 A8 and E2 80 A9.
				if i + 2 < c.src.len && c.src[i + 1] == 0x80 && c.src[i + 2] in [
					u8(0xa8),
					0xa9,
				] {
					return c.src[i..i + 3]
				}
			}
			else {}
		}
	}
	return '\n'
}

// unb_template_snippet is the piece of a Vue template the rule runs on (checkVueTemplate), none when it
// runs on the file. There getTokenStore(context, node) is not the sourceCode.
fn (c &Checker) unb_template_snippet() ?&vue.Snippet {
	if c.vue_wrap_text.snippet == unsafe { nil } {
		return none
	}
	return c.vue_wrap_text.snippet
}

// unb_is_in_vue_template_statement ports isInVueTemplateStatement: the node is in a statement of the
// template (of an `@event`, or of the body of a function), where the fixers do not go.
fn (c &Checker) unb_is_in_vue_template_statement(t &estree.EsTree, node int) bool {
	if c.vue_wrap_text.snippet == unsafe { nil } {
		return false
	}
	mut current := node
	for current >= 0 {
		if t.typ(current) == .block_statement {
			return true
		}
		current = t.nodes[current].parent
		if name := t.foreign[current] {
			return name == 'VOnExpression'
		}
	}
	return false
}

// unb_needs_semicolon ports needsSemicolon (utils/needs-semicolon.js): whether code that
// starts with `code` and goes right after the token `before` needs a `;` first. An empty `code`
// never does; none is any code.
fn (c &Checker) unb_needs_semicolon(t &estree.EsTree, tokens &SourceTokens, before ?SourceToken, code ?string) bool {
	if text := code {
		if text == '' || text[0] !in [`[`, `(`, `/`, `\``, `+`, `-`, `*`, `,`, `.`, `<`] {
			return false
		}
	}
	token := before or { return false }
	value := c.token_text(token)
	if token.kind == .punctuator && value == ';' {
		return false
	}
	if s := c.unb_template_snippet() {
		// The nodes of a Vue template are not in the Program: the node at a token of it is the Program
		// itself, if its range has the token (a template between two scripts), or none.
		at := s.file_offset(token.start)
		return c.vue_wrap_text.program_start <= at && at < c.vue_wrap_text.program_end
			&& ((token.kind == .punctuator && value in [']', ')'])
				|| token.kind in [.string_, .null_, .boolean, .numeric, .regular_expression,
					.identifier]
				|| (token.kind == .template && value.ends_with('`')))
	}
	// Parser wrapper tokens have no node.
	last_block := un_node_by_range_index(t, token.start) or { return false }
	for node := last_block; node >= 0 && t.nodes[node].end == token.end; node = t.nodes[node].parent {
		if t.typ(node) in [.expression_statement, .variable_declaration, .return_statement,
			.throw_statement, .export_default_declaration] {
			return true
		}
	}
	last_block_parent := t.nodes[last_block].parent
	parent_type := if last_block_parent >= 0 {
		t.typ(last_block_parent)
	} else {
		estree.NodeType.program
	}
	if token.kind == .punctuator {
		if value == ']' {
			return true
		}
		if value == '}' && ((t.typ(last_block) == .block_statement && parent_type == .function_expression)
			|| (t.typ(last_block) == .class_body && parent_type == .class_expression)) {
			return true
		}
		if value == ')' {
			body_key := match t.typ(last_block) {
				.if_statement {
					?estree.Key(estree.Key.consequent)
				}
				.for_statement, .for_in_statement, .for_of_statement, .while_statement,
				.do_while_statement, .with_statement {
					?estree.Key(estree.Key.body)
				}
				else {
					?estree.Key(none)
				}
			}
			if key := body_key {
				if body := t.node(last_block, key) {
					if previous := tokens.before(t.nodes[body].start, false) {
						if previous.start == token.start {
							return false
						}
					}
				}
			}
			return true
		}
	}
	if token.kind in [.string_, .null_, .boolean, .numeric, .regular_expression] {
		return true
	}
	if token.kind == .template {
		return value.ends_with('`')
	}
	// The trailing `!`, not the opening parenthesis of `(foo)!`.
	if t.typ(last_block) == .object_expression
		|| (t.typ(last_block) == .ts_non_null_expression && value == '!')
		|| (t.typ(last_block) == .ts_type_parameter_instantiation
			&& parent_type == .ts_instantiation_expression) {
		return true
	}
	if token.kind == .identifier {
		// `for...of`
		if value == 'of' && t.typ(last_block) == .for_of_statement {
			return false
		}
		// `await`
		return !(value == 'await' && t.typ(last_block) == .await_expression)
	}
	return false
}

const unb_precedence_unary = 16
const unb_precedence_call = 18
const unb_precedence_addition = 12

// unb_operator_precedence is the precedence of a binary or logical operator (get-precedence.js).
fn unb_operator_precedence(operator string) int {
	return match operator {
		'??', '||' { 4 }
		'&&' { 5 }
		'|' { 6 }
		'^' { 7 }
		'&' { 8 }
		'==', '!=', '===', '!==' { 9 }
		'<', '<=', '>', '>=', 'in', 'instanceof' { 10 }
		'<<', '>>', '>>>' { 11 }
		'+', '-' { 12 }
		'*', '/', '%' { 13 }
		'**' { 15 }
		else { 0 }
	}
}

// unb_precedence ports getPrecedence (utils/get-precedence.js): a higher number binds tighter.
fn unb_precedence(t &estree.EsTree, node int) int {
	return match t.typ(node) {
		.sequence_expression {
			0
		}
		.assignment_expression, .arrow_function_expression, .yield_expression {
			1
		}
		.conditional_expression {
			3
		}
		.logical_expression, .binary_expression {
			unb_operator_precedence(t.string_of(node, .operator) or { '' })
		}
		.ts_as_expression, .ts_satisfies_expression {
			10
		}
		.unary_expression, .await_expression, .ts_type_assertion, .ts_non_null_expression {
			unb_precedence_unary
		}
		.update_expression {
			if t.flag(node, .prefix) or { false } { unb_precedence_unary } else { 17 }
		}
		.call_expression, .chain_expression, .import_expression {
			unb_precedence_call
		}
		.new_expression {
			19
		}
		else {
			20
		}
	}
}

// unb_should_add_parens_to_comparison ports shouldAddParenthesesToComparison (utils/
// should-add-parentheses-to-comparison.js): replacing `node` with a comparison of `operator` needs
// parentheses where it is.
fn (c &Checker) unb_should_add_parens_to_comparison(t &estree.EsTree, tokens &SourceTokens, node int, operator string) bool {
	if c.un_is_parenthesized(t, tokens, node) {
		return false
	}
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		// `(foo.length > 0).x`
		.member_expression {
			t.node(parent, .object) or { -1 } == node
		}
		// `(foo.length > 0)()`, `new (foo.length > 0)()`
		.call_expression, .new_expression {
			t.node(parent, .callee) or { -1 } == node
		}
		// `(foo.length > 0)\`x\``
		.tagged_template_expression {
			t.node(parent, .tag) or { -1 } == node
		}
		// `bar === (foo.length === 0)`, `bar + (foo.length > 0)`, `(foo.length > 0) ** 2`
		.binary_expression, .ts_as_expression, .ts_satisfies_expression {
			precedence := unb_operator_precedence(operator)
			parent_precedence := unb_precedence(t, parent)
			parent_precedence > precedence || (parent_precedence == precedence
				&& t.typ(parent) == .binary_expression && t.node(parent, .right) or { -1 } == node)
		}
		// `typeof (foo.length > 0)`, `await (foo.length > 0)`, `(foo.length > 0)!`
		.await_expression, .ts_non_null_expression, .ts_type_assertion, .unary_expression {
			true
		}
		else {
			false
		}
	}
}

// unb_is_ts_wrapper ports isTypeScriptExpressionWrapper (utils/unwrap-typescript-expression.js):
// `as`, `satisfies`, `!`, `<Type>` or `foo<Type>`.
fn unb_is_ts_wrapper(t &estree.EsTree, node int) bool {
	return un_is_ts_expression_wrapper(t, node)
}

// unb_unwrap_ts ports unwrapTypeScriptExpression: the node without its TypeScript wrappers.
fn unb_unwrap_ts(t &estree.EsTree, node int) int {
	return un_unwrap_ts_expression(t, node)
}

// unb_unwrap_chain_and_ts ports unwrapChainAndTypeScriptExpression.
fn unb_unwrap_chain_and_ts(t &estree.EsTree, node int) int {
	return un_unwrap_chain_and_ts_expression(t, node)
}

// unb_outermost_ts ports getOutermostTypeScriptExpression: the outermost TypeScript wrapper
// around the node, or the node.
fn unb_outermost_ts(t &estree.EsTree, node int) int {
	return un_outermost_ts_expression(t, node)
}

// unb_outermost_chain_and_ts ports getOutermostChainAndTypeScriptExpression.
fn unb_outermost_chain_and_ts(t &estree.EsTree, node int) int {
	return un_outermost_chain_and_ts_expression(t, node)
}

// unb_has_optional_chain_element ports hasOptionalChainElement (utils/
// has-optional-chain-element.js): an optional member or call in the chain of the node.
fn unb_has_optional_chain_element(t &estree.EsTree, node int) bool {
	mut n := unb_unwrap_ts(t, node)
	if n < 0 {
		return false
	}
	if t.typ(n) == .chain_expression {
		return unb_has_optional_chain_element(t, t.node(n, .expression) or { return false })
	}
	if t.typ(n) !in [.member_expression, .call_expression] {
		return false
	}
	if t.flag(n, .optional) or { false } {
		return true
	}
	next := if t.typ(n) == .member_expression {
		t.node(n, .object) or { return false }
	} else {
		t.node(n, .callee) or { return false }
	}
	return unb_has_optional_chain_element(t, next)
}

// unb_has_unparenthesized_optional_chain_element ports hasUnparenthesizedOptionalChainElement.
fn (c &Checker) unb_has_unparenthesized_optional_chain_element(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	if node < 0 {
		return false
	}
	if unb_is_ts_wrapper(t, node) || t.typ(node) == .chain_expression {
		return !c.un_is_parenthesized(t, tokens, node)
			&& c.unb_has_unparenthesized_optional_chain_element(t, tokens, t.node(node, .expression) or {
				return false
			})
	}
	if t.typ(node) !in [.member_expression, .call_expression] {
		return false
	}
	if t.flag(node, .optional) or { false } {
		return true
	}
	next := if t.typ(node) == .member_expression {
		t.node(node, .object) or { return false }
	} else {
		t.node(node, .callee) or { return false }
	}
	return c.unb_has_unparenthesized_optional_chain_element(t, tokens, next)
}

// unb_problematic_token is isProblematicToken of fix/fix-space-around-keywords.js: a keyword in
// lower case, or `of`, `await`, `as` or `satisfies`.
fn (c &Checker) unb_problematic_token(token SourceToken) bool {
	text := c.token_text(token)
	if token.kind == .keyword {
		return text.bytes().all(it >= `a` && it <= `z`)
	}
	return token.kind == .identifier && text in ['of', 'await', 'as', 'satisfies']
}

// unb_fix_space_around_keyword ports fixSpaceAroundKeyword: a space between the node
// (with its parentheses) and a keyword right before or after it.
fn (c &Checker) unb_fix_space_around_keyword(t &estree.EsTree, tokens &SourceTokens, node int) []Fix {
	start, end := c.un_parenthesized_range(t, tokens, node)
	return c.unb_fix_space_around_range(tokens, start, end)
}

// unb_fix_space_around_range is unb_fix_space_around_keyword for a range.
fn (c &Checker) unb_fix_space_around_range(tokens &SourceTokens, start int, end int) []Fix {
	mut fixes := []Fix{}
	if before := tokens.before(start, true) {
		if start == before.end && c.unb_problematic_token(before) {
			fixes << fix_insert_at(before.end, ' ')
		}
	}
	if after := tokens.after(end, true) {
		if end == after.start && c.unb_problematic_token(after) {
			fixes << fix_insert_at(after.start, ' ')
		}
	}
	return fixes
}

// unb_new_callee_needs_parens ports shouldAddParenthesesToNewExpressionCallee: a member
// expression whose object chain (through template tags and TypeScript wrappers) has a call.
fn (c &Checker) unb_new_callee_needs_parens(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	if t.typ(node) != .member_expression {
		return false
	}
	mut current := t.node(node, .object) or { return false }
	for !c.un_is_parenthesized(t, tokens, current) {
		if unb_is_ts_wrapper(t, current) {
			current = t.node(current, .expression) or { return false }
			continue
		}
		if t.typ(current) !in [.member_expression, .tagged_template_expression] {
			return t.typ(current) == .call_expression
		}
		current = if t.typ(current) == .member_expression {
			t.node(current, .object) or { return false }
		} else {
			t.node(current, .tag) or { return false }
		}
	}
	return false
}

// unb_switch_call_to_new ports switchCallExpressionToNewExpression: `Error()` becomes
// `new Error()`.
fn (c &Checker) unb_switch_call_to_new(t &estree.EsTree, tokens &SourceTokens, node int) []Fix {
	mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
	fixes << fix_insert_at(t.nodes[node].start, 'new ')
	callee := t.node(node, .callee) or { return fixes }
	if !c.un_is_parenthesized(t, tokens, callee) && c.unb_new_callee_needs_parens(t, tokens, callee) {
		fixes << fix_insert_at(t.nodes[callee].start, '(')
		fixes << fix_insert_at(t.nodes[callee].end, ')')
	}
	return fixes
}

// unb_type_of ports withTypeInformation (utils/types.js) for the type of an ESTree node: none
// when the parser has no program (LanguageOptions.type_information) or tsgo has no type for it.
// The rule must not be in untyped_rules.
fn (mut c Checker) unb_type_of(t &estree.EsTree, node int, abs_path string, mut stats Stats) ?TypeResponse {
	// TypeScript has no type for the expressions of a Vue template.
	if !c.scope_setup.type_information || c.vue_wrap_text.snippet != unsafe { nil } {
		return none
	}
	ts := t.ts_node(node) or { return none }
	c.resolve_node_types([ts], abs_path, mut stats) or { return none }
	return c.node_type(ts)
}

// unb_find_variable ports findVariable(sourceCode.getScope(node), node) of eslint-utils for an
// ESTree Identifier: the index of its variable in the scope tree, -1 for none.
fn (mut c Checker) unb_find_variable(root C.vt_node, t &estree.EsTree, node int) int {
	if node < 0 || t.typ(node) != .identifier {
		return -1
	}
	ts := t.ts_node(node) or { return -1 }
	tree := c.scope_tree(root)
	return tree.find_variable(tree.get_scope(ts), t.string_of(node, .name) or { return -1 },
		t.nodes[node].start)
}

// unb_single_definition is the only definition of a variable (`variable?.defs.length === 1`).
fn (mut c Checker) unb_single_definition(root C.vt_node, v int) ?ScopeDefinition {
	if v < 0 {
		return none
	}
	tree := c.scope_tree(root)
	if tree.variables[v].defs.len != 1 {
		return none
	}
	return tree.variables[v].defs[0]
}

// unb_is_simple_declarator: a definition of a variable whose declarator binds its name directly
// (`definition.node.id === definition.name`).
fn unb_is_simple_declarator(def ScopeDefinition) bool {
	if def.kind != .variable || treesitter.node_kind(def.node) != 'variable_declarator' {
		return false
	}
	id := def.decl_id or { return false }
	return node_key(id) == node_key(def.name)
}

// unb_definition_initializer_of ports getVariableInitializerFromDefinition (utils/
// get-const-variable-initializer.js): the initializer of a directly bound variable declared with
// `kind` (any with '').
fn (mut c Checker) unb_definition_initializer_of(t &estree.EsTree, def ScopeDefinition, kind string) ?int {
	if !unb_is_simple_declarator(def) || (kind != '' && def.parent_kind != kind) {
		return none
	}
	return c.unb_initializer(t, def)
}

// unb_initializer is `definition.node.init`: of an optional chain the ChainExpression, which has the
// node of the source of the expression inside it.
fn (mut c Checker) unb_initializer(t &estree.EsTree, def ScopeDefinition) ?int {
	node := c.es_index_of(t, def.init?)?
	parent := t.nodes[node].parent
	return if parent >= 0 && t.typ(parent) == .chain_expression { parent } else { node }
}

// unb_has_write_after_initialization ports hasWriteAfterInitialization (utils/scope.js): the
// variable is written outside its declaration or the default of a parameter.
fn unb_has_write_after_initialization(tree &ScopeTree, v int) bool {
	return v >= 0
		&& tree.variables[v].references.any(tree.references[it].write && !tree.references[it].init)
}

// unb_const_definition ports getConstVariableDefinition (utils/get-static-value.js): the variable
// of an identifier and the initializer of its only definition, a `const` declarator of the name.
fn (mut c Checker) unb_const_definition(root C.vt_node, t &estree.EsTree, node int) ?(int, int) {
	v := c.unb_find_variable(root, t, node)
	def := c.unb_single_definition(root, v)?
	init := c.unb_definition_initializer_of(t, def, 'const')?
	return v, init
}

// unb_is_global_identifier ports isGlobalIdentifier (utils/is-global-identifier.js): an
// identifier that references a configured global or no variable at all.
fn (mut c Checker) unb_is_global_identifier(root C.vt_node, t &estree.EsTree, node int) bool {
	if node < 0 || t.typ(node) != .identifier {
		return false
	}
	ts := t.ts_node(node) or { return false }
	return c.es_is_global_reference(root, ts) || c.unb_find_variable(root, t, node) < 0
}

// unb_static_string_value ports getStaticStringValue (ast/literal.js).
fn unb_static_string_value(t &estree.EsTree, node int) ?string {
	return un_static_string_value(t, node)
}

// unb_evaluated_children ports getEvaluatedChildNodes (utils/get-visitor-child-nodes.js): the
// children in visitor-key order but the names that are not evaluated (a non-computed member
// property, a non-computed key of a Property, PropertyDefinition or MethodDefinition).
fn unb_evaluated_children(t &estree.EsTree, node int) []int {
	computed := t.flag(node, .computed) or { false }
	mut skip := -1
	if !computed {
		if t.typ(node) == .member_expression {
			skip = t.node(node, .property) or { -1 }
		} else if t.typ(node) in [.property, .property_definition, .method_definition] {
			skip = t.node(node, .key) or { -1 }
		}
	}
	return t.children(node).filter(it != skip)
}

// unb_has_side_effect ports hasSideEffect of eslint-utils: with `consider_getters`, member
// accesses count too.
fn unb_has_side_effect(t &estree.EsTree, node int, consider_getters bool) bool {
	return un_has_side_effect(t, node, consider_getters: consider_getters)
}

const unb_static_global_properties = {
	'Math':   ['E', 'LN2', 'LN10', 'LOG2E', 'LOG10E', 'PI', 'SQRT1_2', 'SQRT2']
	'Number': ['EPSILON', 'MAX_SAFE_INTEGER', 'MAX_VALUE', 'MIN_SAFE_INTEGER', 'MIN_VALUE', 'NaN',
		'NEGATIVE_INFINITY', 'POSITIVE_INFINITY']
	'String': ['raw']
	'Symbol': ['asyncIterator', 'hasInstance', 'isConcatSpreadable', 'iterator', 'match', 'matchAll',
		'replace', 'search', 'species', 'split', 'toPrimitive', 'toStringTag', 'unscopables']
}

// unb_is_safe_static_global_member ports isSafeStaticGlobalMember: a constant property of a
// builtin global (`Math.PI`).
fn (mut c Checker) unb_is_safe_static_global_member(root C.vt_node, t &estree.EsTree, node int) bool {
	if t.typ(node) != .member_expression || (t.flag(node, .optional) or { false }) {
		return false
	}
	object := t.node(node, .object) or { return false }
	if t.typ(object) != .identifier || !c.unb_is_global_identifier(root, t, object) {
		return false
	}
	properties := unb_static_global_properties[t.string_of(object, .name) or { '' }] or {
		return false
	}
	property := t.node(node, .property) or { return false }
	name := if t.flag(node, .computed) or { false } {
		unb_static_string_value(t, property) or { return false }
	} else if t.typ(property) == .identifier {
		t.string_of(property, .name) or { return false }
	} else {
		return false
	}
	return name in properties
}

// unb_is_safe_static_pass_through_call ports isSafeStaticPassThroughCall: `Object.freeze(x)`,
// `Object.preventExtensions(x)` or `Object.seal(x)` of a static value without side effects.
fn (mut c Checker) unb_is_safe_static_pass_through_call(root C.vt_node, t &estree.EsTree, n int, mut visited map[int]bool) bool {
	node := unb_unwrap_ts(t, n)
	if t.typ(node) != .call_expression {
		return false
	}
	callee := unb_unwrap_ts(t, t.node(node, .callee) or { return false })
	args := t.list(node, .arguments) or { return false }
	if (t.flag(node, .optional) or { false }) || args.len != 1 || t.typ(args[0]) == .spread_element
		|| t.typ(callee) != .member_expression || (t.flag(callee, .computed) or { false })
		|| (t.flag(callee, .optional) or { false }) {
		return false
	}
	object := unb_unwrap_ts(t, t.node(callee, .object) or { return false })
	property := t.node(callee, .property) or { return false }
	if t.typ(object) != .identifier || (t.string_of(object, .name) or { '' }) != 'Object'
		|| !c.unb_is_global_identifier(root, t, object) || t.typ(property) != .identifier
		|| (t.string_of(property, .name) or { '' }) !in ['freeze', 'preventExtensions', 'seal'] {
		return false
	}
	c.unb_static_value_internal(root, t, args[0], mut visited) or { return false }
	return true
}

// unb_is_branch_expression ports isBranchExpression: a conditional or logical expression, maybe
// under unary operators.
fn unb_is_branch_expression(t &estree.EsTree, n int) bool {
	mut node := unb_unwrap_ts(t, n)
	for t.typ(node) == .unary_expression {
		node = unb_unwrap_ts(t, t.node(node, .argument) or { return false })
	}
	return t.typ(node) in [.conditional_expression, .logical_expression]
}

fn (mut c Checker) unb_has_side_effectful_const_reference(root C.vt_node, t &estree.EsTree, node int, mut visited map[int]bool) bool {
	if t.typ(node) == .identifier {
		return c.unb_has_side_effectful_const_initializer(root, t, node, mut visited)
	}
	if t.typ(node) in [.function_expression, .arrow_function_expression, .class_expression] {
		return false
	}
	for child in unb_evaluated_children(t, node) {
		if c.unb_has_side_effectful_const_reference(root, t, child, mut visited) {
			return true
		}
	}
	return false
}

const unb_max_constants = 2000

// unb_has_side_effectful_const_initializer ports hasSideEffectfulConstInitializer.
fn (mut c Checker) unb_has_side_effectful_const_initializer(root C.vt_node, t &estree.EsTree, node int, mut visited map[int]bool) bool {
	v, init := c.unb_const_definition(root, t, node) or {
		return t.typ(node) != .identifier
			&& c.unb_has_side_effectful_const_reference(root, t, node, mut visited)
	}
	// Upstream the stack overflows (a RangeError) through constants thousands deep; veslint stops
	// at unb_max_constants of them, where its own stack is safe: not static.
	if visited[v] || visited.len >= unb_max_constants {
		return true
	}
	visited[v] = true
	result := (!c.unb_is_safe_static_pass_through_call(root, t, init, mut visited)
		&& unb_has_side_effect(t, init, true))
		|| c.unb_has_side_effectful_const_reference(root, t, init, mut visited)
	visited.delete(v)
	return result
}

// unb_static_value_text is String(value) of a string or a number of a static value.
fn unb_static_value_text(v StaticValue) ?string {
	if !v.found || v.value.kind !in [.string_, .number_] {
		return none
	}
	return js_any_string_value(v.value)
}

// unb_literal_property_text is String(property.value) of a literal string or number.
fn unb_literal_property_text(t &estree.EsTree, property int) ?string {
	if t.typ(property) != .literal {
		return none
	}
	value := t.get(property, .value)
	return match value {
		string { value }
		f64 { js_number_to_string(value) }
		else { none }
	}
}

// unb_static_property_name ports getStaticPropertyName of utils/get-static-value.js; without
// `with_context` a computed key is never resolved.
fn (mut c Checker) unb_static_property_name(root C.vt_node, t &estree.EsTree, node int, property int, with_context bool) ?string {
	computed := t.flag(node, .computed) or { false }
	if t.typ(property) == .identifier && !computed {
		return t.string_of(property, .name)
	}
	if text := unb_literal_property_text(t, property) {
		return text
	}
	if !computed || !with_context {
		return none
	}
	if t.typ(property) == .identifier {
		c.unb_const_definition(root, t, property) or { return none }
	}
	return unb_static_value_text(c.un_static_value(t, property))
}

fn (mut c Checker) unb_is_safe_static_object_member(root C.vt_node, t &estree.EsTree, node int, name ?string, mut visited map[int]bool) bool {
	property_name := name or { return false }
	properties := t.list(node, .properties) or { return false }
	for p in properties {
		if t.typ(p) != .property || (t.flag(p, .computed) or { false }) {
			return false
		}
		key := t.node(p, .key) or { return false }
		if (t.string_of(key, .name) or { '' }) == '__proto__'
			|| (t.typ(key) == .literal && t.get(key, .value) is string
				&& (t.get(key, .value) as string) == '__proto__') {
			return false
		}
		if c.unb_has_potentially_mutable_member_access(root, t, t.node(p, .value) or { return false }, mut
			visited)
		{
			return false
		}
	}
	mut found := -1
	for candidate in properties {
		key := t.node(candidate, .key) or { continue }
		if candidate_name := c.unb_static_property_name(root, t, candidate, key, false) {
			if candidate_name == property_name {
				found = candidate
			}
		}
	}
	return found >= 0 && (t.string_of(found, .kind) or { '' }) == 'init'
		&& !(t.flag(found, .method) or { false })
}

// unb_canonical_index: the property name is the canonical string of a safe integer in [0, len).
fn unb_canonical_index(name string, len int) bool {
	if name == '' || (name.len > 1 && name[0] == `0`) || !name.bytes().all(it.is_digit()) || name.len > 15 {
		return false
	}
	return name.i64() < len
}

fn (mut c Checker) unb_is_safe_static_array_member(root C.vt_node, t &estree.EsTree, node int, name ?string, mut visited map[int]bool) bool {
	elements := t.list(node, .elements) or { return false }
	for element in elements {
		if element >= 0 && (t.typ(element) == .spread_element
			|| c.unb_has_potentially_mutable_member_access(root, t, element, mut visited)) {
			return false
		}
	}
	property_name := name or { return false }
	if property_name == 'length' {
		return true
	}
	if !unb_canonical_index(property_name, elements.len) {
		return false
	}
	return elements[property_name.int()] >= 0
}

fn (mut c Checker) unb_is_safe_static_member_object(root C.vt_node, t &estree.EsTree, node int, name ?string, mut visited map[int]bool) bool {
	mut primitive := ?string(none)
	if value := unb_static_string_value(t, node) {
		primitive = value
	} else if _, init := c.unb_const_definition(root, t, node) {
		primitive = unb_static_string_value(t, init)
	}
	if value := primitive {
		property_name := name or { return false }
		if property_name == 'length' {
			return true
		}
		return unb_canonical_index(property_name, estree.utf16_units(value).len)
	}
	if t.typ(node) == .array_expression {
		return c.unb_is_safe_static_array_member(root, t, node, name, mut visited)
	}
	if t.typ(node) == .object_expression {
		return c.unb_is_safe_static_object_member(root, t, node, name, mut visited)
	}
	return false
}

fn (mut c Checker) unb_is_safe_static_member(root C.vt_node, t &estree.EsTree, node int, mut visited map[int]bool) bool {
	property := t.node(node, .property) or { return false }
	name := c.unb_static_property_name(root, t, node, property, true)
	if (t.flag(node, .computed) or { false })
		&& c.unb_has_potentially_mutable_member_access(root, t, property, mut visited) {
		return false
	}
	return c.unb_is_safe_static_member_object(root, t, t.node(node, .object) or { return false },
		name, mut visited)
}

// unb_has_potentially_mutable_member_access ports hasPotentiallyMutableMemberAccess: the
// expression reads a member whose value may change.
fn (mut c Checker) unb_has_potentially_mutable_member_access(root C.vt_node, t &estree.EsTree, n int, mut visited map[int]bool) bool {
	mut node := unb_unwrap_ts(t, n)
	if t.typ(node) == .chain_expression {
		node = t.node(node, .expression) or { return false }
	}
	if c.unb_is_safe_static_pass_through_call(root, t, node, mut visited) {
		return false
	}
	if v, init := c.unb_const_definition(root, t, node) {
		if visited[v] {
			return true
		}
		visited[v] = true
		result := c.unb_has_potentially_mutable_member_access(root, t, init, mut visited)
		visited.delete(v)
		return result
	}
	if t.typ(node) == .member_expression {
		return !c.unb_is_safe_static_global_member(root, t, node)
			&& !c.unb_is_safe_static_member(root, t, node, mut visited)
	}
	for child in unb_evaluated_children(t, node) {
		if c.unb_has_potentially_mutable_member_access(root, t, child, mut visited) {
			return true
		}
	}
	return false
}

// unb_has_unsafe_binding_in_evaluated_path ports hasUnsafeBindingInEvaluatedPath: `scope` is the
// evaluationScope, that of the expression being evaluated.
fn (mut c Checker) unb_has_unsafe_binding_in_evaluated_path(root C.vt_node, t &estree.EsTree, n int, scope int, mut visited map[int]bool) bool {
	node := unb_unwrap_ts(t, n)
	match t.typ(node) {
		.identifier {
			v := c.unb_find_variable(root, t, node)
			// The evaluator reuses the original scope when it follows an initializer.
			if v != c.scope_tree(root).find_variable(scope, t.string_of(node, .name) or { '' },
				t.nodes[node].start) {
				return true
			}
			def := c.unb_single_definition(root, v) or { return false }
			if def.kind != .variable {
				return false
			}
			if def.parent_kind != 'const' {
				return true
			}
			if treesitter.node_end(def.node) > t.nodes[node].start {
				return true
			}
			init := c.es_index_of(t, def.init or { return false }) or { return false }
			if visited[v] {
				return false
			}
			visited[v] = true
			result := c.unb_has_unsafe_binding_in_evaluated_path(root, t, init, scope, mut visited)
			visited.delete(v)
			return result
		}
		.conditional_expression {
			test := t.node(node, .test) or { return false }
			if c.unb_has_unsafe_binding_in_evaluated_path(root, t, test, scope, mut visited) {
				return true
			}
			consequent := t.node(node, .consequent) or { return false }
			alternate := t.node(node, .alternate) or { return false }
			if value := c.unb_static_value_internal(root, t, test, mut visited) {
				return c.unb_has_unsafe_binding_in_evaluated_path(root, t, if stv_to_boolean(value.value) {
					consequent
				} else {
					alternate
				}, scope, mut visited)
			}
			return c.unb_has_unsafe_binding_in_evaluated_path(root, t, consequent, scope, mut
				visited)
				|| c.unb_has_unsafe_binding_in_evaluated_path(root, t, alternate, scope, mut visited)
		}
		.logical_expression {
			left := t.node(node, .left) or { return false }
			right := t.node(node, .right) or { return false }
			if c.unb_has_unsafe_binding_in_evaluated_path(root, t, left, scope, mut visited) {
				return true
			}
			if value := c.unb_static_value_internal(root, t, left, mut visited) {
				operator := t.string_of(node, .operator) or { '' }
				evaluates_right := match operator {
					'&&' { stv_to_boolean(value.value) }
					'||' { !stv_to_boolean(value.value) }
					else { value.value.kind in [.null_, .undefined_] }
				}
				return evaluates_right
					&& c.unb_has_unsafe_binding_in_evaluated_path(root, t, right, scope, mut visited)
			}
			return c.unb_has_unsafe_binding_in_evaluated_path(root, t, right, scope, mut visited)
		}
		.sequence_expression {
			for expression in t.list(node, .expressions) or { []int{} } {
				if c.unb_has_unsafe_binding_in_evaluated_path(root, t, expression, scope, mut
					visited)
				{
					return true
				}
			}
			return false
		}
		.function_expression, .arrow_function_expression, .class_expression {
			return false
		}
		else {}
	}
	for child in unb_evaluated_children(t, node) {
		if c.unb_has_unsafe_binding_in_evaluated_path(root, t, child, scope, mut visited) {
			return true
		}
	}
	return false
}

// unb_static_value_internal ports getStaticValueIfNoSideEffectsInternal.
fn (mut c Checker) unb_static_value_internal(root C.vt_node, t &estree.EsTree, n int, mut visited map[int]bool) ?StaticValue {
	node := unb_unwrap_ts(t, n)
	if node < 0 {
		return none
	}
	if (unb_has_side_effect(t, node, false)
		&& !c.unb_is_safe_static_pass_through_call(root, t, node, mut visited))
		|| c.unb_has_side_effectful_const_initializer(root, t, node, mut visited) {
		return none
	}
	value := c.un_static_value(t, node)
	if !value.found {
		return none
	}
	if c.unb_has_potentially_mutable_member_access(root, t, node, mut visited) {
		return none
	}
	return value
}

// unb_static_value_if_no_side_effects ports getStaticValueIfNoSideEffects.
fn (mut c Checker) unb_static_value_if_no_side_effects(root C.vt_node, t &estree.EsTree, node int) ?StaticValue {
	mut visited := map[int]bool{}
	return c.unb_static_value_internal(root, t, node, mut visited)
}

// unb_static_value_for_control_flow ports getStaticValueForControlFlow: getStaticValue is not
// flow-sensitive, so mutable bindings and constants read before their declarations end on an
// evaluated path give none.
fn (mut c Checker) unb_static_value_for_control_flow(root C.vt_node, t &estree.EsTree, node int) ?StaticValue {
	if node < 0 {
		return none
	}
	mut visited := map[int]bool{}
	value := c.unb_static_value_internal(root, t, node, mut visited)?
	mut visited_bindings := map[int]bool{}
	if c.unb_has_unsafe_binding_in_evaluated_path(root, t, node, c.unb_scope_of(root, t, unb_unwrap_ts(t,
		node)), mut visited_bindings) {
		return none
	}
	return value
}

// unb_found is a static value, none when it was not found.
fn unb_found(v StaticValue) ?StaticValue {
	return if v.found { v } else { none }
}

// unb_template_element_raw ports getTemplateElementRaw (utils/get-template-element-raw.js): the
// source text of a TemplateElement between its delimiters (`value.raw` has its line breaks
// normalized).
fn (c &Checker) unb_template_element_raw(t &estree.EsTree, node int) string {
	tail := t.flag(node, .tail) or { false }
	return c.src[t.nodes[node].start + 1..t.nodes[node].end - (if tail { 1 } else { 2 })]
}

// unb_is_undefined_value ports isUndefinedValue (ast/is-undefined.js): `undefined` or a `void`
// expression.
fn unb_is_undefined_value(t &estree.EsTree, node int) bool {
	return un_is_undefined(t, node) || (node >= 0 && t.typ(node) == .unary_expression
		&& (t.string_of(node, .operator) or { '' }) == 'void')
}

// unb_is_null_literal ports isNullLiteral (ast/literal.js): the literal `null`.
fn (c &Checker) unb_is_null_literal(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) == .literal && c.un_text(t, node) == 'null'
}

// unb_starts_with_declaration_like_token ports startsWithDeclarationLikeToken (utils/
// should-add-parentheses-to-expression-statement-expression.js): the node starts with `{`,
// `class`, `function`, `async function` or `let [`.
fn (c &Checker) unb_starts_with_declaration_like_token(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	first := un_first_token(t, tokens, node, 0) or { return false }
	value := c.token_text(first)
	next := if after := tokens.after(first.end, false) { c.token_text(after) } else { '' }
	return (first.kind == .punctuator && value == '{')
		|| (first.kind == .keyword && value in ['class', 'function'])
		|| (value == 'async' && next == 'function') || (value == 'let' && next == '[')
}

// unb_should_add_parens_to_expression_statement_expression ports
// shouldAddParenthesesToExpressionStatementExpression.
fn (c &Checker) unb_should_add_parens_to_expression_statement_expression(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	return !c.un_is_parenthesized(t, tokens, node)
		&& c.unb_starts_with_declaration_like_token(t, tokens, node)
}

// unb_is_in_svelte_text is isSvelteTextInterpolation(node.parent): the node is the expression of a
// `{expression}` in the text of a .svelte file.
fn (c &Checker) unb_is_in_svelte_text(t &estree.EsTree, node int) bool {
	if !c.is_svelte() || (t.foreign[t.nodes[node].parent] or { '' }) != 'SvelteMustacheTag' {
		return false
	}
	doc := c.svelte.doc
	tag := &doc.nodes[doc.lint_parents[t.nodes[node].start] or { return false }]
	return tag.kind == 'text' && (tag.parent < 0
		|| doc.nodes[tag.parent].typ !in [.attribute, .style_directive])
}

// unb_should_add_parens_to_expression_start ports shouldAddParenthesesToExpressionStart: moving
// `expression` to where `replacement` is would expose a block or declaration prefix (`let [` in a
// `for` initializer too). A `-1` replacement is the expression itself.
fn (c &Checker) unb_should_add_parens_to_expression_start(t &estree.EsTree, tokens &SourceTokens, expression int, replacement int) bool {
	first := un_first_token(t, tokens, expression, 0) or { return false }
	starts_with_regexp := first.kind == .regular_expression
	if !starts_with_regexp && !c.unb_starts_with_declaration_like_token(t, tokens, expression) {
		return false
	}
	value := c.token_text(first)
	mut node := if replacement < 0 { expression } else { replacement }
	for t.nodes[node].parent >= 0 {
		if c.un_is_parenthesized(t, tokens, node) {
			return false
		}
		parent := t.nodes[node].parent
		if starts_with_regexp && c.unb_is_in_svelte_text(t, node) {
			// `{/a/.test(b)}` would close a block.
			before := tokens.before(t.nodes[node].start, true) or { return true }
			return !before.is_comment()
		}
		if t.typ(parent) == .arrow_function_expression && t.node(parent, .body) or { -1 } == node {
			return value == '{'
		}
		if t.typ(parent) == .export_default_declaration
			&& t.node(parent, .declaration) or { -1 } == node {
			return !starts_with_regexp && value != '{' && value != 'let'
		}
		if t.typ(parent) == .for_statement && t.node(parent, .init) or { -1 } == node {
			return value == 'let'
		}
		if t.typ(node).type_name().ends_with('Statement') {
			return !starts_with_regexp
		}
		if t.nodes[parent].start != t.nodes[node].start {
			return false
		}
		node = parent
	}
	return false
}

// unb_unparenthesized_keyword_argument_parent ports getUnparenthesizedKeywordArgumentParent: the
// `return`, `throw` or non-delegated `yield` whose unparenthesized argument starts with the node;
// -1 for none.
fn (c &Checker) unb_unparenthesized_keyword_argument_parent(t &estree.EsTree, tokens &SourceTokens, n int) int {
	mut node := n
	for !c.un_is_parenthesized(t, tokens, node) {
		parent := t.nodes[node].parent
		if parent >= 0 && t.node(parent, .argument) or { -1 } == node
			&& (t.typ(parent) in [.return_statement, .throw_statement]
				|| (t.typ(parent) == .yield_expression && !(t.flag(parent, .delegate) or { false }))) {
			return parent
		}
		if parent < 0 || t.nodes[parent].start != t.nodes[node].start {
			return -1
		}
		node = parent
	}
	return -1
}

// unb_trim_start is String#trimStart: without JavaScript's white space and line terminators at the
// start.
fn unb_trim_start(s string) string {
	runes := s.runes()
	mut start := 0
	for start < runes.len && is_js_space(runes[start]) {
		start++
	}
	return runes[start..].string()
}

// unb_is_logical_expression ports isLogicalExpression (utils/is-logical-expression.js): a `&&` or
// `||` (not `??`).
fn unb_is_logical_expression(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) == .logical_expression
		&& (t.string_of(node, .operator) or { '' }) in ['&&', '||']
}

// unb_logical_operands ports getLogicalExpressionOperands: the operands of a chain of logical
// expressions of one operator, from left to right.
fn unb_logical_operands(t &estree.EsTree, node int, operator string) []int {
	return un_logical_operands(t, node, operator)
}

// unb_logical_root ports getLogicalExpressionRoot: the outermost logical expression of the
// operator that has the node as an operand, or the node.
fn unb_logical_root(t &estree.EsTree, node int, operator string) int {
	return un_logical_root(t, node, operator)
}

// unb_expression_text ports getExpressionText (utils/get-expression-text.js): the text of the
// node, in parentheses when `needs_parens`; redundant parentheses go away unless they hold
// comments, and then the parenthesized text is kept as it is.
fn (c &Checker) unb_expression_text(t &estree.EsTree, tokens &SourceTokens, node int, needs_parens bool) string {
	if c.un_is_parenthesized(t, tokens, node) && c.unb_would_remove_comments(tokens,
		c.unb_parenthesized_range(t, tokens, node), [unb_node_range(t, node)], false) {
		return c.un_parenthesized_text(t, tokens, node)
	}
	text := c.un_text(t, node)
	return if needs_parens { '(${text})' } else { text }
}

// unb_call_argument_text ports getCallArgumentText: the text of the node as the only argument of a
// call (a sequence expression in parentheses).
fn (c &Checker) unb_call_argument_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	return c.unb_expression_text(t, tokens, node, t.typ(node) == .sequence_expression)
}

// unb_call_arguments_text ports getCallExpressionArgumentsText: the text between the parentheses
// of the arguments of a call (without the trailing comma unless `include_trailing_comma`).
fn (c &Checker) unb_call_arguments_text(t &estree.EsTree, tokens &SourceTokens, call int, include_trailing_comma bool) ?string {
	call_tokens := c.un_call_tokens(t, tokens, call)?
	end := if include_trailing_comma {
		call_tokens.closing.start
	} else {
		(call_tokens.trailing or { call_tokens.closing }).start
	}
	return c.src[call_tokens.opening.end..end]
}

// unb_is_number_literal_of ports isLiteral(node, value) for a number.
fn unb_is_number_literal_of(t &estree.EsTree, node int, value f64) bool {
	if node < 0 || t.typ(node) != .literal {
		return false
	}
	v := t.get(node, .value)
	return v is f64 && v == value
}

// unb_is_global_reference_or_undefined is isGlobalReference of utils/boolean.js: a configured
// global, or a name of no variable or of one without definitions.
fn (mut c Checker) unb_is_global_reference_or_undefined(root C.vt_node, t &estree.EsTree, node int) bool {
	ts := t.ts_node(node) or { return false }
	if c.es_is_global_reference(root, ts) {
		return true
	}
	v := c.unb_find_variable(root, t, node)
	return v < 0 || c.scope_tree(root).variables[v].defs.len == 0
}

// unb_is_global_boolean_call ports isGlobalBooleanCall (utils/boolean.js): `Boolean(x)` of the
// global, not optional, with one argument that is not a spread.
fn (mut c Checker) unb_is_global_boolean_call(root C.vt_node, t &estree.EsTree, node int) bool {
	if node < 0 || t.typ(node) != .call_expression || (t.flag(node, .optional) or { false }) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	args := t.list(node, .arguments) or { return false }
	return t.typ(callee) == .identifier && (t.string_of(callee, .name) or { '' }) == 'Boolean'
		&& args.len == 1 && t.typ(args[0]) != .spread_element
		&& c.unb_is_global_reference_or_undefined(root, t, callee)
}

// unb_is_boolean_expression ports isBooleanExpression of utils/boolean.js.
fn (mut c Checker) unb_is_boolean_expression(root C.vt_node, t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if un_is_logic_not(t, node) || (un_is_logic_not(t, parent) && t.node(parent, .argument) or { -1 } == node)
		|| c.unb_is_global_boolean_call(root, t, node) || (c.unb_is_global_boolean_call(root, t, parent)
		&& (t.list(parent, .arguments) or { []int{} })[0] == node) {
		return true
	}
	if un_is_logical(t, parent) {
		return c.unb_is_boolean_expression(root, t, parent)
	}
	return false
}

// unb_is_boolean_context ports isBooleanContext: the value of the node is only used for its
// truthiness (TypeScript wrappers around it are not looked through).
fn (mut c Checker) unb_is_boolean_context(root C.vt_node, t &estree.EsTree, node int) bool {
	return c.unb_is_boolean_expression(root, t, node) || un_is_control_flow_test(t, node)
}

// unb_logical_child_text ports getLogicalExpressionChildText: the text of the node (with its
// parentheses) as an operand of `operator`, in parentheses when it needs them.
fn (c &Checker) unb_logical_child_text(t &estree.EsTree, tokens &SourceTokens, node int, operator string) string {
	text := c.un_parenthesized_text(t, tokens, node)
	return if !c.un_is_parenthesized(t, tokens, node) && un_logical_child_needs_parens(t, node, operator) {
		'(${text})'
	} else {
		text
	}
}

// unb_has_static_string: getStaticStringValue(node) !== undefined.
fn unb_has_static_string(t &estree.EsTree, node int) bool {
	unb_static_string_value(t, node) or { return false }
	return true
}

// unb_should_add_parens_to_unary_argument ports shouldAddParenthesesToUnaryExpressionArgument of
// 81.0.2 (any prefix operator): the node binds more loosely than a unary operator, or is an
// update, a `!` or a `<T>` assertion.
fn unb_should_add_parens_to_unary_argument(t &estree.EsTree, node int) bool {
	return unb_precedence(t, node) < unb_precedence_unary
		|| t.typ(node) in [.update_expression, .ts_non_null_expression, .ts_type_assertion]
}

// The type checkers of utils/type-helpers.js (createTypeCheckers): what a node is known to be,
// from its annotations (TypeScript and JSDoc), its definition, its static value, its syntax and,
// when the parser has a program, its type.

enum UnbKind {
	target
	non_target
	nullish
	unknown
}

// UnbFamily selects the hooks of a type checker (isTargetNode, isNonTargetNode, getStaticType,
// isTargetTypeAnnotation, isTargetType): those of utils/is-array.js, utils/is-number.js,
// utils/is-bigint.js, utils/is-string.js (possible_string is that of its hasStringType),
// utils/is-reg-exp.js or isKnownNonBoolean of utils/is-boolean.js, or none for a builtin. A rule with
// a checker of its own takes `builtin`, the one of UnbTypeOptions without a family, and gives its
// hooks (the *_hook fields of UnbTypeOptions).
enum UnbFamily {
	builtin
	array
	indexed_collection
	bigint_typed_array
	number_
	bigint_
	string_
	possible_string
	reg_exp
	boolean_
}

// UnbNodeHook is an isTargetNode: what its third argument tells (`isTarget(node)`) is
// `c.unb_get_type(t, node, o, mut ctx, mut visited) == .target`.
type UnbNodeHook = fn (mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool

// UnbNonTargetHook is an isNonTargetNode.
type UnbNonTargetHook = fn (mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool

// UnbAnnotationHook is an isTargetTypeAnnotation, of a type node.
type UnbAnnotationHook = fn (t &estree.EsTree, node int) bool

// UnbTsTypeHook is an isTargetType, of a type of TypeScript.
type UnbTsTypeHook = fn (mut c Checker, typ TypeResponse) !bool

// UnbStaticHook is a getStaticType, of the static value of the node.
type UnbStaticHook = fn (value JsAny, t &estree.EsTree, node int) UnbKind

// UnbJsdocHook is an isTargetJSDocumentType, of a parsed JSDoc type.
type UnbJsdocHook = fn (typ UnbJsdocType) bool

const unb_typed_arrays = ['Int8Array', 'Uint8Array', 'Uint8ClampedArray', 'Int16Array', 'Uint16Array',
	'Int32Array', 'Uint32Array', 'Float16Array', 'Float32Array', 'Float64Array', 'BigInt64Array',
	'BigUint64Array']

const unb_known_non_indexed_collections = ['Map', 'ReadonlyMap', 'WeakMap', 'Set', 'ReadonlySet',
	'WeakSet', 'URLSearchParams', 'Headers', 'FormData', 'CanvasRenderingContext2D',
	'OffscreenCanvasRenderingContext2D']

struct UnbTypeOptions {
	family                            UnbFamily
	check_class_heritage              bool = true
	check_class_syntax                bool
	prefer_type_reference_definitions bool
	treat_mixed_union_as_target       bool
	treat_mixed_union_as_non_target   bool
	allow_nullish_in_mixed_union      bool
	target_type_names                 []string
	non_target_type_names             []string
	aliases                           map[string]string // typeReferenceAliases
	target_call_names                 []string
	target_constructor_names          []string
	// targetTypeImports and targetTypeNamespaceImports: the names imported from each module.
	target_type_imports           map[string][]string
	target_type_namespace_imports map[string][]string
	// An annotation the checker cannot follow (an intersection, a generic alias, an unknown
	// name…) says that the value is not the target.
	require_supported_type_annotations    bool
	require_single_local_type_declaration bool
	require_stable_jsdoc_bindings         bool
	use_type_information_only             bool
	no_static_type                        bool // `getStaticType: undefined`
	// The hooks of a checker of a rule, besides those of the family.
	target_node_hook       UnbNodeHook       = unsafe { nil }
	non_target_node_hook   UnbNonTargetHook  = unsafe { nil }
	target_annotation_hook UnbAnnotationHook = unsafe { nil }
	target_type_hook       UnbTsTypeHook     = unsafe { nil }
	static_type_hook       UnbStaticHook     = unsafe { nil }
	target_jsdoc_hook      UnbJsdocHook      = unsafe { nil }
}

// unb_array_options are arrayTypeCheckerOptions (isArray, isKnownNonArray).
fn unb_array_options() UnbTypeOptions {
	mut non_targets := unb_typed_arrays.clone()
	non_targets << unb_known_non_indexed_collections
	return UnbTypeOptions{
		family:                            .array
		check_class_heritage:              false
		prefer_type_reference_definitions: true
		target_type_names:                 ['Array', 'ReadonlyArray']
		non_target_type_names:             non_targets
		target_call_names:                 ['Array']
		target_constructor_names:          ['Array']
	}
}

// unb_indexed_collection_options are those of isIndexedCollection and
// isKnownNonIndexedCollection: Array and the typed arrays.
fn unb_indexed_collection_options() UnbTypeOptions {
	mut targets := ['Array', 'ReadonlyArray']
	targets << unb_typed_arrays
	mut constructors := ['Array']
	constructors << unb_typed_arrays
	return UnbTypeOptions{
		...unb_array_options()
		family:                   .indexed_collection
		target_type_names:        targets
		non_target_type_names:    unb_known_non_indexed_collections
		target_constructor_names: constructors
	}
}

// unb_builtin_options ports createBuiltinTypeCheckers: the builtin `name` and its aliases.
fn unb_builtin_options(name string, aliases []string) UnbTypeOptions {
	mut alias_map := map[string]string{}
	for alias in aliases {
		alias_map[alias] = name
	}
	return UnbTypeOptions{
		family:                   .builtin
		target_type_names:        [name]
		aliases:                  alias_map
		target_constructor_names: [name]
	}
}

fn unb_normalize_kind(kind UnbKind) UnbKind {
	return if kind == .nullish { UnbKind.non_target } else { kind }
}

// unb_combine_union ports combineUnionTypes.
fn unb_combine_union(kinds []UnbKind, o UnbTypeOptions) UnbKind {
	types := if o.allow_nullish_in_mixed_union {
		kinds.filter(it != .nullish)
	} else {
		kinds.map(unb_normalize_kind(it))
	}
	if types.len == 0 {
		return .non_target
	}
	all_target := if o.treat_mixed_union_as_target {
		UnbKind.target in types
	} else {
		types.all(it == .target)
	}
	if all_target {
		return .target
	}
	all_non_target := if o.treat_mixed_union_as_non_target {
		UnbKind.non_target in types
	} else {
		types.all(it == .non_target)
	}
	if all_non_target {
		return .non_target
	}
	return .unknown
}

// unb_combine_intersection ports combineIntersectionTypes: an unknown member may be `any`.
fn unb_combine_intersection(kinds []UnbKind) UnbKind {
	types := kinds.map(unb_normalize_kind(it))
	if UnbKind.unknown in types {
		return .unknown
	}
	return if UnbKind.target in types { UnbKind.target } else { UnbKind.non_target }
}

// unb_known_type_reference ports getKnownTypeReferenceType.
fn unb_known_type_reference(name string, o UnbTypeOptions) UnbKind {
	alias := o.aliases[name] or { '' }
	if name in o.target_type_names || (alias != '' && alias in o.target_type_names) {
		return .target
	}
	return if name in o.non_target_type_names { UnbKind.non_target } else { UnbKind.unknown }
}

// unb_type_name ports getTypeName: `Foo` or `Foo.Bar` of a type name.
fn unb_type_name(t &estree.EsTree, node int) ?string {
	if node < 0 {
		return none
	}
	if t.typ(node) == .identifier {
		return t.string_of(node, .name)
	}
	if t.typ(node) == .ts_qualified_name {
		left := unb_type_name(t, t.node(node, .left)?)?
		return '${left}.${t.string_of(t.node(node, .right)?, .name)?}'
	}
	return none
}

// UnbDefinition is a definition with its ESTree nodes: `node` is def.node and `name` def.name
// (-1 when the tree has none), and `scope` the scope that declares it.
struct UnbDefinition {
	def   ScopeDefinition
	node  int
	name  int
	scope int
}

fn (mut c Checker) unb_definition(t &estree.EsTree, def ScopeDefinition, scope int) UnbDefinition {
	name := c.es_index_of(t, def.name) or { -1 }
	return UnbDefinition{
		def:   def
		// An import specifier without `as` has the range of its name, which es_index_of gives.
		node:  if def.kind == .import_binding && name >= 0 {
			t.nodes[name].parent
		} else {
			c.es_index_of(t, def.node) or { -1 }
		}
		name:  name
		scope: scope
	}
}

// unb_type_reference_definition ports getTypeReferenceDefinition: the nearest class, import, enum
// or type definition of the name, from the scope upward.
fn (mut c Checker) unb_type_reference_definition(root C.vt_node, t &estree.EsTree, name string, from int) ?UnbDefinition {
	tree := c.scope_tree(root)
	mut scope := from
	for scope >= 0 {
		if v := tree.set_get(scope, name) {
			for def in tree.variables[v].defs {
				if def.kind in [.class_name, .import_binding, .ts_enum_name, .type_definition] {
					return c.unb_definition(t, def, scope)
				}
			}
		}
		scope = tree.scopes[scope].upper
	}
	return none
}

// unb_has_other_type_declaration: the scope of the definition has another definition of the name
// that is like a type, or the definition is an import (requireSingleLocalTypeDeclaration).
fn (mut c Checker) unb_has_other_type_declaration(root C.vt_node, name string, d UnbDefinition) bool {
	tree := c.scope_tree(root)
	v := tree.set_get(d.scope, name) or { return false }
	mut found := 0
	for def in tree.variables[v].defs {
		if def.kind == .import_binding {
			return true
		}
		if def.kind in [.class_name, .ts_enum_name, .type_definition] {
			found++
		}
	}
	return found > 1
}

// unb_scope_of is sourceCode.getScope(node) of an ESTree node: the scope of its closest ancestor
// (or itself) with a tree-sitter node.
fn (mut c Checker) unb_scope_of(root C.vt_node, t &estree.EsTree, from int) int {
	tree := c.scope_tree(root)
	mut node := from
	for node >= 0 {
		if ts := t.ts_node(node) {
			return tree.get_scope(ts)
		}
		node = t.nodes[node].parent
	}
	return 0
}

// unb_known_imported_type ports getKnownImportedType: the name imported from `source`, with the
// imports of the options.
fn unb_known_imported_type(source string, imported string, local string, imports map[string][]string, o UnbTypeOptions) UnbKind {
	if source in imports {
		return if imported in imports[source] { UnbKind.target } else { UnbKind.non_target }
	}
	for _, imported_names in imports {
		if imported in imported_names {
			return .non_target
		}
	}
	if unb_known_type_reference(imported, o) != .unknown || unb_known_type_reference(local, o) != .unknown {
		return .non_target
	}
	return .unknown
}

// unb_import_source is `definition.parent.source.value` of an import specifier.
fn unb_import_source(t &estree.EsTree, specifier int) string {
	source := t.node(t.nodes[specifier].parent, .source) or { return '' }
	return un_static_string_value(t, source) or { '' }
}

// unb_import_binding_type ports getImportBindingType.
fn (mut c Checker) unb_import_binding_type(t &estree.EsTree, d UnbDefinition, o UnbTypeOptions) UnbKind {
	if d.def.kind != .import_binding || d.node < 0 {
		return .unknown
	}
	local := t.string_of(t.node(d.node, .local) or { return .unknown }, .name) or { '' }
	if t.typ(d.node) == .import_default_specifier {
		return if unb_known_type_reference(local, o) == .unknown {
			UnbKind.unknown
		} else {
			UnbKind.non_target
		}
	}
	imported_node := t.node(d.node, .imported) or { return .unknown }
	imported := t.string_of(imported_node, .name) or {
		value := t.get(imported_node, .value)
		if value is string { value } else { '' }
	}
	if imported == '' {
		return .unknown
	}
	return unb_known_imported_type(unb_import_source(t, d.node), imported, local, o.target_type_imports,
		o)
}

// unb_namespace_import_binding_type ports getNamespaceImportBindingType: `React.Name` of an
// import of the namespace (or the default) of a module of targetTypeNamespaceImports.
fn (mut c Checker) unb_namespace_import_binding_type(root C.vt_node, t &estree.EsTree, type_name int, scope int, o UnbTypeOptions) UnbKind {
	if o.target_type_namespace_imports.len == 0 || type_name < 0
		|| t.typ(type_name) != .ts_qualified_name {
		return .unknown
	}
	left := t.node(type_name, .left) or { return .unknown }
	right := t.node(type_name, .right) or { return .unknown }
	if t.typ(left) != .identifier {
		return .unknown
	}
	d := c.unb_type_reference_definition(root, t, t.string_of(left, .name) or { '' }, scope) or {
		return .unknown
	}
	if d.def.kind != .import_binding || d.node < 0
		|| t.typ(d.node) !in [.import_namespace_specifier, .import_default_specifier] {
		return .unknown
	}
	imported := t.string_of(right, .name) or { '' }
	return unb_known_imported_type(unb_import_source(t, d.node), imported, imported, o.target_type_namespace_imports,
		o)
}

// unb_type_reference_type ports getTypeReferenceType.
fn (mut c Checker) unb_type_reference_type(root C.vt_node, t &estree.EsTree, type_name int, scope int, o UnbTypeOptions, mut visited map[string]bool) UnbKind {
	name := unb_type_name(t, type_name) or { return .unknown }
	namespace_kind := c.unb_namespace_import_binding_type(root, t, type_name, scope, o)
	if namespace_kind != .unknown {
		return namespace_kind
	}
	if !o.prefer_type_reference_definitions {
		known := unb_known_type_reference(name, o)
		if known != .unknown {
			return known
		}
	}
	d := c.unb_type_reference_definition(root, t, name, scope) or {
		return unb_known_type_reference(name, o)
	}
	key := '${node_key(d.def.node)}:${d.def.kind}'
	// One local declaration cannot describe an imported or merged type.
	if visited[key] || (o.require_single_local_type_declaration
		&& c.unb_has_other_type_declaration(root, name, d)) {
		return .unknown
	}
	visited[key] = true
	mut kind := UnbKind.unknown
	import_kind := c.unb_import_binding_type(t, d, o)
	if import_kind != .unknown {
		kind = import_kind
	} else if d.def.kind == .type_definition && d.node >= 0 {
		match t.typ(d.node) {
			.ts_type_alias_declaration {
				// Generic aliases need the compiler to substitute their type arguments.
				if !o.require_supported_type_annotations || t.node(d.node, .type_parameters) == none {
					kind = c.unb_annotation_type(root, t, t.node(d.node, .type_annotation) or { -1 },
						d.scope, o, mut visited)
				}
			}
			.ts_type_parameter {
				kind = c.unb_annotation_type(root, t, t.node(d.node, .constraint) or { -1 },
					d.scope, o, mut visited)
			}
			.ts_interface_declaration {
				extends := t.list(d.node, .extends_) or { []int{} }
				kind = if extends.len == 0 {
					UnbKind.non_target
				} else {
					unb_combine_intersection(extends.map(c.unb_type_reference_type(root, t,
						t.node(it, .expression) or { -1 }, d.scope, o, mut visited)))
				}
			}
			else {}
		}
	} else if d.def.kind == .class_name && d.node >= 0 {
		kind = c.unb_class_heritage_type(root, t, d.node, d.scope, o, mut visited)
	}
	visited.delete(key)
	return kind
}

// unb_class_heritage_type ports getClassHeritageType.
fn (mut c Checker) unb_class_heritage_type(root C.vt_node, t &estree.EsTree, node int, scope int, o UnbTypeOptions, mut visited map[string]bool) UnbKind {
	super_class := t.node(node, .super_class) or { return .non_target }
	if !o.check_class_heritage {
		return .non_target
	}
	if t.typ(super_class) != .identifier {
		return .unknown
	}
	return c.unb_class_reference_type(root, t, super_class, scope, o, mut visited)
}

// unb_class_type ports getClassType.
fn (mut c Checker) unb_class_type(root C.vt_node, t &estree.EsTree, node int, scope int, o UnbTypeOptions, mut visited map[string]bool) UnbKind {
	super_class := t.node(node, .super_class) or { return .non_target }
	if !o.check_class_heritage {
		return .non_target
	}
	return c.unb_class_reference_type(root, t, super_class, scope, o, mut visited)
}

// unb_class_reference_type ports getClassReferenceTypeFromScope.
fn (mut c Checker) unb_class_reference_type(root C.vt_node, t &estree.EsTree, node int, scope int, o UnbTypeOptions, mut visited map[string]bool) UnbKind {
	if t.typ(node) == .identifier {
		name := t.string_of(node, .name) or { return .unknown }
		if !o.check_class_heritage {
			return unb_known_type_reference(name, o)
		}
		tree := c.scope_tree(root)
		v := tree.find_variable(scope, name, -1)
		if v < 0 || tree.variables[v].defs.len == 0 {
			return unb_known_type_reference(name, o)
		}
		def := tree.variables[v].defs[0]
		key := '${node_key(def.node)}:${def.kind}'
		if visited[key] {
			return .unknown
		}
		visited[key] = true
		mut kind := UnbKind.unknown
		d := c.unb_definition(t, def, tree.variables[v].scope)
		if init := c.unb_definition_initializer_of(t, def, 'const') {
			kind = c.unb_class_reference_type(root, t, init, tree.variables[v].scope, o, mut visited)
		} else if def.kind == .class_name && d.node >= 0 {
			kind = c.unb_class_type(root, t, d.node, tree.variables[v].scope, o, mut visited)
		}
		visited.delete(key)
		return kind
	}
	if t.typ(node) in [.class_declaration, .class_expression] {
		return c.unb_class_type(root, t, node, scope, o, mut visited)
	}
	return .unknown
}

// unb_annotation_type ports getTypeAnnotationType.
fn (mut c Checker) unb_annotation_type(root C.vt_node, t &estree.EsTree, node int, scope int, o UnbTypeOptions, mut visited map[string]bool) UnbKind {
	kind := c.unb_classify_annotation(root, t, node, scope, o, mut visited)
	// An unresolved annotation can carry information that static evaluation cannot see.
	return if node >= 0 && kind == .unknown && o.require_supported_type_annotations {
		UnbKind.non_target
	} else {
		kind
	}
}

// unb_is_target_annotation is the isTargetTypeAnnotation of the family, and the one of the rule.
fn unb_is_target_annotation(t &estree.EsTree, node int, o UnbTypeOptions) bool {
	if o.target_annotation_hook != unsafe { nil } && o.target_annotation_hook(t, node) {
		return true
	}
	return match o.family {
		.array, .indexed_collection { t.typ(node) in [.ts_array_type, .ts_tuple_type] }
		.number_ { unb_is_number_type_annotation(t, node) }
		.bigint_ { unb_is_bigint_type_annotation(t, node) }
		.string_ { unb_is_string_type_annotation(t, node) }
		.possible_string {
			t.typ(node) == .ts_template_literal_type
				|| unb_is_string_type_annotation(t, node)
		}
		.boolean_ { unb_is_boolean_target_type_annotation(t, node) }
		else { false }
	}
}

// unb_classify_annotation ports classifyTypeAnnotation.
fn (mut c Checker) unb_classify_annotation(root C.vt_node, t &estree.EsTree, node int, scope int, o UnbTypeOptions, mut visited map[string]bool) UnbKind {
	if node < 0 {
		return .unknown
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unb_annotation_type(root, t, t.node(node, .type_annotation) or { -1 }, scope,
				o, mut visited)
		}
		.ts_type_operator {
			return if (t.string_of(node, .operator) or { '' }) == 'readonly' {
				c.unb_annotation_type(root, t, t.node(node, .type_annotation) or { -1 }, scope, o, mut
					visited)
			} else {
				UnbKind.unknown
			}
		}
		.ts_type_reference {
			return c.unb_type_reference_type(root, t, t.node(node, .type_name) or { -1 }, scope, o, mut
				visited)
		}
		.ts_union_type {
			types := t.list(node, .types) or { []int{} }
			return unb_combine_union(types.map(c.unb_annotation_type(root, t, it, scope, o, mut
				visited)), o)
		}
		.ts_intersection_type {
			if o.require_supported_type_annotations {
				return .non_target
			}
			types := t.list(node, .types) or { []int{} }
			return unb_combine_intersection(types.map(c.unb_annotation_type(root, t, it, scope, o, mut
				visited)))
		}
		else {
			if unb_is_target_annotation(t, node, o) {
				return .target
			}
			if t.typ(node) in [.ts_null_keyword, .ts_undefined_keyword] {
				return .nullish
			}
			return if t.typ(node) in [.ts_big_int_keyword, .ts_boolean_keyword, .ts_never_keyword,
				.ts_number_keyword, .ts_string_keyword, .ts_symbol_keyword, .ts_void_keyword,
				.ts_array_type, .ts_literal_type, .ts_tuple_type, .ts_type_literal, .ts_function_type,
				.ts_constructor_type] {
				UnbKind.non_target
			} else {
				UnbKind.unknown
			}
		}
	}
}

// unb_intrinsic_flags are the flags of the types that have an intrinsicName (any, unknown,
// undefined, null, void, string, number, bigint, true and false, symbol, object, never).
const unb_intrinsic_flags = u32(1 | 2 | 4 | 8 | 16 | 32 | 64 | 128 | 512 | 8192 | 131072 | 262144)

// unb_ts_type ports getTypeScriptType: what the type of TypeScript is.
fn (mut c Checker) unb_ts_type(t TypeResponse, o UnbTypeOptions, depth int) !UnbKind {
	if depth > 50 {
		return .unknown
	}
	// isUnknownType: any, error and unknown.
	if t.intrinsic_name in ['any', 'error', 'unknown'] {
		return .unknown
	}
	if t.intrinsic_name in ['null', 'undefined'] {
		return .nullish
	}
	if t.flags & type_flag_type_parameter != 0 {
		// Type#getConstraint is checker.getBaseConstraintOfType.
		constraint := c.base_constraint(t)!
		return if constraint.is_null() {
			UnbKind.unknown
		} else {
			c.unb_ts_type(constraint, o, depth + 1)!
		}
	}
	if t.flags & type_flag_union != 0 {
		mut kinds := []UnbKind{}
		for part in c.members_of(t)! {
			kinds << c.unb_ts_type(part, o, depth + 1)!
		}
		return unb_combine_union(kinds, o)
	}
	if t.flags & type_flag_intersection != 0 {
		mut kinds := []UnbKind{}
		for part in c.members_of(t)! {
			kinds << c.unb_ts_type(part, o, depth + 1)!
		}
		return unb_combine_intersection(kinds)
	}
	if c.unb_is_target_ts_type(t, o)! {
		return .target
	}
	constraint := c.base_constraint(t)!
	if !constraint.is_null() && constraint.id != t.id {
		return c.unb_ts_type(constraint, o, depth + 1)
	}
	symbol := c.unb_type_symbol(t)!
	if o.check_class_heritage || unb_is_interface_only_symbol(symbol) {
		for base in c.unb_ts_base_types(t)! {
			if c.unb_ts_type(base, o, depth + 1)! == .target {
				return .target
			}
		}
	}
	if t.intrinsic_name != ''
		|| t.flags & (unb_intrinsic_flags | type_flag_string_literal | type_flag_number_literal | type_flag_bigint_literal) != 0 {
		return .non_target
	}
	if symbol.is_null() {
		return .unknown
	}
	alias := o.aliases[symbol.name] or { '' }
	return if symbol.name in o.target_type_names || (alias != '' && alias in o.target_type_names) {
		UnbKind.target
	} else {
		UnbKind.non_target
	}
}

// unb_type_symbol ports getTypeSymbol (utils/types.js): the symbol of the type, or its alias
// symbol (one that is_null() for none).
fn (mut c Checker) unb_type_symbol(t TypeResponse) !tsgo.SymbolResponse {
	if t.symbol != 0 {
		symbol := c.symbol_of(t)!
		if !symbol.is_null() {
			return symbol
		}
	}
	return if t.alias_symbol != 0 { c.alias_symbol_of(t)! } else { tsgo.SymbolResponse{} }
}

// unb_is_interface_only_symbol ports isInterfaceOnlySymbol (utils/types.js): an interface that is
// not a class too.
fn unb_is_interface_only_symbol(symbol tsgo.SymbolResponse) bool {
	return symbol.flags & symbol_flag_interface != 0 && symbol.flags & symbol_flag_class == 0
}

// unb_ts_base_types ports getBaseTypes (utils/types.js): the base types of a class or interface,
// none for the other types (TypeScript throws, which unicorn catches).
fn (mut c Checker) unb_ts_base_types(t TypeResponse) ![]TypeResponse {
	if t.symbol == 0 || c.is_tuple(t)! {
		return []
	}
	symbol := c.symbol_of(t)!
	if symbol.flags & (symbol_flag_class | symbol_flag_interface) == 0 {
		return []
	}
	return c.bases_of(symbol.id) or { [] }
}

// unb_is_target_ts_type is the isTargetType of the family, and the one of the rule.
fn (mut c Checker) unb_is_target_ts_type(t TypeResponse, o UnbTypeOptions) !bool {
	if o.target_type_hook != unsafe { nil } && o.target_type_hook(mut c, t)! {
		return true
	}
	return match o.family {
		.array, .indexed_collection {
			c.is_array(t)! || c.is_tuple(t)!
		}
		.number_ {
			t.flags & type_flag_number_literal != 0 || t.intrinsic_name == 'number'
		}
		.bigint_ {
			// The base type of a BigInt literal type is `bigint`.
			t.flags & (type_flag_bigint | type_flag_bigint_literal) != 0
		}
		.string_ {
			t.flags & type_flag_string_literal != 0 || t.intrinsic_name == 'string'
		}
		.possible_string {
			t.flags & type_flag_string_like != 0
				|| c.assignable(t.id, c.intrinsic('getStringType')!.id)!
		}
		.boolean_ {
			c.unb_is_boolean_ts_type(t)!
		}
		else {
			false
		}
	}
}

// unb_type_from_type_information ports getTypeFromTypeInformation.
fn (mut c Checker) unb_type_from_type_information(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) UnbKind {
	type_ := c.unb_type_of(t, node, ctx.abs_path, mut ctx.stats) or { return .unknown }
	return c.unb_ts_type(type_, o, 0) or { UnbKind.unknown }
}

// unb_is_stable_jsdoc_binding ports isStableJSDocumentBinding: a parameter, or a `let` or `const`
// with an initializer, that nothing writes later.
fn (mut c Checker) unb_is_stable_jsdoc_binding(root C.vt_node, t &estree.EsTree, node int) bool {
	v := c.unb_find_variable(root, t, node)
	tree := c.scope_tree(root)
	if v < 0 || tree.variables[v].defs.len == 0 {
		return false
	}
	def := tree.variables[v].defs[0]
	// A `var` initializer can be skipped even when its binding is accessible.
	return (def.kind == .parameter || (def.kind == .variable && def.parent_kind != 'var'
		&& tree.variables[v].references.any(tree.references[it].init)))
		&& !unb_has_write_after_initialization(tree, v)
}

// UnbTypeContext is what a type check needs from the rule: the file and its counters.
@[heap]
struct UnbTypeContext {
	root     C.vt_node
	abs_path string
mut:
	stats &Stats = unsafe { nil }
}

// unb_is_rest_parameter ports isRestParameter: a simple rest parameter never written.
fn (mut c Checker) unb_is_rest_parameter(root C.vt_node, t &estree.EsTree, node int) bool {
	if t.typ(node) != .identifier {
		return false
	}
	v := c.unb_find_variable(root, t, node)
	def := c.unb_single_definition(root, v) or { return false }
	if def.kind != .parameter {
		return false
	}
	name := c.es_index_of(t, def.name) or { return false }
	rest := t.nodes[name].parent
	function := c.es_index_of(t, def.node) or { return false }
	if rest < 0 || t.typ(rest) != .rest_element || t.typ(function) !in [
		.function_declaration,
		.function_expression,
		.arrow_function_expression,
	] || rest !in (t.list(function, .params) or {
		[]int{}
	}) {
		return false
	}
	tree := c.scope_tree(root)
	return tree.variables[v].references.all(!tree.references[it].write)
}

fn unb_is_typed_array_factory(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		objects:         unb_typed_arrays
		methods:         ['from', 'of']
		optional_call:   false
		optional_member: false
	)
}

// unb_is_array_node ports isArrayNode of utils/is-array.js; the receiver of the copying methods
// is an array of the array checker.
fn (mut c Checker) unb_is_array_node(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if t.typ(node) == .array_expression || c.unb_is_rest_parameter(ctx.root, t, node)
		|| un_is_method_call(t, node,
			objects:         ['Array']
			methods:         ['from', 'of']
			optional_call:   false
			optional_member: false
		) || un_is_method_call(t, node,
		objects:         ['Object']
		methods:         ['keys', 'values', 'entries', 'getOwnPropertyNames', 'getOwnPropertySymbols']
		optional_call:   false
		optional_member: false
	) {
		return true
	}
	if un_is_method_call(t, node,
		methods:         ['copyWithin', 'fill', 'reverse', 'sort', 'toReversed', 'toSorted', 'toSpliced',
			'with']
		optional_call:   false
		optional_member: false
	) {
		object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
		mut visited := map[int]bool{}
		return c.unb_get_type(t, object, unb_array_options(), mut ctx, mut visited) == .target
	}
	return false
}

// unb_is_target_node is the isTargetNode hook of the family, and the one of the rule.
// `visited` is that of the getType calling it: isStringNode's `isTarget` shares it.
fn (mut c Checker) unb_is_target_node(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if o.target_node_hook != unsafe { nil }
		&& o.target_node_hook(mut c, t, node, &o, mut ctx, mut visited) {
		return true
	}
	return match o.family {
		.array {
			c.unb_is_array_node(t, node, mut ctx)
		}
		.indexed_collection {
			c.unb_is_array_node(t, node, mut ctx) || unb_is_typed_array_factory(t, node)
		}
		.bigint_typed_array {
			unb_is_typed_array_factory(t, node) && (t.string_of(t.node(t.node(node, .callee) or {
				return false
			}, .object) or { return false }, .name) or { '' }) in ['BigInt64Array', 'BigUint64Array']
		}
		.builtin, .number_, .boolean_ {
			false
		}
		.bigint_ {
			c.unb_is_bigint_node(t, node, o, mut ctx, mut visited)
		}
		.string_, .possible_string {
			c.unb_is_string_node(t, node, o, mut ctx, mut visited)
		}
		.reg_exp {
			un_is_regex_literal(t, node)
		}
	}
}

// unb_is_non_target_node is the isNonTargetNode hook of the family, and the one of the rule.
fn (mut c Checker) unb_is_non_target_node(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) bool {
	if o.non_target_node_hook != unsafe { nil } && o.non_target_node_hook(mut c, t, node, mut ctx) {
		return true
	}
	return match o.family {
		.array, .indexed_collection {
			t.typ(node) in [.new_expression, .object_expression, .function_expression,
				.arrow_function_expression, .class_expression, .template_literal]
				|| unb_is_typed_array_factory(t, node)
		}
		else {
			false
		}
	}
}

// unb_static_kind is the getStaticType of the family, or the one of the rule.
fn unb_static_kind(value JsAny, t &estree.EsTree, node int, o UnbTypeOptions) UnbKind {
	if o.static_type_hook != unsafe { nil } {
		return o.static_type_hook(value, t, node)
	}
	return match o.family {
		.string_, .possible_string {
			if value.kind == .string_ { UnbKind.target } else { UnbKind.unknown }
		}
		.bigint_ {
			if value.kind == .bigint_ { UnbKind.target } else { UnbKind.unknown }
		}
		.reg_exp {
			if value.kind == .regexp_ { UnbKind.target } else { UnbKind.unknown }
		}
		else {
			if value.kind == .array_ {
				UnbKind.target
			} else if value.kind in [.null_, .undefined_] {
				UnbKind.nullish
			} else if t.typ(node) in [.identifier, .member_expression] {
				UnbKind.unknown
			} else {
				UnbKind.non_target
			}
		}
	}
}

// unb_type_from_static_value ports getTypeFromStaticValue.
fn (mut c Checker) unb_type_from_static_value(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) UnbKind {
	if o.no_static_type || (o.static_type_hook == unsafe { nil }
		&& o.family !in [.array, .indexed_collection, .bigint_, .string_, .possible_string, .reg_exp]) {
		return .unknown
	}
	value := c.unb_static_value_for_control_flow(ctx.root, t, node) or { return .unknown }
	kind := unb_static_kind(value.value, t, node, o)
	if kind != .unknown && c.unb_has_jsdoc_type_reference(ctx.root, t, node) {
		return .unknown
	}
	return kind
}

// unb_type_from_variable ports getTypeFromVariable.
fn (mut c Checker) unb_type_from_variable(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) UnbKind {
	v := c.unb_find_variable(ctx.root, t, node)
	if v < 0 || visited[v] {
		return .unknown
	}
	def := c.unb_single_definition(ctx.root, v) or { return .unknown }
	visited[v] = true
	name := c.es_index_of(t, def.name) or { -1 }
	mut annotation_kind := UnbKind.unknown
	if name >= 0 {
		mut type_visited := map[string]bool{}
		annotation_kind = c.unb_annotation_type(ctx.root, t, t.node(name, .type_annotation) or { -1 },
			c.unb_scope_of(ctx.root, t, name), o, mut type_visited)
		if t.flag(name, .optional) or { false } {
			annotation_kind = unb_combine_union([annotation_kind, .nullish], o)
		}
	}
	mut kind := UnbKind.unknown
	if annotation_kind != .unknown {
		kind = annotation_kind
	} else if init := c.unb_definition_initializer_of(t, def, 'const') {
		kind = c.unb_get_type(t, init, o, mut ctx, mut visited)
	}
	visited.delete(v)
	return kind
}

// unb_definition_initializer ports getDefinitionInitializer: the initializer of a variable or the
// default value of a simple parameter.
fn (mut c Checker) unb_definition_initializer(t &estree.EsTree, def ScopeDefinition) int {
	if def.kind == .variable {
		return c.unb_initializer(t, def) or { -1 }
	}
	if def.kind != .parameter {
		return -1
	}
	name := c.es_index_of(t, def.name) or { return -1 }
	parent := t.nodes[name].parent
	if parent >= 0 && t.typ(parent) == .assignment_pattern && t.node(parent, .left) or { -1 } == name {
		return t.node(parent, .right) or { -1 }
	}
	return -1
}

fn unb_is_function(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.function_declaration, .function_expression,
		.arrow_function_expression]
}

// unb_is_type_assertion ports isTypeScriptTypeAssertion (utils/unwrap-typescript-expression.js):
// `x as T` or `<T>x`.
fn unb_is_type_assertion(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.ts_as_expression, .ts_type_assertion]
}

// unb_is_annotated_expression ports isTypeScriptAnnotatedExpression: an assertion or `satisfies`.
fn unb_is_annotated_expression(t &estree.EsTree, node int) bool {
	return unb_is_type_assertion(t, node) || un_is_type(t, node, .ts_satisfies_expression)
}

// unb_is_const_assertion ports isTypeScriptConstAssertion: `as const` or `<const>`.
fn unb_is_const_assertion(t &estree.EsTree, node int) bool {
	if !unb_is_type_assertion(t, node) {
		return false
	}
	annotation := t.node(node, .type_annotation) or { return false }
	if t.typ(annotation) != .ts_type_reference {
		return false
	}
	name := t.node(annotation, .type_name) or { return false }
	return t.typ(name) == .identifier && (t.string_of(name, .name) or { '' }) == 'const'
}

// unb_is_in_literal_context ports isInTypeScriptLiteralContext: a const assertion or `satisfies`
// around the node (inside an object or an array too) can require a literal type.
fn unb_is_in_literal_context(t &estree.EsTree, node int) bool {
	mut expression := node
	for t.nodes[expression].parent >= 0 {
		parent := t.nodes[expression].parent
		if (unb_is_const_assertion(t, parent) || t.typ(parent) == .ts_satisfies_expression)
			&& (t.node(parent, .expression) or { -1 }) == expression {
			return true
		}
		if t.typ(parent) !in [.array_expression, .object_expression, .property]
			&& !unb_is_ts_wrapper(t, parent) && !(t.typ(parent) == .spread_element
			&& un_is_type(t, t.nodes[parent].parent, .array_expression)) {
			return false
		}
		expression = parent
	}
	return false
}

// unb_type_assertion ports getTypeScriptTypeAssertion: the first assertion from the outside of the
// expression, through its TypeScript wrappers (and ChainExpression with `allow_optional_chain`);
// -1 for none.
fn unb_type_assertion(t &estree.EsTree, from int, allow_optional_chain bool) int {
	mut node := from
	for node >= 0 {
		if unb_is_type_assertion(t, node) {
			return node
		}
		if !unb_is_ts_wrapper(t, node)
			&& !(allow_optional_chain && t.typ(node) == .chain_expression) {
			return -1
		}
		node = t.node(node, .expression) or { return -1 }
	}
	return -1
}

// unb_has_type_assertion ports hasTypeScriptTypeAssertion: an `as` or `<T>` among the TypeScript
// wrappers of the node.
fn unb_has_type_assertion(t &estree.EsTree, node int) bool {
	return unb_type_assertion(t, node, false) >= 0
}

// unb_unwrap_non_null ports unwrapTypeScriptNonNullExpression.
fn unb_unwrap_non_null(t &estree.EsTree, from int) int {
	mut node := from
	for node >= 0 && t.typ(node) == .ts_non_null_expression {
		node = t.node(node, .expression) or { return node }
	}
	return node
}

// unb_type_from_function_call ports getTypeFromFunctionCall: the return type of a local function.
fn (mut c Checker) unb_type_from_function_call(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) UnbKind {
	callee := t.node(node, .callee) or { return .unknown }
	if t.typ(callee) != .identifier {
		return .unknown
	}
	v := c.unb_find_variable(ctx.root, t, callee)
	def := c.unb_single_definition(ctx.root, v) or { return .unknown }
	if unb_has_write_after_initialization(c.scope_tree(ctx.root), v) {
		return .unknown
	}
	name := c.es_index_of(t, def.name) or { -1 }
	if name >= 0 && t.node(name, .type_annotation) != none {
		return .unknown
	}
	initializer := c.unb_definition_initializer(t, def)
	value := if def.kind == .function_name {
		c.es_index_of(t, def.node) or { -1 }
	} else if initializer >= 0 {
		unb_unwrap_ts(t, initializer)
	} else {
		-1
	}
	if value >= 0 && ((t.flag(value, .async) or { false }) || (t.flag(value, .generator) or { false })
		|| (def.kind == .parameter && (t.node(value, .return_type) != none
			|| unb_has_type_assertion(t, initializer)))) {
		return .unknown
	}
	mut function := -1
	if def.kind == .function_name {
		function = c.es_index_of(t, def.node) or { -1 }
	} else {
		mut init := c.unb_definition_initializer_of(t, def, '') or { -1 }
		for init >= 0 && t.typ(init) in [.ts_satisfies_expression, .ts_non_null_expression] {
			init = t.node(init, .expression) or { -1 }
		}
		if unb_is_function(t, init) {
			function = init
		}
	}
	if function >= 0 && t.node(function, .type_parameters) != none {
		return .unknown
	}
	if function >= 0 {
		if return_type := t.node(function, .return_type) {
			scope := c.unb_scope_of(ctx.root, t, function)
			mut type_visited := map[string]bool{}
			return c.unb_annotation_type(ctx.root, t, return_type, c.scope_tree(ctx.root).scopes[scope].upper,
				o, mut type_visited)
		}
	}
	if name >= 0 {
		if annotation := c.unb_jsdoc_type_annotation(ctx.root, t, name) {
			if annotation.optional {
				return .unknown
			}
			return c.unb_jsdoc_kind(UnbJsdocAnnotation{
				typ: unb_jsdoc_callable_return_type(annotation.typ)
			}, o)
		}
	}
	if function >= 0 {
		if annotation := c.unb_jsdoc_return_type(ctx.root, t, function) {
			return c.unb_jsdoc_kind(annotation, o)
		}
	}
	return .unknown
}

// unb_this_type ports getThisExpressionType.
fn (mut c Checker) unb_this_type(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) UnbKind {
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		typ := t.typ(parent)
		if typ in [.class_declaration, .class_expression] {
			mut visited := map[string]bool{}
			return c.unb_class_type(ctx.root, t, parent, c.unb_scope_of(ctx.root, t, parent), o, mut
				visited)
		}
		if typ == .static_block || (typ in [.accessor_property, .property_definition]
			&& (t.flag(parent, .static_) or { false })) {
			return .non_target
		}
		if typ in [.function_declaration, .function_expression] {
			params := t.list(parent, .params) or { []int{} }
			mut this_kind := UnbKind.unknown
			for param in params {
				if t.typ(param) == .identifier && (t.string_of(param, .name) or { '' }) == 'this' {
					mut visited := map[string]bool{}
					this_kind = c.unb_annotation_type(ctx.root, t, t.node(param, .type_annotation) or {
						-1
					}, c.unb_scope_of(ctx.root, t, parent), o, mut visited)
					break
				}
			}
			if this_kind != .unknown {
				return this_kind
			}
			grand := t.nodes[parent].parent
			if grand >= 0 && t.typ(grand) == .property && t.nodes[grand].parent >= 0
				&& t.typ(t.nodes[grand].parent) == .object_expression {
				return .non_target
			}
			if grand >= 0 && t.typ(grand) == .method_definition {
				if t.flag(grand, .static_) or { false } {
					return .non_target
				}
				parent = t.nodes[parent].parent
				continue
			}
			return .unknown
		}
		parent = t.nodes[parent].parent
	}
	return .unknown
}

// unb_super_type ports getSuperExpressionType.
fn (mut c Checker) unb_super_type(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) UnbKind {
	mut parent := t.nodes[node].parent
	for parent >= 0 {
		typ := t.typ(parent)
		if typ == .static_block || (typ in [.accessor_property, .property_definition,
			.method_definition]
			&& (t.flag(parent, .static_) or { false })) {
			return .non_target
		}
		if typ in [.class_declaration, .class_expression] {
			super_class := t.node(parent, .super_class) or { return .non_target }
			mut visited := map[string]bool{}
			return c.unb_class_reference_type(ctx.root, t, super_class, c.unb_scope_of(ctx.root,
				t, parent), o, mut visited)
		}
		parent = t.nodes[parent].parent
	}
	return .unknown
}

// unb_type_from_expression ports getTypeFromExpression.
fn (mut c Checker) unb_type_from_expression(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) UnbKind {
	match t.typ(node) {
		.identifier {
			return c.unb_type_from_variable(t, node, o, mut ctx, mut visited)
		}
		.call_expression {
			return c.unb_type_from_function_call(t, node, o, mut ctx)
		}
		.assignment_expression {
			return if (t.string_of(node, .operator) or { '' }) == '=' {
				c.unb_get_type(t, t.node(node, .right) or { -1 }, o, mut ctx, mut visited)
			} else {
				UnbKind.unknown
			}
		}
		.this_expression {
			return if o.check_class_syntax {
				c.unb_this_type(t, node, o, mut ctx)
			} else {
				UnbKind.unknown
			}
		}
		.super {
			return if o.check_class_syntax {
				c.unb_super_type(t, node, o, mut ctx)
			} else {
				UnbKind.unknown
			}
		}
		.new_expression {
			if !o.check_class_syntax {
				return .unknown
			}
			callee := t.node(node, .callee) or { return .unknown }
			mut type_visited := map[string]bool{}
			return c.unb_class_reference_type(ctx.root, t, callee, c.unb_scope_of(ctx.root, t, callee),
				o, mut type_visited)
		}
		.ts_as_expression, .ts_type_assertion {
			annotation := t.node(node, .type_annotation) or { return .unknown }
			mut type_visited := map[string]bool{}
			kind := c.unb_annotation_type(ctx.root, t, annotation, c.unb_scope_of(ctx.root, t, node),
				o, mut type_visited)
			return if kind == .unknown && t.typ(annotation) in [.ts_any_keyword, .ts_unknown_keyword] {
				c.unb_get_type(t, t.node(node, .expression) or { -1 }, o, mut ctx, mut visited)
			} else {
				kind
			}
		}
		.ts_non_null_expression {
			return c.unb_get_type(t, t.node(node, .expression) or { -1 }, o, mut ctx, mut visited)
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return .unknown }
			return c.unb_get_type(t, if expressions.len > 0 { expressions.last() } else { -1 }, o, mut
				ctx, mut visited)
		}
		.logical_expression {
			left := c.unb_get_type(t, t.node(node, .left) or { -1 }, o, mut ctx, mut visited)
			right := c.unb_get_type(t, t.node(node, .right) or { -1 }, o, mut ctx, mut visited)
			return unb_combine_union([left, right], o)
		}
		.conditional_expression {
			consequent := c.unb_get_type(t, t.node(node, .consequent) or { -1 }, o, mut ctx, mut
				visited)
			alternate := c.unb_get_type(t, t.node(node, .alternate) or { -1 }, o, mut ctx, mut
				visited)
			return unb_combine_union([consequent, alternate], o)
		}
		else {
			return .unknown
		}
	}
}

// unb_get_type ports getType.
fn (mut c Checker) unb_get_type(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) UnbKind {
	if node < 0 {
		return .unknown
	}
	if o.use_type_information_only {
		return c.unb_type_from_type_information(t, node, o, mut ctx)
	}
	// shouldInferWrappedExpressionType
	if t.typ(node) == .ts_satisfies_expression
		|| (o.require_supported_type_annotations && unb_is_const_assertion(t, node)) {
		return c.unb_get_type(t, t.node(node, .expression) or { -1 }, o, mut ctx, mut visited)
	}
	if annotation := t.node(node, .type_annotation) {
		// TSAsExpression and TSTypeAssertion have a typeAnnotation of their own too.
		mut type_visited := map[string]bool{}
		own := c.unb_annotation_type(ctx.root, t, annotation, c.unb_scope_of(ctx.root, t, node),
			o, mut type_visited)
		if own != .unknown {
			return own
		}
	} else if annotation := c.unb_jsdoc_type_annotation(ctx.root, t, node) {
		// A JSDoc annotation alone cannot account for skipped initializers or later writes.
		kind := if o.require_stable_jsdoc_bindings && t.typ(node) == .identifier
			&& !c.unb_is_stable_jsdoc_binding(ctx.root, t, node) {
			UnbKind.unknown
		} else {
			c.unb_jsdoc_kind(annotation, o)
		}
		return if kind == .unknown {
			c.unb_type_from_type_information(t, node, o, mut ctx)
		} else {
			kind
		}
	}
	from_expression := c.unb_type_from_expression(t, node, o, mut ctx, mut visited)
	if from_expression != .unknown {
		return from_expression
	}
	if t.typ(node) != .identifier {
		from_static := c.unb_type_from_static_value(t, node, o, mut ctx)
		if from_static != .unknown {
			return from_static
		}
	}
	if c.unb_is_target_node(t, node, o, mut ctx, mut visited) {
		return .target
	}
	if o.target_constructor_names.any(un_is_new(t, node, names: [it]))
		|| o.target_call_names.any(un_is_call(t, node, names: [it])) {
		return .target
	}
	from_types := c.unb_type_from_type_information(t, node, o, mut ctx)
	if from_types != .unknown {
		return from_types
	}
	return if c.unb_is_non_target_node(t, node, o, mut ctx) {
		UnbKind.non_target
	} else {
		UnbKind.unknown
	}
}

// unb_kind_of is the normalized kind of the node (getType of createTypeCheckers).
fn (mut c Checker) unb_kind_of(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) UnbKind {
	mut visited := map[int]bool{}
	return unb_normalize_kind(c.unb_get_type(t, node, o, mut ctx, mut visited))
}

// unb_is_target ports isTarget of createTypeCheckers.
fn (mut c Checker) unb_is_target(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) bool {
	mut visited := map[int]bool{}
	return c.unb_get_type(t, node, o, mut ctx, mut visited) == .target
}

// unb_is_known_non_target ports isKnownNonTarget of createTypeCheckers.
fn (mut c Checker) unb_is_known_non_target(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) bool {
	return c.unb_kind_of(t, node, o, mut ctx) == .non_target
}

// unb_should_skip_known_non_array_receiver ports shouldSkipKnownNonArrayReceiver
// (utils/should-skip-known-non-array-receiver.js): the receiver is known not to be an array or a
// typed array, and is not written as a literal, array, object, function or template.
fn (mut c Checker) unb_should_skip_known_non_array_receiver(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return t.typ(node) !in [.array_expression, .function_expression, .literal, .object_expression,
		.template_literal] && c.unb_is_known_non_target(t, node, unb_indexed_collection_options(), mut
		ctx)
}

// JSDoc types (utils/parse-jsdoc-type.js, utils/jsdoc.js and utils/jsdoc-type.js): the type facts
// the type checkers read from `@type`, `@param` and `@returns` tags. Texts are taken as code points,
// where JavaScript takes UTF-16 units: only the positions inside the comment differ.

// UnbJsdocType is a parsed JSDoc type: `kind` is unknown, name (`name`), nullish (`name`),
// non-primitive, nullable or optional (`children[0]` the element), union or intersection
// (`children`), or function (`children[0]` the return type).
struct UnbJsdocType {
	kind     string
	name     string
	children []UnbJsdocType
}

const unb_jsdoc_unknown = UnbJsdocType{
	kind: 'unknown'
}
const unb_jsdoc_array = UnbJsdocType{
	kind: 'name'
	name: 'Array'
}
const unb_jsdoc_non_primitive = UnbJsdocType{
	kind: 'non-primitive'
}
const unb_jsdoc_aliases = {
	'Boolean':   'boolean'
	'String':    'string'
	'Number':    'number'
	'Void':      'void'
	'Null':      'null'
	'Undefined': 'undefined'
}
const unb_jsdoc_reserved = ['import', 'typeof', 'extends', 'new']
const unb_jsdoc_unsupported = ['import', 'typeof', 'extends', 'new', 'keyof', 'infer', 'asserts',
	'is', 'readonly']
const unb_jsdoc_primitive_names = ['boolean', 'string', 'number', 'bigint', 'symbol', 'void', 'null',
	'undefined', 'true', 'false', 'Boolean', 'String', 'Number', 'Void', 'Null', 'Undefined', 'any',
	'unknown', 'never']

// unb_jsdoc_primitive is primitiveTypes.get(name).
fn unb_jsdoc_primitive(name string) ?UnbJsdocType {
	if name !in unb_jsdoc_primitive_names {
		return none
	}
	normalized := unb_jsdoc_aliases[name] or { name }
	if normalized in ['any', 'unknown', 'never'] {
		return unb_jsdoc_unknown
	}
	if normalized in ['null', 'undefined'] {
		return UnbJsdocType{
			kind: 'nullish'
			name: normalized
		}
	}
	return UnbJsdocType{
		kind: 'name'
		name: if normalized in ['true', 'false'] { 'boolean' } else { normalized }
	}
}

fn unb_is_id_start(r rune) bool {
	if r < 128 {
		return (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`) || r == `$` || r == `_`
	}
	program := jsregexp.regexp_compile('^\\p{ID_Start}$') or { return false }
	return jsregexp.regexp_test(program, r.str()) or { false }
}

fn unb_is_id_continue(r rune) bool {
	if r < 128 {
		return (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`) || (r >= `0` && r <= `9`) || r == `$`
			|| r == `_`
	}
	if r in [`‌`, `‍`] {
		return true
	}
	program := jsregexp.regexp_compile('^\\p{ID_Continue}$') or { return false }
	return jsregexp.regexp_test(program, r.str()) or { false }
}

// unb_is_identifier tests identifierPattern.
fn unb_is_identifier(text string) bool {
	runes := text.runes()
	return runes.len > 0 && unb_is_id_start(runes[0]) && runes[1..].all(unb_is_id_continue(it))
}

fn unb_is_digit(r rune) bool {
	return r >= `0` && r <= `9`
}

fn unb_is_hex_digit(r rune) bool {
	return unb_is_digit(r) || (r >= `a` && r <= `f`) || (r >= `A` && r <= `F`)
}

// unb_digits matches `d(?:_?d)*` at `i` for the digits of `is_digit`; the end, or `i` when none.
fn unb_digits(runes []rune, i int, is_digit fn (rune) bool) int {
	if i >= runes.len || !is_digit(runes[i]) {
		return i
	}
	mut j := i + 1
	for j < runes.len {
		if is_digit(runes[j]) {
			j++
		} else if runes[j] == `_` && j + 1 < runes.len && is_digit(runes[j + 1]) {
			j += 2
		} else {
			break
		}
	}
	return j
}

// unb_exponent matches `(?:[Ee][+\-]?\d(?:_?\d)*)?` at `i`.
fn unb_exponent(runes []rune, i int) int {
	if i < runes.len && runes[i] in [`e`, `E`] {
		mut j := i + 1
		if j < runes.len && runes[j] in [`+`, `-`] {
			j++
		}
		k := unb_digits(runes, j, unb_is_digit)
		if k > j {
			return k
		}
	}
	return i
}

// unb_number_token matches the numeric alternative of tokenPattern at `i` (with its `n`); -1 for
// none.
fn unb_number_token(runes []rune, i int) int {
	mut end := -1
	if i + 1 < runes.len && runes[i] == `0` && runes[i + 1] in [`x`, `X`, `b`, `B`, `o`, `O`] {
		digit := match runes[i + 1] {
			`x`, `X` { unb_is_hex_digit }
			`b`, `B` {
				fn (r rune) bool {
					return r in [`0`, `1`]
				}
			}
			else {
				fn (r rune) bool {
					return r >= `0` && r <= `7`
				}
			}
		}
		k := unb_digits(runes, i + 2, digit)
		if k > i + 2 {
			end = k
		}
	}
	if end < 0 && i < runes.len && unb_is_digit(runes[i]) {
		mut j := if runes[i] == `0` { i + 1 } else { unb_digits(runes, i, unb_is_digit) }
		if j < runes.len && runes[j] == `.` {
			j = unb_digits(runes, j + 1, unb_is_digit)
		}
		end = unb_exponent(runes, j)
	}
	if end < 0 && i + 1 < runes.len && runes[i] == `.` && unb_is_digit(runes[i + 1]) {
		end = unb_exponent(runes, unb_digits(runes, i + 1, unb_is_digit))
	}
	if end < 0 {
		return -1
	}
	if end < runes.len && runes[end] == `n` {
		end++
	}
	return end
}

// unb_jsdoc_tokens splits a JSDoc type like tokenPattern; none for a bad string literal. The
// second result holds the indexes of the tokens that follow a line break.
fn unb_jsdoc_tokens(text string) ?([]string, map[int]bool) {
	runes := text.runes()
	mut tokens := []string{}
	mut line_breaks := map[int]bool{}
	mut i := 0
	for i < runes.len {
		r := runes[i]
		if is_js_space(r) {
			mut j := i
			mut has_break := false
			for j < runes.len && is_js_space(runes[j]) {
				if runes[j] in [`\n`, `\r`, ` `, ` `] {
					has_break = true
				}
				j++
			}
			if has_break {
				line_breaks[tokens.len] = true
			}
			i = j
			continue
		}
		mut end := i + 1
		if r == `=` && i + 1 < runes.len && runes[i + 1] == `>` {
			end = i + 2
		} else if r == `.` && i + 2 < runes.len && runes[i + 1] == `.` && runes[i + 2] == `.` {
			end = i + 3
		} else if unb_is_id_start(r) {
			end = i + 1
			for end < runes.len && unb_is_id_continue(runes[end]) {
				end++
			}
		} else if number := unb_number_token_or_none(runes, i) {
			end = number
		} else if r in [`"`, `'`] {
			mut j := i + 1
			mut closed := false
			for j < runes.len {
				if runes[j] in [`\n`, `\r`] {
					break
				}
				if runes[j] == `\\` {
					if j + 1 < runes.len && runes[j + 1] !in [`\n`, `\r`] {
						j += 2
						continue
					}
					break
				}
				if runes[j] == r {
					closed = true
					break
				}
				j++
			}
			if closed {
				end = j + 1
			}
		}
		token := runes[i..end].string()
		if token[0] in [`"`, `'`] && (token.len == 1 || !unb_jsdoc_valid_string_escapes(token)) {
			return none
		}
		tokens << token
		i = end
	}
	return tokens, line_breaks
}

fn unb_number_token_or_none(runes []rune, i int) ?int {
	end := unb_number_token(runes, i)
	return if end < 0 { none } else { end }
}

// unb_jsdoc_valid_string_escapes ports hasValidStringEscapes.
fn unb_jsdoc_valid_string_escapes(token string) bool {
	runes := token.runes()
	mut i := 0
	for i + 1 < runes.len {
		if runes[i] != `\\` {
			i++
			continue
		}
		escape := runes[i + 1]
		following := if i + 2 <= runes.len - 1 { runes[i + 2..runes.len - 1] } else { []rune{} }
		if escape == `x` && !(following.len >= 2 && following[..2].all(unb_is_hex_digit(it))) {
			return false
		}
		if escape == `u` {
			four := following.len >= 4 && following[..4].all(unb_is_hex_digit(it))
			mut code_point_ok := false
			if following.len > 0 && following[0] == `{` {
				mut j := 1
				for j < following.len && j <= 6 && unb_is_hex_digit(following[j]) {
					j++
				}
				if j > 1 && j < following.len && following[j] == `}` {
					code_point_ok = following[1..j].string().parse_int(16, 64) or { 0x110000 } <= 0x10ffff
				}
			}
			if !four && !code_point_ok {
				return false
			}
		}
		i += 2
	}
	return true
}

// unb_is_numeric_literal_token ports isNumericLiteralToken.
fn unb_is_numeric_literal_token(token string) bool {
	if token == '' || !(unb_is_digit(token[0]) || (token[0] == `.` && token.len > 1
		&& unb_is_digit(token[1]))) {
		return false
	}
	if !token.ends_with('n') {
		return true
	}
	lower := token.to_lower()
	return lower.starts_with('0b') || lower.starts_with('0o') || lower.starts_with('0x')
		|| !lower.contains_any('.e')
}

// UnbJsdocParser is the state of parseJSDocumentType.
struct UnbJsdocParser {
	tokens      []string
	line_breaks map[int]bool
	closes      map[int]int // the closing `)` of each `(`
mut:
	index int
}

fn (p &UnbJsdocParser) at(i int) string {
	return if i >= 0 && i < p.tokens.len { p.tokens[i] } else { '' }
}

fn (mut p UnbJsdocParser) consume(token string) bool {
	if p.at(p.index) == token && p.index < p.tokens.len {
		p.index++
		return true
	}
	return false
}

fn (mut p UnbJsdocParser) expect(token string) ! {
	if !p.consume(token) {
		return error('Unsupported JSDoc type')
	}
}

fn (mut p UnbJsdocParser) parse_optional() !UnbJsdocType {
	typ := p.parse_union()!
	return if p.consume('=') {
		UnbJsdocType{
			kind:     'optional'
			children: [typ]
		}
	} else {
		typ
	}
}

fn (mut p UnbJsdocParser) parse_union() !UnbJsdocType {
	p.consume('|')
	mut elements := [p.parse_intersection()!]
	for p.consume('|') {
		elements << p.parse_intersection()!
	}
	return if elements.len == 1 {
		elements[0]
	} else {
		UnbJsdocType{
			kind:     'union'
			children: elements
		}
	}
}

fn (mut p UnbJsdocParser) parse_intersection() !UnbJsdocType {
	p.consume('&')
	mut elements := [p.parse_postfix()!]
	for p.consume('&') {
		elements << p.parse_postfix()!
	}
	return if elements.len == 1 {
		elements[0]
	} else {
		UnbJsdocType{
			kind:     'intersection'
			children: elements
		}
	}
}

fn (mut p UnbJsdocParser) parse_postfix() !UnbJsdocType {
	mut typ := UnbJsdocType{}
	if p.consume('?') {
		if p.at(p.index) in ['?', '!'] && p.index < p.tokens.len {
			return error('Unsupported JSDoc type')
		}
		typ = if p.index >= p.tokens.len || p.at(p.index) in [')', '>', ']', '}', ',', ';', '|',
			'&'] {
			unb_jsdoc_unknown
		} else {
			UnbJsdocType{
				kind:     'nullable'
				children: [p.parse_postfix()!]
			}
		}
	} else if p.consume('!') {
		if p.at(p.index) == '!' && p.index < p.tokens.len {
			return error('Unsupported JSDoc type')
		}
		typ = p.parse_postfix()!
	} else if p.consume('...') {
		p.parse_postfix()!
		typ = unb_jsdoc_non_primitive
	} else if p.consume('readonly') {
		typ = p.parse_postfix()!
		if typ.kind != 'name' || typ.name !in ['Array', 'ReadonlyArray'] {
			return error('Unsupported JSDoc type')
		}
	} else {
		typ = p.parse_primary()!
	}
	for p.index + 1 < p.tokens.len && p.tokens[p.index] == '[' && p.tokens[p.index + 1] == ']' {
		p.index += 2
		typ = unb_jsdoc_array
	}
	if p.consume('?') {
		return UnbJsdocType{
			kind:     'nullable'
			children: [typ]
		}
	}
	p.consume('!')
	return typ
}

// parse_list parses `opening member, member… closing` with a member parser chosen by `member`.
fn (mut p UnbJsdocParser) parse_list(opening string, closing string, member string) ! {
	p.expect(opening)!
	if p.consume(closing) {
		return
	}
	for {
		match member {
			'arrow' { p.parse_arrow_parameter()! }
			'function' { p.parse_function_parameter()! }
			'tuple' { p.parse_tuple_member()! }
			else { p.parse_union()! }
		}
		if p.consume(closing) {
			return
		}
		p.expect(',')!
		if p.consume(closing) {
			return
		}
	}
}

fn (mut p UnbJsdocParser) parse_arrow_parameter() ! {
	p.consume('...')
	token := p.at(p.index)
	if p.index >= p.tokens.len || !unb_is_identifier(token) || token in unb_jsdoc_reserved {
		return error('Unsupported JSDoc parameter')
	}
	p.index++
	p.consume('?')
	if p.consume(':') {
		p.parse_union()!
	}
}

fn (mut p UnbJsdocParser) parse_function_parameter() ! {
	if p.consume('this') {
		p.expect(':')!
	}
	p.parse_optional()!
}

fn (mut p UnbJsdocParser) parse_tuple_member() ! {
	name_index := p.index + if p.at(p.index) == '...' { 1 } else { 0 }
	colon_index := name_index + if p.at(name_index + 1) == '?' { 2 } else { 1 }
	if name_index < p.tokens.len && unb_is_identifier(p.at(name_index)) && p.at(colon_index) == ':' {
		p.index = colon_index + 1
	}
	p.parse_optional()!
}

fn (mut p UnbJsdocParser) parse_record() !UnbJsdocType {
	p.expect('{')!
	if p.consume('}') {
		return unb_jsdoc_unknown
	}
	mut signatures := []UnbJsdocType{}
	for !p.consume('}') {
		if p.index >= p.tokens.len {
			return error('Unsupported JSDoc property')
		}
		if p.at(p.index) == 'readonly' && p.at(p.index + 1) !in [':', '?', '(', ',', ';', '}'] {
			p.index++
		}
		if p.at(p.index) == '(' {
			p.parse_list('(', ')', 'arrow')!
			p.expect(':')!
			signatures << UnbJsdocType{
				kind:     'function'
				children: [p.parse_union()!]
			}
		} else if p.consume('[') {
			key := p.at(p.index)
			p.index++
			if !unb_is_identifier(key) {
				return error('Unsupported JSDoc index signature')
			}
			p.expect(':')!
			p.parse_union()!
			p.expect(']')!
			p.expect(':')!
			p.parse_union()!
		} else {
			key := p.at(p.index)
			p.index++
			if !unb_is_identifier(key) && !(key != '' && key[0] in [`"`, `'`])
				&& !unb_is_numeric_literal_token(key) {
				return error('Unsupported JSDoc property')
			}
			p.consume('?')
			if p.at(p.index) == '(' {
				p.parse_list('(', ')', 'arrow')!
			}
			if p.consume(':') {
				p.parse_union()!
			}
		}
		if !p.consume(',') && !p.consume(';') && p.at(p.index) != '}' && !p.line_breaks[p.index] {
			return error('Unsupported JSDoc property')
		}
	}
	if signatures.len == 0 {
		return unb_jsdoc_non_primitive
	}
	return if signatures.len == 1 {
		signatures[0]
	} else {
		UnbJsdocType{
			kind:     'intersection'
			children: signatures
		}
	}
}

fn (mut p UnbJsdocParser) parse_primary() !UnbJsdocType {
	token := p.at(p.index)
	if token == '(' {
		if close := p.closes[p.index] {
			if p.at(close + 1) == '=>' {
				p.parse_list('(', ')', 'arrow')!
				p.expect('=>')!
				return UnbJsdocType{
					kind:     'function'
					children: [p.parse_union()!]
				}
			}
		}
		p.index++
		typ := p.parse_optional()!
		p.expect(')')!
		return typ
	}
	if token == '[' {
		p.parse_list('[', ']', 'tuple')!
		return unb_jsdoc_array
	}
	if token == '{' {
		return p.parse_record()!
	}
	if token == 'function' && p.at(p.index + 1) == '(' {
		p.index++
		p.parse_list('(', ')', 'function')!
		return UnbJsdocType{
			kind:     'function'
			children: [if p.consume(':') { p.parse_union()! } else { unb_jsdoc_unknown }]
		}
	}
	if token == '*' {
		p.index++
		return unb_jsdoc_unknown
	}
	if token != '' && token[0] in [`"`, `'`] {
		p.index++
		return UnbJsdocType{
			kind: 'name'
			name: 'string'
		}
	}
	if token == '-' || (token != '' && (unb_is_digit(token[0]) || (token[0] == `.` && token.len > 1
		&& unb_is_digit(token[1])))) {
		p.consume('-')
		literal := p.at(p.index)
		p.index++
		if !unb_is_numeric_literal_token(literal) {
			return error('Unsupported JSDoc literal')
		}
		return UnbJsdocType{
			kind: 'name'
			name: if literal.ends_with('n') { 'bigint' } else { 'number' }
		}
	}
	return p.parse_named_type()!
}

fn (mut p UnbJsdocParser) parse_named_type() !UnbJsdocType {
	token := p.at(p.index)
	if p.index >= p.tokens.len || !unb_is_identifier(token) || token in unb_jsdoc_unsupported {
		return error('Unsupported JSDoc type')
	}
	mut name := token
	p.index++
	for p.consume('.') {
		if p.at(p.index) == '<' {
			break
		}
		if !unb_is_identifier(p.at(p.index)) {
			return error('Unsupported JSDoc type name')
		}
		name += '.${p.at(p.index)}'
		p.index++
	}
	if p.at(p.index) == '<' {
		if p.at(p.index + 1) == '>' || name in unb_jsdoc_primitive_names {
			return error('Unsupported JSDoc generic')
		}
		p.parse_list('<', '>', 'union')!
		if name == 'Object' {
			return unb_jsdoc_non_primitive
		}
	}
	return unb_jsdoc_primitive(name) or {
		UnbJsdocType{
			kind: 'name'
			name: name
		}
	}
}

// unb_parse_jsdoc_type ports parseJSDocumentType: unsupported or malformed syntax is unknown.
fn unb_parse_jsdoc_type(text string) UnbJsdocType {
	trimmed := js_trim(text)
	if primitive := unb_jsdoc_primitive(trimmed) {
		return primitive
	}
	if unb_is_identifier(trimmed) {
		return if trimmed in unb_jsdoc_unsupported {
			unb_jsdoc_unknown
		} else {
			UnbJsdocType{
				kind: 'name'
				name: trimmed
			}
		}
	}
	tokens, line_breaks := unb_jsdoc_tokens(text) or { return unb_jsdoc_unknown }
	pairs := {
		'(': ')'
		'[': ']'
		'{': '}'
		'<': '>'
	}
	mut closes := map[int]int{}
	mut openings := []int{}
	for index, token in tokens {
		if token in pairs {
			openings << index
		} else if token in [')', ']', '}', '>'] {
			if openings.len == 0 {
				return unb_jsdoc_unknown
			}
			opening := openings.pop()
			if pairs[tokens[opening]] != token {
				return unb_jsdoc_unknown
			}
			if tokens[opening] == '(' {
				closes[opening] = index
			}
		}
	}
	if openings.len > 0 {
		return unb_jsdoc_unknown
	}
	mut p := UnbJsdocParser{
		tokens:      tokens
		line_breaks: line_breaks
		closes:      closes
	}
	typ := p.parse_optional() or { return unb_jsdoc_unknown }
	return if p.index == tokens.len { typ } else { unb_jsdoc_unknown }
}

// unb_horizontal_space is `[^\S\n]`.
fn unb_horizontal_space(r rune) bool {
	return r != `\n` && is_js_space(r)
}

fn unb_skip_horizontal_whitespace(text []rune, from int, end int) int {
	mut start := from
	for start < end && unb_horizontal_space(text[start]) {
		start++
	}
	return start
}

// unb_skip_template_whitespace ports skipJSDocumentTemplateWhitespace: white space, and the `*`
// that starts a line of the comment.
fn unb_skip_template_whitespace(text []rune, from int, end int) int {
	mut start := from
	for start < end {
		start = unb_skip_horizontal_whitespace(text, start, end)
		if start >= text.len || text[start] != `\n` {
			return start
		}
		start++
		start = unb_skip_horizontal_whitespace(text, start, end)
		if start < text.len && text[start] == `*` {
			start++
		}
	}
	return start
}

// unb_delimited_end ports getJSDocumentDelimitedEnd: after the closing bracket that matches the
// one at `start`, skipping quoted text; -1 for none.
fn unb_delimited_end(text []rune, start int, end int, opening rune) int {
	closing := match opening {
		`{` { `}` }
		`[` { `]` }
		else { `)` }
	}
	mut depth := 0
	mut quote := rune(0)
	mut index := start
	for index < end {
		character := text[index]
		if quote != 0 {
			if character == `\\` {
				index += 2
				continue
			}
			if character == quote {
				quote = 0
			}
			index++
			continue
		}
		if character in [`"`, `'`, `\``] {
			quote = character
		} else if character == opening {
			depth++
		} else if character == closing {
			depth--
			if depth == 0 {
				return index + 1
			}
		}
		index++
	}
	return -1
}

// UnbJsdocTagStart is a tag of getJSDocumentTag: its lowercase name and where its content starts.
struct UnbJsdocTagStart {
	name          string
	content_start int
	line_start    int
}

// unb_jsdoc_tag ports getJSDocumentTag on the line [start, end):
// /^\s*(?:\*\s*)?(?<tag>@[\d\p{Letter}][\d\p{Letter}\-]*!?)(?=\s|\{|$)/v.
fn unb_jsdoc_tag(text []rune, start int, end int) ?UnbJsdocTagStart {
	is_letter_or_digit := fn (r rune) bool {
		if r < 128 {
			return (r >= `a` && r <= `z`) || (r >= `A` && r <= `Z`) || (r >= `0` && r <= `9`)
		}
		program := jsregexp.regexp_compile('^[\\d\\p{Letter}]$') or { return false }
		return jsregexp.regexp_test(program, r.str()) or { false }
	}
	mut i := start
	for i < end && is_js_space(text[i]) {
		i++
	}
	if i < end && text[i] == `*` {
		i++
		for i < end && is_js_space(text[i]) {
			i++
		}
	}
	if i >= end || text[i] != `@` || i + 1 >= end || !is_letter_or_digit(text[i + 1]) {
		return none
	}
	tag_start := i
	mut j := i + 2
	for j < end && (is_letter_or_digit(text[j]) || text[j] == `-`) {
		j++
	}
	if j < end && text[j] == `!` {
		j++
	}
	if j < end && !is_js_space(text[j]) && text[j] != `{` {
		// Backtracking cannot help: the name stops before `-` or `!` only to be followed by them.
		return none
	}
	mut name := text[tag_start + 1..j].string().to_lower()
	if name.ends_with('!') {
		name = name[..name.len - 1]
	}
	return UnbJsdocTagStart{
		name:          name
		content_start: j
		line_start:    start
	}
}

// unb_jsdoc_tags ports getJSDocumentTags: the tag that starts each line.
fn unb_jsdoc_tags(text []rune) []UnbJsdocTagStart {
	mut tags := []UnbJsdocTagStart{}
	mut line_start := 0
	for line_start < text.len {
		mut line_end := line_start
		for line_end < text.len && text[line_end] != `\n` {
			line_end++
		}
		if tag := unb_jsdoc_tag(text, line_start, line_end) {
			tags << tag
		}
		line_start = line_end + 1
	}
	return tags
}

// UnbJsdocTag is a parsed `@param`, `@type` or `@returns` tag (parseTag).
struct UnbJsdocTag {
	tag        string
	name       string
	typ        ?UnbJsdocType
	optional   bool
	name_range UnbRange // of the source, only with a name
}

// unb_parse_tag_type ports parseTagType: the braced type at `start` and where it ends.
fn unb_parse_tag_type(text []rune, start int, end int) ?(UnbJsdocType, int) {
	if start >= text.len || text[start] != `{` {
		return none
	}
	type_end := unb_delimited_end(text, start, end, `{`)
	if type_end < 0 {
		return none
	}
	// `\r?\n[^\S\n]*\*?` becomes a line break.
	inner := text[start + 1..type_end - 1]
	mut cleaned := []rune{cap: inner.len}
	mut i := 0
	for i < inner.len {
		if inner[i] == `\n` || (inner[i] == `\r` && i + 1 < inner.len && inner[i + 1] == `\n`) {
			i += if inner[i] == `\r` { 2 } else { 1 }
			for i < inner.len && unb_horizontal_space(inner[i]) {
				i++
			}
			if i < inner.len && inner[i] == `*` {
				i++
			}
			cleaned << `\n`
			continue
		}
		cleaned << inner[i]
		i++
	}
	return unb_parse_jsdoc_type(cleaned.string()), type_end
}

// unb_parse_tag ports parseTag; none for a tag that is dropped. `offset` is where the text starts in
// the source.
fn unb_parse_tag(text []rune, tag UnbJsdocTagStart, end int, offset int) ?UnbJsdocTag {
	is_parameter := tag.name in ['param', 'arg', 'argument']
	if !is_parameter && tag.name !in ['type', 'return', 'returns'] {
		return none
	}
	mut start := unb_skip_template_whitespace(text, tag.content_start, end)
	mut typ := ?UnbJsdocType(none)
	if start < text.len && text[start] == `{` {
		parsed, type_end := unb_parse_tag_type(text, start, end) or {
			return UnbJsdocTag{
				tag: tag.name
			}
		}
		typ = parsed
		start = unb_skip_template_whitespace(text, type_end, end)
	} else if !is_parameter {
		return UnbJsdocTag{
			tag: tag.name
		}
	}
	mut optional := false
	mut name := ''
	mut name_range := UnbRange{}
	if is_parameter {
		optional = start < text.len && text[start] == `[`
		name_end := if optional { unb_delimited_end(text, start, end, `[`) } else { end }
		if name_end < 0 || (name_end < end && !is_js_space(text[name_end])) {
			return none
		}
		if optional {
			start++
		}
		// parameterNamePattern
		if start >= name_end || !unb_is_id_start(text[start]) {
			return none
		}
		mut after_name := start + 1
		for after_name < name_end && unb_is_id_continue(text[after_name]) {
			after_name++
		}
		name = text[start..after_name].string()
		name_start := offset + text[..start].string().len
		name_range = UnbRange{name_start, name_start + name.len}
		next := unb_skip_template_whitespace(text, after_name, name_end)
		if optional {
			if next >= text.len || text[next] !in [`]`, `=`] {
				return none
			}
		} else if after_name < end && !is_js_space(text[after_name]) {
			return none
		}
		if typ == none {
			type_start := unb_skip_template_whitespace(text, if optional {
				name_end
			} else {
				after_name
			}, end)
			if parsed, _ := unb_parse_tag_type(text, type_start, end) {
				typ = parsed
			}
		}
	}
	return UnbJsdocTag{
		tag:        tag.name
		name:       name
		typ:        typ
		optional:   optional
		name_range: name_range
	}
}

// UnbFile is what the helpers remember of a file: whether it has JSDoc comments and the parsed
// tags of each one, by its start (getSourceCodeCache of utils/jsdoc-type.js).
struct UnbFile {
mut:
	tokens       voidptr // the SourceTokens it is about
	has_jsdoc    bool
	comment_tags map[int][]UnbJsdocTag
}

// unb_comment_tags ports getCommentTags: the parsed tags of a documentation comment (none when it
// has a `@typedef`, `@callback` or `@overload`).
fn (mut c Checker) unb_comment_tags(comment SourceToken) []UnbJsdocTag {
	if tags := c.file_unb.comment_tags[comment.start] {
		return tags
	}
	value := c.unb_comment_value(comment).runes()
	tags := unb_jsdoc_tags(value)
	mut out := []UnbJsdocTag{}
	if !tags.any(it.name in ['typedef', 'callback', 'overload']) {
		for i, tag in tags {
			end := if i + 1 < tags.len { tags[i + 1].line_start } else { value.len }
			if parsed := unb_parse_tag(value, tag, end, comment.start + 2) {
				out << parsed
			}
		}
	}
	c.file_unb.comment_tags[comment.start] = out
	return out
}

// unb_is_jsdoc_comment ports isJSDocumentComment: a block comment that starts with `*`.
fn (c &Checker) unb_is_jsdoc_comment(comment SourceToken) bool {
	return comment.kind == .block_comment
		&& src_view(c.src, comment.start, comment.end).starts_with('/**')
}

// unb_has_jsdoc_comments ports hasJSDocumentComments: the file has a JSDoc comment.
fn (mut c Checker) unb_has_jsdoc_comments(tokens &SourceTokens) bool {
	if c.file_unb.tokens != voidptr(tokens) {
		c.file_unb = UnbFile{
			tokens:    voidptr(tokens)
			has_jsdoc: tokens.comments.any(c.unb_is_jsdoc_comment(it))
		}
	}
	return c.file_unb.has_jsdoc
}

// unb_documentation_tags ports getDocumentationTags: the tags of the comment right before the
// first of the nodes that has one (a directive that disables or enables rules is not one).
fn (mut c Checker) unb_documentation_tags(t &estree.EsTree, tokens &SourceTokens, nodes []int) []UnbJsdocTag {
	for node in nodes {
		if node < 0 {
			continue
		}
		comments := tokens.comments_before(t.nodes[node].start)
		for i := comments.len - 1; i >= 0; i-- {
			if c.unb_is_disable_or_enable_directive(comments[i]) {
				continue
			}
			return if c.unb_is_jsdoc_comment(comments[i]) {
				c.unb_comment_tags(comments[i])
			} else {
				[]UnbJsdocTag{}
			}
		}
	}
	return []
}

fn unb_with_export(t &estree.EsTree, node int) []int {
	parent := t.nodes[node].parent
	return if parent >= 0 && t.typ(parent) in [.export_named_declaration, .export_default_declaration] {
		[node, parent]
	} else {
		[node]
	}
}

// unb_expression_owners ports getExpressionOwners: the nodes whose comment documents the
// expression (a function, most times), without those of enclosing functions or expressions.
fn unb_expression_owners(t &estree.EsTree, expression int) []int {
	mut node := expression
	mut owners := [node]
	for {
		parent := t.nodes[node].parent
		if !unb_is_ts_wrapper(t, parent) || t.node(parent, .expression) or { -1 } != node {
			break
		}
		node = parent
		owners << node
	}
	parent := t.nodes[node].parent
	if parent < 0 {
		return owners
	}
	if t.typ(parent) == .variable_declarator && t.node(parent, .init) or { -1 } == node {
		declaration := t.nodes[parent].parent
		owners << parent
		if (t.list(declaration, .declarations) or { []int{} }).len == 1 {
			owners << unb_with_export(t, declaration)
		}
		return owners
	}
	if t.typ(parent) == .assignment_expression && (t.string_of(parent, .operator) or { '' }) == '='
		&& t.node(parent, .right) or { -1 } == node && t.nodes[parent].parent >= 0
		&& t.typ(t.nodes[parent].parent) == .expression_statement {
		owners << parent
		owners << t.nodes[parent].parent
		return owners
	}
	if t.typ(parent) in [.property, .property_definition, .accessor_property, .method_definition]
		&& t.node(parent, .value) or { -1 } == node {
		owners << parent
		return owners
	}
	if t.typ(parent) in [.export_named_declaration, .export_default_declaration] {
		owners << parent
	}
	return owners
}

// unb_has_leading_jsdoc_comment ports hasLeadingJSDocumentComment: a JSDoc comment among those
// right before the offset (where a node or a token starts).
fn (c &Checker) unb_has_leading_jsdoc_comment(tokens &SourceTokens, offset int) bool {
	return tokens.comments_before(offset).any(c.unb_is_jsdoc_comment(it))
}

// unb_has_expression_type_tag is expressionTypeTagPattern.test(value): /(?:^|[\s*])@(?:(?:type|
// satisfies)(?![\p{ID_Continue}\p{Join_Control}$\-\\])|[\p{ID_Continue}\p{Join_Control}$]*\\u)/v,
// a tag of a type (after prose of the same line too), or one whose name has an escape.
fn unb_has_expression_type_tag(value string) bool {
	text := value.runes()
	starts_with := fn [text] (at int, word string) bool {
		runes := word.runes()
		return at + runes.len <= text.len && text[at..at + runes.len] == runes
	}
	for i, r in text {
		if r != `@` || (i > 0 && text[i - 1] != `*` && !is_js_space(text[i - 1])) {
			continue
		}
		for word in ['type', 'satisfies'] {
			end := i + 1 + word.len
			if starts_with(i + 1, word) && (end >= text.len || (!unb_is_id_continue(text[end])
				&& text[end] !in [`-`, `\\`])) {
				return true
			}
		}
		mut end := i + 1
		for end < text.len && unb_is_id_continue(text[end]) {
			end++
		}
		if starts_with(end, '\\u') {
			return true
		}
	}
	return false
}

// unb_has_leading_jsdoc_type ports hasLeadingJSDocumentType: one of the JSDoc comments right before
// the offset has a tag that gives a type to an expression.
fn (c &Checker) unb_has_leading_jsdoc_type(tokens &SourceTokens, offset int) bool {
	return tokens.comments_before(offset).any(c.unb_is_jsdoc_comment(it)
		&& unb_has_expression_type_tag(c.unb_comment_value(it)))
}

// unb_has_jsdoc_expression_comment ports hasJSDocumentExpressionComment: JSDoc right before a
// parenthesis around the node, where it can annotate the expression.
fn (mut c Checker) unb_has_jsdoc_expression_comment(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	if !c.unb_has_jsdoc_comments(tokens) {
		return false
	}
	for parenthesis in c.un_parentheses(t, tokens, node) {
		if c.token_is(parenthesis, '(') && c.unb_has_leading_jsdoc_comment(tokens, parenthesis.start) {
			return true
		}
	}
	return false
}

// unb_has_jsdoc_expression_type ports hasJSDocumentExpressionType: JSDoc gives a type to the
// expression, before one of its owners or a parenthesis around it.
fn (mut c Checker) unb_has_jsdoc_expression_type(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	if !c.unb_has_jsdoc_comments(tokens) {
		return false
	}
	for owner in unb_expression_owners(t, node) {
		if c.unb_has_leading_jsdoc_type(tokens, t.nodes[owner].start) {
			return true
		}
	}
	for parenthesis in c.un_parentheses(t, tokens, node) {
		if c.token_is(parenthesis, '(') && c.unb_has_leading_jsdoc_type(tokens, parenthesis.start) {
			return true
		}
	}
	return false
}

// unb_has_function_jsdoc_comment ports hasFunctionJSDocumentComment: JSDoc before the function,
// its declaration, its parameters, its `return` statement or parentheses around it.
fn (mut c Checker) unb_has_function_jsdoc_comment(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	if !c.unb_has_jsdoc_comments(tokens) {
		return false
	}
	mut owners := unb_expression_owners(t, node)
	parent := t.nodes[node].parent
	if parent >= 0 && t.typ(parent) == .return_statement {
		owners << parent
	}
	owners << t.list(node, .params) or { []int{} }
	for owner in owners {
		if c.unb_has_leading_jsdoc_comment(tokens, t.nodes[owner].start) {
			return true
		}
	}
	return c.unb_has_jsdoc_expression_comment(t, tokens, node)
}

// UnbJsdocAnnotation is an annotation of getAnnotation: its type (none when the tag has none) and
// whether it is optional.
struct UnbJsdocAnnotation {
	typ        ?UnbJsdocType
	optional   bool
	name_range ?UnbRange // of the name of a `@param`
}

// unb_jsdoc_annotation ports getAnnotation: the only tag that matches.
fn unb_jsdoc_annotation(tags []UnbJsdocTag, predicate fn (UnbJsdocTag) bool) ?UnbJsdocAnnotation {
	matches := tags.filter(predicate(it))
	if matches.len != 1 {
		return none
	}
	return UnbJsdocAnnotation{
		typ:        matches[0].typ
		optional:   matches[0].optional
		name_range: if matches[0].name != '' {
			?UnbRange(matches[0].name_range)
		} else {
			?UnbRange(none)
		}
	}
}

fn unb_jsdoc_has_type(a ?UnbJsdocAnnotation) bool {
	annotation := a or { return false }
	annotation.typ or { return false }
	return true
}

fn unb_jsdoc_is_optional_type(a ?UnbJsdocAnnotation) bool {
	annotation := a or { return false }
	typ := annotation.typ or { return false }
	return typ.kind == 'optional'
}

// unb_jsdoc_parameter_annotation ports getParameterAnnotation: the inline `@type` or the `@param`
// of a simple parameter.
fn (mut c Checker) unb_jsdoc_parameter_annotation(t &estree.EsTree, tokens &SourceTokens, node int) ?UnbJsdocAnnotation {
	parent := t.nodes[node].parent
	mut parameter := if parent >= 0 && t.typ(parent) == .assignment_pattern
		&& t.node(parent, .left) or { -1 } == node {
		parent
	} else {
		node
	}
	if t.nodes[parameter].parent >= 0 && t.typ(t.nodes[parameter].parent) == .ts_parameter_property {
		parameter = t.nodes[parameter].parent
	}
	function := t.nodes[parameter].parent
	if !unb_is_function(t, function) || parameter !in (t.list(function, .params) or { []int{} }) {
		return none
	}
	name := t.string_of(node, .name) or { '' }
	inline := unb_jsdoc_annotation(c.unb_documentation_tags(t, tokens, [node, parameter]), fn (tag UnbJsdocTag) bool {
		return tag.tag == 'type'
	})
	named := unb_jsdoc_annotation(c.unb_documentation_tags(t, tokens, unb_expression_owners(t,
		function)), fn [name] (tag UnbJsdocTag) bool {
		return tag.tag in ['param', 'arg', 'argument'] && tag.name == name
	})
	annotation := if unb_jsdoc_has_type(inline) { inline? } else { named? }
	optional := (t.flag(node, .optional) or { false })
		|| [inline, named].any(fn (a ?UnbJsdocAnnotation) bool {
			x := a or { return false }
			return x.optional || unb_jsdoc_is_optional_type(x)
		}(it))
	mut typ := annotation.typ
	if inner := annotation.typ {
		if inner.kind == 'optional' {
			typ = inner.children[0]
		}
	}
	mut name_range := ?UnbRange(none)
	if tag := named {
		name_range = tag.name_range
	}
	return UnbJsdocAnnotation{
		typ:        typ
		optional:   optional
		name_range: name_range
	}
}

// unb_jsdoc_parameter_name_range ports getJSDocumentParameterNameRange: where the `@param` tag of
// a simple parameter writes its name, whatever its type.
fn (mut c Checker) unb_jsdoc_parameter_name_range(t &estree.EsTree, tokens &SourceTokens, node int) ?UnbRange {
	if !c.unb_has_jsdoc_comments(tokens) {
		return none
	}
	annotation := c.unb_jsdoc_parameter_annotation(t, tokens, node)?
	return annotation.name_range
}

// unb_jsdoc_type_annotation ports getJSDocumentTypeAnnotation: the documented type of a binding or
// property, through the declaration of a simple identifier.
fn (mut c Checker) unb_jsdoc_type_annotation(root C.vt_node, t &estree.EsTree, node int) ?UnbJsdocAnnotation {
	tokens := c.un_tokens(t)
	if node < 0 || !c.unb_has_jsdoc_comments(tokens) || t.node(node, .type_annotation) != none {
		return none
	}
	parent := t.nodes[node].parent
	mut owners := []int{}
	if t.typ(node) in [.property, .property_definition, .accessor_property] {
		if unb_has_type_assertion(t, t.node(node, .value) or { -1 }) {
			return none
		}
		owners = [node]
	} else if t.typ(node) == .identifier {
		if parent >= 0 && t.typ(parent) == .variable_declarator && t.node(parent, .id) or { -1 } == node {
			if unb_has_type_assertion(t, t.node(parent, .init) or { -1 }) {
				return none
			}
			declaration := t.nodes[parent].parent
			owners = [node, parent]
			if (t.list(declaration, .declarations) or { []int{} }).len == 1 {
				owners << unb_with_export(t, declaration)
			}
		} else {
			if annotation := c.unb_jsdoc_parameter_annotation(t, tokens, node) {
				if unb_jsdoc_has_type(annotation) {
					return annotation
				}
			}
			v := c.unb_find_variable(root, t, node)
			def := c.unb_single_definition(root, v) or { return none }
			name := c.es_index_of(t, def.name) or { return none }
			return if name != node { c.unb_jsdoc_type_annotation(root, t, name) } else { none }
		}
	} else {
		return none
	}
	annotation := unb_jsdoc_annotation(c.unb_documentation_tags(t, tokens, owners), fn (tag UnbJsdocTag) bool {
		return tag.tag == 'type'
	})?
	return if unb_jsdoc_has_type(annotation) { annotation } else { none }
}

// unb_jsdoc_return_type ports getJSDocumentReturnType: the documented return type of a function
// (or the `@type` of a getter).
fn (mut c Checker) unb_jsdoc_return_type(root C.vt_node, t &estree.EsTree, node int) ?UnbJsdocAnnotation {
	tokens := c.un_tokens(t)
	if !c.unb_has_jsdoc_comments(tokens) || t.node(node, .return_type) != none {
		return none
	}
	owners := unb_expression_owners(t, node)
	for owner in owners {
		if t.typ(owner) == .variable_declarator {
			id := t.node(owner, .id) or { continue }
			if t.node(id, .type_annotation) != none {
				return none
			}
		} else if t.typ(owner) in [.property, .property_definition, .accessor_property]
			&& t.node(owner, .type_annotation) != none {
			return none
		}
	}
	parent := t.nodes[node].parent
	getter := parent >= 0 && (t.string_of(parent, .kind) or { '' }) == 'get'
		&& t.node(parent, .value) or { -1 } == node
	annotation := unb_jsdoc_annotation(c.unb_documentation_tags(t, tokens, owners), fn [getter] (tag UnbJsdocTag) bool {
		return tag.tag in ['return', 'returns'] || (tag.tag == 'type' && getter)
	})?
	return if unb_jsdoc_has_type(annotation) { annotation } else { none }
}

// UnbJsdocMatch is the `matches` of hasJSDocumentTypeReference.
type UnbJsdocMatch = fn (mut c Checker, root C.vt_node, t &estree.EsTree, node int) bool

// unb_has_jsdoc_binding_annotation ports hasJSDocumentBindingAnnotation.
fn unb_has_jsdoc_binding_annotation(mut c Checker, root C.vt_node, t &estree.EsTree, node int) bool {
	return t.typ(node) == .identifier && c.unb_jsdoc_type_annotation(root, t, node) != none
}

// unb_has_jsdoc_type_reference ports hasJSDocumentTypeReference: a documented type, through
// aliases or inside the expression, that static inference must not bypass.
fn (mut c Checker) unb_has_jsdoc_type_reference(root C.vt_node, t &estree.EsTree, node int) bool {
	return c.unb_has_jsdoc_type_reference_of(root, t, node, unb_has_jsdoc_binding_annotation)
}

// unb_has_jsdoc_type_reference_of is hasJSDocumentTypeReference(node, context, matches).
fn (mut c Checker) unb_has_jsdoc_type_reference_of(root C.vt_node, t &estree.EsTree, node int, matches UnbJsdocMatch) bool {
	mut visited := map[int]bool{}
	return c.unb_has_jsdoc_type_reference_in(root, t, node, matches, mut visited)
}

fn (mut c Checker) unb_has_jsdoc_type_reference_in(root C.vt_node, t &estree.EsTree, n int, matches UnbJsdocMatch, mut visited map[int]bool) bool {
	if n < 0 || !c.unb_has_jsdoc_comments(c.un_tokens(t)) {
		return false
	}
	node := unb_unwrap_ts(t, n)
	if matches(mut c, root, t, node) {
		return true
	}
	if t.typ(node) == .identifier {
		v := c.unb_find_variable(root, t, node)
		def := c.unb_single_definition(root, v) or { return false }
		if visited[v] {
			return false
		}
		init := c.unb_definition_initializer_of(t, def, '') or { return false }
		visited[v] = true
		return c.unb_has_jsdoc_type_reference_in(root, t, init, matches, mut visited)
	}
	if unb_is_function(t, node) || t.typ(node) in [.class_declaration, .class_expression] {
		return false
	}
	for child in unb_evaluated_children(t, node) {
		if c.unb_has_jsdoc_type_reference_in(root, t, child, matches, mut visited) {
			return true
		}
	}
	return false
}

// unb_jsdoc_members ports getJSDocumentTypeMembers: the members of a union or intersection, with
// the nested ones of the same kind.
fn unb_jsdoc_members(typ UnbJsdocType) []UnbJsdocType {
	mut out := []UnbJsdocType{}
	for element in typ.children {
		if element.kind == typ.kind {
			out << unb_jsdoc_members(element)
		} else {
			out << element
		}
	}
	return out
}

// unb_jsdoc_callable_return_type ports getJSDocumentCallableReturnType.
fn unb_jsdoc_callable_return_type(t ?UnbJsdocType) ?UnbJsdocType {
	typ := t?
	if typ.kind == 'function' {
		return typ.children[0]
	}
	if typ.kind !in ['union', 'intersection'] {
		return none
	}
	members := if typ.kind == 'intersection' {
		unb_jsdoc_members(typ).filter(it.kind != 'non-primitive')
	} else {
		typ.children
	}
	mut return_types := []UnbJsdocType{}
	for member in members {
		return_types << unb_jsdoc_callable_return_type(member)?
	}
	if return_types.len == 0 {
		return none
	}
	return UnbJsdocType{
		kind:     'union'
		children: return_types
	}
}

// unb_jsdoc_node_kind ports getJSDocumentTypeNodeType.
fn unb_jsdoc_node_kind(t ?UnbJsdocType, o UnbTypeOptions) UnbKind {
	typ := t or { return .unknown }
	match typ.kind {
		'nullable', 'optional' {
			return unb_combine_union([unb_jsdoc_node_kind(typ.children[0], o), .nullish], o)
		}
		'union' {
			return unb_combine_union(unb_jsdoc_members(typ).map(unb_jsdoc_node_kind(it, o)), o)
		}
		'intersection' {
			return if o.require_supported_type_annotations {
				UnbKind.non_target
			} else {
				unb_combine_intersection(typ.children.map(unb_jsdoc_node_kind(it, o)))
			}
		}
		'nullish' {
			return .nullish
		}
		else {
			if o.target_jsdoc_hook != unsafe { nil } && o.target_jsdoc_hook(typ) {
				return .target
			}
			if typ.kind == 'name' {
				known := unb_known_type_reference(typ.name, o)
				if known != .unknown {
					return known
				}
				if typ.name in ['boolean', 'string', 'number', 'bigint', 'symbol', 'void'] {
					return .non_target
				}
			}
			return if typ.kind in ['non-primitive', 'function'] {
				UnbKind.non_target
			} else {
				UnbKind.unknown
			}
		}
	}
}

// unb_jsdoc_kind ports getJSDocumentType: what an annotation says, nullish too when optional.
fn (c &Checker) unb_jsdoc_kind(annotation UnbJsdocAnnotation, o UnbTypeOptions) UnbKind {
	kind := unb_jsdoc_node_kind(annotation.typ, o)
	return if annotation.optional { unb_combine_union([kind, .nullish], o) } else { kind }
}

// unb_argument_removal_range ports getArgumentRemovalRange (fix/remove-argument.js):
// the argument with its parentheses, and the comma that goes with it.
fn (c &Checker) unb_argument_removal_range(t &estree.EsTree, tokens &SourceTokens, node int) ?UnbRange {
	call := t.nodes[node].parent
	arguments := t.list(call, .arguments)?
	index := arguments.index(node)
	parentheses := c.un_parentheses(t, tokens, node)
	mut start := if parentheses.len > 0 { parentheses[0].start } else { t.nodes[node].start }
	mut end := if parentheses.len > 0 { parentheses.last().end } else { t.nodes[node].end }
	if arguments.len == 1 {
		// The only argument: a dangling trailing comma goes too (`fn(a,)`).
		if after := tokens.after(end, false) {
			if c.token_is(after, ',') {
				end = after.end
			}
		}
	} else if index == 0 {
		// The first of several: through the comma after it and the gap after the comma.
		comma := tokens.after(end, false)?
		after_comma := tokens.after(comma.end, true)?
		end = after_comma.start
	} else {
		comma := tokens.before(start, false)?
		start = comma.start
	}
	return UnbRange{start, end}
}

// unb_remove_argument ports removeArgument: the comments of the removed range stay.
fn (c &Checker) unb_remove_argument(t &estree.EsTree, tokens &SourceTokens, node int) ?Fix {
	removal := c.unb_argument_removal_range(t, tokens, node)?
	call := t.nodes[node].parent
	arguments := t.list(call, .arguments)?
	index := arguments.index(node)
	comments := tokens.comments_inside(removal.start, removal.end).filter(it.end <= removal.end)
	if comments.len == 0 {
		return fix_remove_range(removal.start, removal.end)
	}
	// A line comment runs to the end of the line: it needs a line break after it.
	comment_text := fn [c] (comment SourceToken) string {
		text := c.src[comment.start..comment.end]
		return if comment.kind == .line_comment { text + c.unb_linebreak() } else { text }
	}
	if index == 0 && arguments.len > 1 {
		parentheses := c.un_parentheses(t, tokens, node)
		argument_end := if parentheses.len > 0 { parentheses.last().end } else { t.nodes[node].end }
		comma := tokens.after(argument_end, false)?
		range_text := c.src[removal.start..removal.end]
		argument_comments := comments.filter(it.end <= argument_end).map(comment_text(it)).join(' ')
		replacement := argument_comments + range_text[argument_end - removal.start..comma.start - removal.start] +
			range_text[comma.end - removal.start..]
		return fix_replace_range(removal.start, removal.end, replacement)
	}
	return fix_replace_range(removal.start, removal.end, comments.map(' ${comment_text(it)}').join(''))
}

// unb_member_object_needs_parens ports shouldAddParenthesesToMemberExpressionObject:
// the node as the object of a member expression, where `replacement` is (-1: the node itself).
fn (c &Checker) unb_member_object_needs_parens(t &estree.EsTree, tokens &SourceTokens, node int, replacement int) bool {
	if c.unb_should_add_parens_to_expression_start(t, tokens, node, replacement) {
		return true
	}
	return match t.typ(node) {
		.identifier, .member_expression, .call_expression, .chain_expression, .template_literal,
		.this_expression, .super, .array_expression, .meta_property, .import_expression,
		.tagged_template_expression, .ts_non_null_expression {
			false
		}
		.new_expression {
			!c.un_new_with_parentheses(t, tokens, node)
		}
		.literal {
			t.get(node, .value) is f64 && un_is_decimal_integer(un_raw(t, node))
		}
		else {
			true
		}
	}
}

// unb_member_object_text ports getMemberExpressionObjectText: the text of the node (with its
// parentheses) as the object of a member expression.
fn (c &Checker) unb_member_object_text(t &estree.EsTree, tokens &SourceTokens, node int, replacement int) string {
	text := c.un_parenthesized_text(t, tokens, node)
	if !c.un_is_parenthesized(t, tokens, node)
		&& c.unb_member_object_needs_parens(t, tokens, node, replacement) {
		return '(${text})'
	}
	return text
}

// unb_parent_pattern ports getParentPattern: the destructuring pattern that directly holds the
// node, through defaults, rest elements, object pattern properties and TypeScript wrappers; -1 for
// none.
fn unb_parent_pattern(t &estree.EsTree, node int) int {
	parent := t.nodes[node].parent
	if parent < 0 {
		return -1
	}
	if (unb_is_ts_wrapper(t, parent) && t.node(parent, .expression) or { -1 } == node)
		|| (t.typ(parent) == .assignment_pattern && t.node(parent, .left) or { -1 } == node)
		|| (t.typ(parent) == .rest_element && t.node(parent, .argument) or { -1 } == node) {
		return unb_parent_pattern(t, parent)
	}
	if t.typ(parent) == .property && t.node(parent, .value) or { -1 } == node
		&& t.nodes[parent].parent >= 0 && t.typ(t.nodes[parent].parent) == .object_pattern {
		return t.nodes[parent].parent
	}
	if t.typ(parent) in [.object_pattern, .array_pattern] {
		return parent
	}
	return -1
}

// unb_is_left_hand_side ports isLeftHandSide: the node (through optional chains and
// TypeScript wrappers) is written: assigned, updated, destructured into, iterated into or deleted.
fn unb_is_left_hand_side(t &estree.EsTree, n int) bool {
	node := unb_outermost_chain_and_ts(t, n)
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.assignment_expression, .assignment_pattern, .for_of_statement, .for_in_statement {
			t.node(parent, .left) or { -1 } == node
		}
		.update_expression, .rest_element {
			t.node(parent, .argument) or { -1 } == node
		}
		.array_pattern {
			node in (t.list(parent, .elements) or { []int{} })
		}
		.property {
			t.node(parent, .value) or { -1 } == node && t.nodes[parent].parent >= 0
				&& t.typ(t.nodes[parent].parent) == .object_pattern
				&& parent in (t.list(t.nodes[parent].parent, .properties) or { []int{} })
		}
		.unary_expression {
			(t.string_of(parent, .operator) or { '' }) == 'delete'
				&& t.node(parent, .argument) or { -1 } == node
		}
		else {
			false
		}
	}
}

// unb_is_in_unparenthesized_new_callee ports isInUnparenthesizedNewExpressionCallee: a call put
// there would become the argument list of the constructor.
fn (c &Checker) unb_is_in_unparenthesized_new_callee(t &estree.EsTree, tokens &SourceTokens, n int) bool {
	mut node := n
	for !c.un_is_parenthesized(t, tokens, node) {
		parent := t.nodes[node].parent
		if parent < 0 {
			return false
		}
		if t.typ(parent) == .new_expression && t.node(parent, .callee) or { -1 } == node {
			return true
		}
		if (t.typ(parent) == .member_expression && t.node(parent, .object) or { -1 } == node)
			|| (t.typ(parent) == .tagged_template_expression && t.node(parent, .tag) or { -1 } == node)
			|| (unb_is_ts_wrapper(t, parent) && t.node(parent, .expression) or { -1 } == node) {
			node = parent
			continue
		}
		break
	}
	return false
}

// unb_new_callee_member_of_needs_parens is shouldAddParenthesesToNewExpressionCallee of a member
// expression whose object is the node (doesMemberExpressionContainCallExpression from it).
fn (c &Checker) unb_new_callee_member_of_needs_parens(t &estree.EsTree, tokens &SourceTokens, object int) bool {
	mut current := object
	for !c.un_is_parenthesized(t, tokens, current) {
		if unb_is_ts_wrapper(t, current) {
			current = t.node(current, .expression) or { return false }
			continue
		}
		if t.typ(current) !in [.member_expression, .tagged_template_expression] {
			return t.typ(current) == .call_expression
		}
		current = if t.typ(current) == .member_expression {
			t.node(current, .object) or { return false }
		} else {
			t.node(current, .tag) or { return false }
		}
	}
	return false
}

// unb_contains_node ports containsNode without shouldSkip: the node or a node inside it is of
// one of the types.
fn unb_contains_type(t &estree.EsTree, node int, types []estree.NodeType) bool {
	if t.typ(node) in types {
		return true
	}
	return t.children(node).any(unb_contains_type(t, it, types))
}

// unb_has_possible_side_effect ports hasPossibleSideEffect: hasSideEffect, and tagged templates
// and spread elements too.
fn unb_has_possible_side_effect(t &estree.EsTree, node int) bool {
	return unb_has_side_effect(t, node, false)
		|| unb_contains_type(t, node, [.tagged_template_expression, .spread_element])
}

// unb_is_side_effect_free_function ports isSideEffectFreeFunction: an inline function whose
// parameters and body have no side effects.
fn unb_is_side_effect_free_function(t &estree.EsTree, node int) bool {
	if node < 0 || t.typ(node) !in [.arrow_function_expression, .function_expression] {
		return false
	}
	mut parts := t.list(node, .params) or { []int{} }
	parts << t.node(node, .body) or { return false }
	return parts.all(!unb_has_possible_side_effect(t, it))
}

// unb_has_type_arguments ports hasTypeArguments: `foo<string>()`.
fn unb_has_type_arguments(t &estree.EsTree, node int) bool {
	return t.node(node, .type_arguments) != none
}

// The checkers of utils/is-reg-exp.js, utils/is-string.js and utils/is-number.js, and the two
// builtin checkers they use: `Date` and the sized collections.

// unb_reg_exp_options are the options of isRegExp (createBuiltinTypeCheckers of `RegExp`, with
// isRegexLiteral and a RegExp static value as targets).
fn unb_reg_exp_options(check_class_heritage bool) UnbTypeOptions {
	return UnbTypeOptions{
		...unb_builtin_options('RegExp', [])
		family:               .reg_exp
		check_class_heritage: check_class_heritage
		target_call_names:    ['RegExp']
	}
}

// unb_date_options are those of isDate of utils/is-number.js and utils/is-string.js.
fn unb_date_options() UnbTypeOptions {
	return UnbTypeOptions{
		...unb_builtin_options('Date', [])
		check_class_heritage: false
	}
}

// unb_sized_collection_options are those of isSizedCollection of utils/is-number.js.
fn unb_sized_collection_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                   .builtin
		check_class_heritage:     false
		target_type_names:        ['Map', 'Set', 'ReadonlyMap', 'ReadonlySet']
		target_constructor_names: ['Map', 'Set']
	}
}

// unb_string_options are those of isStringTarget and isKnownNonString of utils/is-string.js.
fn unb_string_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:            .string_
		target_type_names: ['string']
		target_call_names: ['String', 'Date', 'encodeURI', 'encodeURIComponent', 'decodeURI',
			'decodeURIComponent', 'atob', 'btoa']
	}
}

// unb_number_options are those of isNumberTarget and isKnownNonNumber of utils/is-number.js.
fn unb_number_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:            .number_
		target_type_names: ['number']
		target_call_names: ['Number']
	}
}

// unb_is_reg_exp ports isRegExp of utils/is-reg-exp.js (`checkClassHeritage` is an override).
fn (mut c Checker) unb_is_reg_exp(t &estree.EsTree, node int, check_class_heritage bool, mut ctx UnbTypeContext) bool {
	return c.unb_is_target(t, node, unb_reg_exp_options(check_class_heritage), mut ctx)
}

// unb_is_string_type_annotation ports isStringTypeAnnotation of utils/is-string.js: `string` or
// a string literal type.
fn unb_is_string_type_annotation(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return match t.typ(node) {
		.ts_string_keyword { true }
		.ts_literal_type { unb_static_string_value(t, t.node(node, .literal) or { -1 }) != none }
		else { false }
	}
}

// unb_unmodified_let_initializer ports getUnmodifiedLetInitializer of utils/is-string.js: the
// initializer of a `let` of the name that is never written again.
fn (mut c Checker) unb_unmodified_let_initializer(root C.vt_node, t &estree.EsTree, node int) ?int {
	if t.typ(node) != .identifier {
		return none
	}
	v := c.unb_find_variable(root, t, node)
	def := c.unb_single_definition(root, v)?
	initializer := c.unb_definition_initializer_of(t, def, 'let')?
	if unb_has_write_after_initialization(c.scope_tree(root), v) {
		return none
	}
	return initializer
}

const unb_string_returning_methods = ['charAt', 'concat', 'normalize', 'padEnd', 'padStart', 'repeat',
	'slice', 'substring', 'toLocaleLowerCase', 'toLocaleUpperCase', 'toLowerCase', 'toString',
	'toUpperCase', 'toWellFormed', 'trim', 'trimEnd', 'trimStart', 'valueOf']

const unb_date_string_returning_methods = ['toDateString', 'toISOString', 'toLocaleDateString',
	'toLocaleString', 'toLocaleTimeString', 'toString', 'toTimeString', 'toUTCString']

// unb_is_string_node ports isStringNode of utils/is-string.js, the isTargetNode hook of the string
// checker: its `isTarget` is getType with the same options and `visited`.
fn (mut c Checker) unb_is_string_node(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if un_is_string_literal(t, node) || un_is_function_call(t, node, 'String')
		|| (t.typ(node) == .call_expression && !(t.flag(node, .optional) or { false })
			&& un_is_static_properties(t, t.node(node, .callee) or { -1 }, 'String', [
				'fromCharCode',
				'fromCodePoint',
				'raw',
			])) {
		return true
	}
	match t.typ(node) {
		.member_expression {
			return un_is_member(t, node, properties: ['source', 'flags'], optional: false)
				&& c.unb_is_reg_exp(t, t.node(node, .object) or { -1 }, false, mut ctx)
		}
		.tagged_template_expression {
			return un_is_member(t, t.node(node, .tag) or { -1 },
				objects:    ['String']
				properties: ['raw']
				optional:   false
			)
		}
		.call_expression {
			object := t.node(t.node(node, .callee) or { -1 }, .object) or { -1 }
			if un_is_method_call(t, node,
				methods:         ['join']
				optional_call:   false
				optional_member: false
			) {
				return c.unb_is_target(t, object, unb_indexed_collection_options(), mut ctx)
			}
			if un_is_method_call(t, node,
				methods:         unb_date_string_returning_methods
				optional_call:   false
				optional_member: false
			) && c.unb_is_target(t, object, unb_date_options(), mut ctx) {
				return true
			}
			return un_is_method_call(t, node,
				methods:         unb_string_returning_methods
				optional_call:   false
				optional_member: false
			) && c.unb_is_string_with(t, object, o, mut ctx, mut visited)
		}
		.template_literal {
			return true
		}
		.unary_expression {
			return (t.string_of(node, .operator) or { '' }) == 'typeof'
		}
		.binary_expression, .assignment_expression {
			operator := t.string_of(node, .operator) or { '' }
			left := t.node(node, .left) or { -1 }
			right := t.node(node, .right) or { -1 }
			if operator == '=' {
				return c.unb_is_string_with(t, right, o, mut ctx, mut visited)
			}
			return operator in ['+', '+='] && (c.unb_is_string_with(t, left, o, mut ctx, mut visited)
				|| c.unb_is_string_with(t, right, o, mut ctx, mut visited))
		}
		else {
			return false
		}
	}
}

// unb_is_string_with ports isString(node, context, isTarget) of utils/is-string.js, `isTarget`
// being getType of `o` with `visited`.
fn (mut c Checker) unb_is_string_with(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if node < 0 {
		return false
	}
	if t.typ(node) == .ts_satisfies_expression
		&& unb_is_string_type_annotation(t, t.node(node, .type_annotation) or { -1 }) {
		return true
	}
	if c.unb_get_type(t, node, o, mut ctx, mut visited) == .target {
		return true
	}
	v := c.unb_static_value_for_control_flow(ctx.root, t, c.unb_unmodified_let_initializer(ctx.root,
		t, node) or { node }) or { return false }
	return v.value.kind == .string_ && !c.unb_has_jsdoc_type_reference(ctx.root, t, node)
}

// unb_is_string ports isString of utils/is-string.js (with its default `isTarget`, isStringTarget).
fn (mut c Checker) unb_is_string(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	mut visited := map[int]bool{}
	return c.unb_is_string_with(t, node, unb_string_options(), mut ctx, mut visited)
}

// unb_is_known_non_string ports isKnownNonString of utils/is-string.js.
fn (mut c Checker) unb_is_known_non_string(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return c.unb_is_known_non_target(t, node, unb_string_options(), mut ctx)
}

// unb_has_string_type ports hasStringType of utils/is-string.js: a known string, or a union with a
// known string.
fn (mut c Checker) unb_has_string_type(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	mut visited := map[int]bool{}
	return c.unb_is_string_with(t, node, UnbTypeOptions{
		...unb_string_options()
		family:                      .possible_string
		treat_mixed_union_as_target: true
	}, mut ctx, mut visited)
}

// unb_bigint_options are those of isBigIntTarget and isKnownNonBigInt of utils/is-bigint.js.
fn unb_bigint_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:            .bigint_
		target_type_names: ['bigint']
		target_call_names: ['BigInt']
	}
}

// unb_bigint_typed_array_options are those of isKnownBigIntTypedArray of utils/is-array.js.
fn unb_bigint_typed_array_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                      .bigint_typed_array
		treat_mixed_union_as_target: true
		target_type_names:           ['BigInt64Array', 'BigUint64Array']
		target_constructor_names:    ['BigInt64Array', 'BigUint64Array']
	}
}

fn unb_is_bigint_literal(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) == .literal && t.string_of(node, .bigint) != none
}

// unb_is_bigint_type_annotation ports isBigIntTypeAnnotation of utils/is-bigint.js: `bigint` or a
// BigInt literal type.
fn unb_is_bigint_type_annotation(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return match t.typ(node) {
		.ts_big_int_keyword { true }
		.ts_literal_type { unb_is_bigint_literal(t, t.node(node, .literal) or { -1 }) }
		else { false }
	}
}

// unb_is_bigint_node ports isBigIntNode of utils/is-bigint.js, the isTargetNode hook of the BigInt
// checker: its `isTarget` is getType with the same options and `visited`.
fn (mut c Checker) unb_is_bigint_node(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if unb_is_bigint_literal(t, node) || un_is_function_call(t, node, 'BigInt') {
		return true
	}
	operator := t.string_of(node, .operator) or { '' }
	match t.typ(node) {
		.call_expression {
			return !(t.flag(node, .optional) or { false })
				&& un_is_static_properties(t, t.node(node, .callee) or { -1 }, 'BigInt', [
					'asIntN',
					'asUintN',
				])
		}
		.unary_expression {
			return operator in ['-', '~']
				&& c.unb_get_type(t, t.node(node, .argument) or { -1 }, o, mut ctx, mut visited) == .target
		}
		.binary_expression {
			return operator != '>>>' && unb_arithmetic_or_bitwise_operator(t, node) != ''
				&& c.unb_get_type(t, t.node(node, .left) or { -1 }, o, mut ctx, mut visited) == .target
				&& c.unb_get_type(t, t.node(node, .right) or { -1 }, o, mut ctx, mut visited) == .target
		}
		.update_expression {
			return c.unb_get_type(t, t.node(node, .argument) or { -1 }, o, mut ctx, mut visited) == .target
		}
		else {
			return false
		}
	}
}

// unb_is_bigint ports isBigInt of utils/is-bigint.js: `o` is unb_bigint_options(), with the
// overrides of the caller.
fn (mut c Checker) unb_is_bigint(t &estree.EsTree, node int, o UnbTypeOptions, mut ctx UnbTypeContext) bool {
	if node < 0 {
		return false
	}
	if t.typ(node) == .ts_satisfies_expression
		&& unb_is_bigint_type_annotation(t, t.node(node, .type_annotation) or { -1 }) {
		return true
	}
	if c.unb_is_target(t, node, o, mut ctx) {
		return true
	}
	value := c.unb_static_value_if_no_side_effects(ctx.root, t, node) or { return false }
	return value.value.kind == .bigint_ && !c.unb_has_jsdoc_type_reference(ctx.root, t, node)
}

// unb_arithmetic_or_bitwise_operator ports getArithmeticOrBitwiseOperator (ast/operators.js): the
// operator of a binary expression or of a compound assignment (`+` of `+=`), '' for any other.
fn unb_arithmetic_or_bitwise_operator(t &estree.EsTree, node int) string {
	mut operator := t.string_of(node, .operator) or { '' }
	if t.typ(node) == .assignment_expression {
		operator = operator#[..-1]
	} else if t.typ(node) != .binary_expression {
		return ''
	}
	return if operator in ['+', '-', '*', '/', '%', '**', '<<', '>>', '>>>', '&', '^', '|'] {
		operator
	} else {
		''
	}
}

// unb_is_number_type_annotation ports isNumberTypeAnnotation of utils/is-number.js: the bare
// `number` keyword or a numeric literal type.
fn unb_is_number_type_annotation(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	if t.typ(node) == .ts_number_keyword {
		return true
	}
	if t.typ(node) != .ts_literal_type {
		return false
	}
	literal := t.node(node, .literal) or { return false }
	return t.typ(literal) == .literal && t.get(literal, .value) is f64
}

// unb_has_number_type_annotation ports hasNumberTypeAnnotation of utils/is-number.js
// (hasTypeAnnotation of utils/type-check.js): a definition of the variable, not optional, is
// annotated `number` or a numeric literal type.
fn (mut c Checker) unb_has_number_type_annotation(root C.vt_node, t &estree.EsTree, node int) bool {
	v := c.unb_find_variable(root, t, node)
	if v < 0 {
		return false
	}
	tree := c.scope_tree(root)
	for def in tree.variables[v].defs {
		name := c.es_index_of(t, def.name) or { continue }
		if t.flag(name, .optional) or { false } {
			continue
		}
		annotation := t.node(name, .type_annotation) or { continue }
		if unb_is_number_type_annotation(t, t.node(annotation, .type_annotation) or { -1 }) {
			return true
		}
	}
	return false
}

const unb_math_methods = ['abs', 'acos', 'acosh', 'asin', 'asinh', 'atan', 'atanh', 'atan2', 'cbrt',
	'ceil', 'clz32', 'cos', 'cosh', 'exp', 'expm1', 'f16round', 'floor', 'fround', 'hypot', 'imul',
	'log', 'log1p', 'log10', 'log2', 'max', 'min', 'pow', 'random', 'round', 'sign', 'sin', 'sinh',
	'sqrt', 'tan', 'tanh', 'trunc']

const unb_date_number_returning_methods = ['getDate', 'getDay', 'getFullYear', 'getHours',
	'getMilliseconds', 'getMinutes', 'getMonth', 'getSeconds', 'getTime', 'getTimezoneOffset',
	'getUTCDate', 'getUTCDay', 'getUTCFullYear', 'getUTCHours', 'getUTCMilliseconds', 'getUTCMinutes',
	'getUTCMonth', 'getUTCSeconds', 'setDate', 'setFullYear', 'setHours', 'setMilliseconds',
	'setMinutes', 'setMonth', 'setSeconds', 'setTime', 'setUTCDate', 'setUTCFullYear', 'setUTCHours',
	'setUTCMilliseconds', 'setUTCMinutes', 'setUTCMonth', 'setUTCSeconds', 'valueOf']

// unb_is_number_returning_method_call ports isNumberReturningMethodCall of utils/is-number.js:
// `string.indexOf()`, `array.push()`, `indexed.findIndex()`, `date.getTime()`…
fn (mut c Checker) unb_is_number_returning_method_call(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if t.typ(node) != .call_expression || (t.flag(node, .optional) or { false }) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	if t.typ(callee) != .member_expression || (t.flag(callee, .computed) or { false })
		|| (t.flag(callee, .optional) or { false }) {
		return false
	}
	property := t.node(callee, .property) or { return false }
	if t.typ(property) != .identifier {
		return false
	}
	name := t.string_of(property, .name) or { '' }
	object := t.node(callee, .object) or { return false }
	return (name in ['charCodeAt', 'indexOf', 'lastIndexOf', 'localeCompare']
		&& c.unb_is_string(t, object, mut ctx))
		|| (name in ['push', 'unshift'] && c.unb_is_target(t, object, unb_array_options(), mut ctx))
		|| (name in ['indexOf', 'lastIndexOf', 'findIndex', 'findLastIndex']
			&& c.unb_is_target(t, object, unb_indexed_collection_options(), mut ctx))
		|| (name in unb_date_number_returning_methods
			&& c.unb_is_target(t, object, unb_date_options(), mut ctx))
}

// unb_is_numeric_property ports isNumericProperty of utils/is-number.js: the `length` of a
// function, a string or an indexed collection, the `size` of a Map or a Set.
fn (mut c Checker) unb_is_numeric_property(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if t.typ(node) != .member_expression || (t.flag(node, .computed) or { false })
		|| (t.flag(node, .optional) or { false }) {
		return false
	}
	property := t.node(node, .property) or { return false }
	if t.typ(property) != .identifier {
		return false
	}
	object := t.node(node, .object) or { return false }
	name := t.string_of(property, .name) or { '' }
	return match name {
		'length' {
			unb_is_function(t, object) || c.unb_is_string(t, object, mut ctx)
				|| c.unb_is_target(t, object, unb_indexed_collection_options(), mut ctx)
		}
		'size' {
			c.unb_is_target(t, object, unb_sized_collection_options(), mut ctx)
		}
		else {
			false
		}
	}
}

// unb_is_number ports isNumber of utils/is-number.js: the expression is surely a number
// (not a BigInt), from its syntax, its annotations, its static value or its type.
fn (mut c Checker) unb_is_number(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if node < 0 {
		return false
	}
	typ := t.typ(node)
	is_call := typ == .call_expression && !(t.flag(node, .optional) or { false })
	callee := if is_call { t.node(node, .callee) or { -1 } } else { -1 }
	if (typ == .literal && t.get(node, .value) is f64)
		|| un_is_static_properties(t, node, 'Math', un_math_properties)
		|| (is_call && un_is_static_properties(t, callee, 'Math', unb_math_methods))
		|| un_is_function_call(t, node, 'Number')
		|| c.unb_is_number_returning_method_call(t, node, mut ctx)
		|| un_is_static_properties(t, node, 'Number', un_number_properties)
		|| (is_call && (un_is_static_properties(t, callee, 'Number', ['parseFloat', 'parseInt'])
			|| un_is_static_properties(t, callee, 'Date', ['now', 'parse', 'UTC'])))
		|| un_is_function_call(t, node, 'parseInt') || un_is_function_call(t, node, 'parseFloat')
		|| c.unb_is_numeric_property(t, node, mut ctx) {
		return true
	}
	mut operator := t.string_of(node, .operator) or { '' }
	match typ {
		.assignment_expression, .binary_expression {
			left := t.node(node, .left) or { -1 }
			right := t.node(node, .right) or { -1 }
			if typ == .assignment_expression {
				if operator == '=' && c.unb_is_number(t, right, mut ctx) {
					return true
				}
				operator = operator[..operator.len - 1]
			}
			if operator == '+' && c.unb_is_number(t, left, mut ctx)
				&& c.unb_is_number(t, right, mut ctx) {
				return true
			}
			// `>>>` cannot be used on a BigInt.
			if operator == '>>>' {
				return true
			}
			// `a * b` may be a BigInt: one side must be a number.
			if operator in ['-', '*', '/', '%', '**', '<<', '>>', '|', '^', '&']
				&& (c.unb_is_number(t, left, mut ctx) || c.unb_is_number(t, right, mut ctx)) {
				return true
			}
		}
		.unary_expression {
			// `+` cannot be used on a BigInt.
			if operator == '+' {
				return true
			}
			if operator in ['-', '~']
				&& c.unb_is_number(t, t.node(node, .argument) or { -1 }, mut ctx) {
				return true
			}
		}
		.update_expression {
			if c.unb_is_number(t, t.node(node, .argument) or { -1 }, mut ctx) {
				return true
			}
		}
		.conditional_expression {
			consequent := c.unb_is_number(t, t.node(node, .consequent) or { -1 }, mut ctx)
			alternate := c.unb_is_number(t, t.node(node, .alternate) or { -1 }, mut ctx)
			if consequent && alternate {
				return true
			}
			test := t.node(node, .test) or { -1 }
			if value := c.unb_static_value_for_control_flow(ctx.root, t, test) {
				if !c.unb_has_jsdoc_type_reference(ctx.root, t, test)
					&& ((consequent && stv_to_boolean(value.value))
						|| (alternate && !stv_to_boolean(value.value))) {
					return true
				}
			}
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { []int{} }
			if expressions.len > 0 && c.unb_is_number(t, expressions.last(), mut ctx) {
				return true
			}
		}
		.identifier {
			if c.unb_has_number_type_annotation(ctx.root, t, node) {
				return true
			}
		}
		// `foo as number`, `foo satisfies number`, `<number>foo`
		.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion {
			if unb_is_number_type_annotation(t, t.node(node, .type_annotation) or { -1 }) {
				return true
			}
		}
		// `foo!`
		.ts_non_null_expression {
			if c.unb_is_number(t, t.node(node, .expression) or { -1 }, mut ctx) {
				return true
			}
		}
		else {}
	}
	if c.unb_is_target(t, node, unb_number_options(), mut ctx) {
		return true
	}
	if c.unb_has_jsdoc_type_reference(ctx.root, t, node) {
		return false
	}
	value := c.unb_static_value_for_control_flow(ctx.root, t, node) or { return false }
	return value.value.kind == .number_
}

// unb_is_regexp_constructor ports isRegExpConstructor (utils/get-static-value.js): `new RegExp(…)`
// or `RegExp(…)`.
fn unb_is_regexp_constructor(t &estree.EsTree, node int) bool {
	return un_is_call_or_new(t, node, names: ['RegExp'], optional: false)
}

// unb_is_safe_static_regexp_constructor_argument ports isSafeStaticRegExpConstructorArgument
// (utils/get-static-value.js): an argument without side effects whose static value is a RegExp or
// a primitive other than a symbol.
fn (mut c Checker) unb_is_safe_static_regexp_constructor_argument(root C.vt_node, t &estree.EsTree, node int) bool {
	if t.typ(node) == .spread_element || unb_has_side_effect(t, node, false) {
		return false
	}
	value := c.unb_static_value_for_control_flow(root, t, node) or { return false }
	return value.value.kind in [.regexp_, .null_, .bigint_, .boolean_, .number_, .string_, .undefined_]
}

// unb_static_regexp ports getStaticRegExp (utils/get-static-value.js): the RegExp a node
// evaluates to, through a constant initialized with a literal or a RegExp constructor of static
// arguments.
fn (mut c Checker) unb_static_regexp(root C.vt_node, t &estree.EsTree, node int) ?jsregexp.RegexpValue {
	if node < 0 {
		return none
	}
	if value := c.unb_static_value_for_control_flow(root, t, node) {
		if value.value.kind == .regexp_ {
			return js_regexp(value.value)
		}
	}
	mut initializer := -1
	if _, init := c.unb_const_definition(root, t, node) {
		initializer = unb_unwrap_ts(t, init)
	}
	constructor := if unb_is_regexp_constructor(t, node) {
		node
	} else if unb_is_regexp_constructor(t, initializer) {
		initializer
	} else {
		-1
	}
	if !un_is_regex_literal(t, initializer) && (constructor < 0
		|| (t.list(constructor, .arguments) or { []int{} }).any(!c.unb_is_safe_static_regexp_constructor_argument(root, t, it))) {
		return none
	}
	result := c.un_static_value(t, node)
	return if result.found && result.value.kind == .regexp_ {
		js_regexp(result.value)
	} else {
		none
	}
}

// unb_escape_string ports escapeString (utils/escape-string.js), which is
// quote-js-string: the string quoted with `quote`, with backslashes, the quote, control
// characters, DEL, U+2028, U+2029 and lone surrogates escaped (code points of the WTF-8 text).
fn unb_escape_string(s string, quote string) string {
	units := estree.utf16_units(s)
	mut out := quote
	mut i := 0
	for i < units.len {
		mut code := u32(units[i])
		mut length := 1
		if code >= 0xD800 && code <= 0xDBFF && i + 1 < units.len && units[i + 1] >= 0xDC00
			&& units[i + 1] <= 0xDFFF {
			code = 0x10000 + ((code - 0xD800) << 10) + (u32(units[i + 1]) - 0xDC00)
			length = 2
		}
		character := regexpp.utf16_to_wtf8(units[i..i + length])
		i += length
		if character == '\\' {
			out += '\\\\'
			continue
		}
		if character == quote {
			out += '\\${quote}'
			continue
		}
		if code <= 0x1F || code == 0x7F || code == 0x2028 || code == 0x2029
			|| (code >= 0xD800 && code <= 0xDFFF) {
			out += match code {
				10 { '\\n' }
				13 { '\\r' }
				9 { '\\t' }
				8 { '\\b' }
				12 { '\\f' }
				11 { '\\v' }
				0 { '\\u{0}' }
				else { '\\u{${code.hex()}}' }
			}
			continue
		}
		out += character
	}
	return out + quote
}

const unb_regexp_escape_characters = '\\^$.*+?()[]{}|/-'

// unb_character_class_characters ports getCharacterClassCharacters (shared/regexp-escape.js): the
// characters of a pattern that is one class of escapable characters (`[.*+?]`), none otherwise.
fn unb_character_class_characters(pattern string) ?map[u8]bool {
	if !pattern.starts_with('[') || !pattern.ends_with(']') || pattern.starts_with('[^') {
		return none
	}
	mut characters := map[u8]bool{}
	class := pattern[1..pattern.len - 1]
	for index := 0; index < class.len; index++ {
		mut character := class[index]
		mut is_escaped := false
		if character == `\\` {
			index++
			if index >= class.len {
				return none
			}
			character = class[index]
			is_escaped = true
		}
		if character == `-` && !is_escaped && index != 0 && index != class.len - 1 {
			return none
		}
		if character == `]` && !is_escaped && index != 0 {
			return none
		}
		if !unb_regexp_escape_characters.contains_u8(character) {
			return none
		}
		characters[character] = true
	}
	return characters
}

// unb_is_regexp_escape_replace_call ports isRegExpEscapeReplaceCall (shared/regexp-escape.js):
// `string.replace(/[.*+?^${}()|[\]\\]/g, '\\$&')`, the hand-written RegExp.escape() of
// prefer-regexp-escape.
fn unb_is_regexp_escape_replace_call(t &estree.EsTree, node int) bool {
	if !un_is_method_call(t, node,
		methods:          ['replace']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	arguments := t.list(node, .arguments) or { return false }
	pattern := arguments[0]
	if !un_is_regex_literal(t, pattern) {
		return false
	}
	info := t.get(pattern, .regex) as estree.RegexInfo
	if !info.flags.contains('g') || info.flags.contains('y') {
		return false
	}
	characters := unb_character_class_characters(info.pattern) or { return false }
	return characters.len >= 8 && (unb_static_string_value(t, arguments[1]) or { return false }) == '\\$&'
}

// singular (utils/singular.js) is `pluralize.singular` of pluralize 8.0.0: its irregular rules
// (single, plural; lowercased, in order, so the last plural of a single wins), its singular
// rules (its regular expressions, then those of its uncountable rules with `$0`) and its
// uncountable words. The regular expressions have the `i` flag; here every literal unit of their
// sources is in its canonical form (Canonicalize of the `i` flag without `u`), and they run
// without `i` on the canonical units of the word: the same matches, at the same positions (each
// unit maps to one), without the case-insensitive sets that make compiling them slow.
const unb_pluralize_irregulars = [
	['i', 'we'],
	['me', 'us'],
	['he', 'they'],
	['she', 'they'],
	['them', 'them'],
	['myself', 'ourselves'],
	['yourself', 'yourselves'],
	['itself', 'themselves'],
	['herself', 'themselves'],
	['himself', 'themselves'],
	['themself', 'themselves'],
	['is', 'are'],
	['was', 'were'],
	['has', 'have'],
	['this', 'these'],
	['that', 'those'],
	['echo', 'echoes'],
	['dingo', 'dingoes'],
	['volcano', 'volcanoes'],
	['tornado', 'tornadoes'],
	['torpedo', 'torpedoes'],
	['genus', 'genera'],
	['viscus', 'viscera'],
	['stigma', 'stigmata'],
	['stoma', 'stomata'],
	['dogma', 'dogmata'],
	['lemma', 'lemmata'],
	['schema', 'schemata'],
	['anathema', 'anathemata'],
	['ox', 'oxen'],
	['axe', 'axes'],
	['die', 'dice'],
	['yes', 'yeses'],
	['foot', 'feet'],
	['eave', 'eaves'],
	['goose', 'geese'],
	['tooth', 'teeth'],
	['quiz', 'quizzes'],
	['human', 'humans'],
	['proof', 'proofs'],
	['carve', 'carves'],
	['valve', 'valves'],
	['looey', 'looies'],
	['thief', 'thieves'],
	['groove', 'grooves'],
	['pickaxe', 'pickaxes'],
	['passerby', 'passersby'],
]
const unb_pluralize_singular_rules = [
	[r'S$', r''],
	[r'(SS)$', r'$1'],
	[r'(WI|KNI|(?:AFTER|HALF|HIGH|LOW|MID|NON|NIGHT|[^\w]|^)LI)VES$', r'$1fe'],
	[r'(AR|(?:WO|[AE])L|[EO][AO])VES$', r'$1f'],
	[r'IES$', r'y'],
	[r'\b([PL]|ZOMB|(?:NECK|CROSS)?T|COLL|FAER|FOOD|GEN|GOON|GROUP|LASS|TALK|GOAL|CUT)IES$', r'$1ie'],
	[r'\b(MON|SMIL)IES$', r'$1ey'],
	[r'\b((?:TIT)?M|L)ICE$', r'$1ouse'],
	[r'(SERAPH|CHERUB)IM$', r'$1'],
	[r'(X|CH|SS|SH|ZZ|TTO|GO|CHO|ALIAS|[^AOU]US|T[LM]AS|GAS|(?:HER|AT|GR)O|[AEIOU]RIS)(?:ES)?$',
		r'$1'],
	[r'(ANALY|DIAGNO|PARENTHE|PROGNO|SYNOP|THE|EMPHA|CRI|NE)(?:SIS|SES)$', r'$1sis'],
	[r'(MOVIE|TWELVE|ABUSE|E[MN]U)S$', r'$1'],
	[r'(TEST)(?:IS|ES)$', r'$1is'],
	[r'(ALUMN|SYLLAB|VIR|RADI|NUCLE|FUNG|CACT|STIMUL|TERMIN|BACILL|FOC|UTER|LOC|STRAT)(?:US|I)$',
		r'$1us'],
	[r'(AGEND|ADDEND|MILLENNI|DAT|EXTREM|BACTERI|DESIDERAT|STRAT|CANDELABR|ERRAT|OV|SYMPOSI|CURRICUL|QUOR)A$',
		r'$1um'],
	[r'(APHELI|HYPERBAT|PERIHELI|ASYNDET|NOUMEN|PHENOMEN|CRITERI|ORGAN|PROLEGOMEN|HEDR|AUTOMAT)A$',
		r'$1on'],
	[r'(ALUMN|ALG|VERTEBR)AE$', r'$1a'],
	[r'(COD|MUR|SIL|VERT|IND)ICES$', r'$1ex'],
	[r'(MATR|APPEND)ICES$', r'$1ix'],
	[r'(PE)(RSON|OPLE)$', r'$1rson'],
	[r'(CHILD)REN$', r'$1'],
	[r'(EAU)X?$', r'$1'],
	[r'MEN$', r'man'],
	[r'POK[EÉ]MON$', r'$0'],
	[r'[^AEIOU]ESE$', r'$0'],
	[r'DEER$', r'$0'],
	[r'FISH$', r'$0'],
	[r'MEASLES$', r'$0'],
	[r'O[IU]S$', r'$0'],
	[r'POX$', r'$0'],
	[r'SHEEP$', r'$0'],
]
const unb_pluralize_uncountables = ['adulthood', 'advice', 'agenda', 'aid', 'aircraft', 'alcohol',
	'ammo', 'analytics', 'anime', 'athletics', 'audio', 'bison', 'blood', 'bream', 'buffalo', 'butter',
	'carp', 'cash', 'chassis', 'chess', 'clothing', 'cod', 'commerce', 'cooperation', 'corps',
	'debris', 'diabetes', 'digestion', 'elk', 'energy', 'equipment', 'excretion', 'expertise',
	'firmware', 'flounder', 'fun', 'gallows', 'garbage', 'graffiti', 'hardware', 'headquarters',
	'health', 'herpes', 'highjinks', 'homework', 'housework', 'information', 'jeans', 'justice',
	'kudos', 'labour', 'literature', 'machinery', 'mackerel', 'mail', 'media', 'mews', 'moose',
	'music', 'mud', 'manga', 'news', 'only', 'personnel', 'pike', 'plankton', 'pliers', 'police',
	'pollution', 'premises', 'rain', 'research', 'rice', 'salmon', 'scissors', 'series', 'sewage',
	'shambles', 'shrimp', 'software', 'species', 'staff', 'swine', 'tennis', 'traffic', 'transportation',
	'trout', 'tuna', 'wealth', 'welfare', 'whiting', 'wildebeest', 'wildlife', 'you']

// unb_restore_case ports restoreCase of pluralize: `token` in the case of `word` (UTF-16 units).
fn unb_restore_case(word []u16, token []u16) []u16 {
	if word == token {
		return token
	}
	if word == jsregexp.js_to_lower(word) {
		return jsregexp.js_to_lower(token)
	}
	if word == jsregexp.js_to_upper(word) {
		return jsregexp.js_to_upper(token)
	}
	if word[..1] == jsregexp.js_to_upper(word[..1]) {
		if token.len == 0 {
			return token
		}
		mut out := jsregexp.js_to_upper(token[..1])
		out << jsregexp.js_to_lower(token[1..])
		return out
	}
	return jsregexp.js_to_lower(token)
}

// unb_legacy_canonicalize is Canonicalize of a regular expression with the `i` flag and without
// `u`: the upper case of the unit when that is one unit, and not an ASCII one for a unit that is
// not.
fn unb_legacy_canonicalize(unit u16) u16 {
	upper := jsregexp.js_to_upper([unit])
	if upper.len != 1 || (unit >= 128 && upper[0] < 128) {
		return unit
	}
	return upper[0]
}

// unb_pluralize_interpolate ports interpolate of pluralize: `$n` (one or two digits) of the
// replacement becomes the argument n of the replacer of String.prototype.replace (the match, the
// groups, the offset and the string), or '' when it is missing, undefined or empty (`|| ''`).
fn unb_pluralize_interpolate(replacement string, word []u16, start int, end int, slots []int) []u16 {
	groups := slots.len / 2 - 1
	units := utf16_units(replacement)
	mut out := []u16{}
	mut i := 0
	for i < units.len {
		if units[i] == u16(`$`) && i + 1 < units.len && unb_is_digit(rune(units[i + 1])) {
			mut j := i + 1
			mut index := 0
			for j < units.len && j < i + 3 && unb_is_digit(rune(units[j])) {
				index = index * 10 + int(units[j]) - 0x30
				j++
			}
			if index == 0 {
				out << word[start..end]
			} else if index <= groups {
				if slots[2 * index] >= 0 {
					out << word[slots[2 * index]..slots[2 * index + 1]]
				}
			} else if index == groups + 1 {
				if start != 0 {
					out << utf16_units(start.str())
				}
			} else if index == groups + 2 {
				out << word
			}
			i = j
			continue
		}
		out << units[i]
		i++
	}
	return out
}

// unb_pluralize_singular ports `pluralize.singular` (replaceWord with the irregular plurals as the
// replacements, the irregular singles as the words to keep, and the singular rules).
fn unb_pluralize_singular(word string) string {
	units := utf16_units(word)
	token := jsregexp.js_to_lower(units)
	token_text := stv_units_string(token)
	mut singles := map[string]string{}
	mut plurals := map[string]string{}
	for rule in unb_pluralize_irregulars {
		singles[rule[0]] = rule[1]
		plurals[rule[1]] = rule[0]
	}
	if token_text in singles {
		return stv_units_string(unb_restore_case(units, token))
	}
	if replacement := plurals[token_text] {
		return stv_units_string(unb_restore_case(units, utf16_units(replacement)))
	}
	// sanitizeWord
	if token.len == 0 || token_text in unb_pluralize_uncountables {
		return word
	}
	canonical := units.map(unb_legacy_canonicalize(it))
	for k := unb_pluralize_singular_rules.len - 1; k >= 0; k-- {
		rule := unb_pluralize_singular_rules[k]
		regex := jsregexp.js_regex_new(rule[0], '') or { continue }
		found, start, end, slots := regex.exec(canonical, 0) or { continue }
		if !found {
			continue
		}
		result := unb_pluralize_interpolate(rule[1], units, start, end, slots)
		restored := if start == end {
			if start > 0 { unb_restore_case(units[start - 1..start], result) } else { result }
		} else {
			unb_restore_case(units[start..end], result)
		}
		mut out := units[..start].clone()
		out << restored
		out << units[end..]
		return stv_units_string(out)
	}
	return word
}

// unb_singular ports singular (utils/singular.js): the singular of a name, or none when
// pluralize leaves it as it is.
fn unb_singular(original string) ?string {
	singularized := unb_pluralize_singular(original)
	if singularized != original {
		return singularized
	}
	return none
}

// unb_reserved_identifiers are those of `reservedIdentifiers({includeGlobalProperties: true})` of
// reserved-identifiers 1.2.0: the keywords and reserved words of ES2023, then the value
// properties of the global object.
const unb_reserved_identifiers = ['await', 'break', 'case', 'catch', 'class', 'const', 'continue',
	'debugger', 'default', 'delete', 'do', 'else', 'enum', 'export', 'extends', 'false', 'finally',
	'for', 'function', 'if', 'import', 'in', 'instanceof', 'new', 'null', 'return', 'super', 'switch',
	'this', 'throw', 'true', 'try', 'typeof', 'var', 'void', 'while', 'with', 'yield', 'implements',
	'interface', 'let', 'package', 'private', 'protected', 'public', 'static', 'arguments', 'eval',
	'globalThis', 'Infinity', 'NaN', 'undefined']

// unb_identifier_regex_test ports `identifierRegex().test(name)` of identifier-regex 1.1.0 (exact,
// checking the reserved words): the regular expression it builds, with the `u` flag.
fn unb_identifier_regex_test(name string) bool {
	pattern := '^(?<![@#\$_\\p{ID_Continue}\\p{ID_Start}])(?!(?:${unb_reserved_identifiers.join('|')})(?![\$_\\p{ID_Continue}]))[\$_\\p{ID_Start}][\$_\\u200C\\u200D\\p{ID_Continue}]*\$'
	regex := jsregexp.js_regex_new(pattern, 'u') or { return false }
	return regex.test(utf16_units(name)) or { false }
}

// unb_is_reference_identifier ports isReferenceIdentifier (ast/is-reference-identifier.js) of
// 81.0.2 without names: the non-computed key of a TSPropertySignature or a TSMethodSignature is
// not a reference.
fn unb_is_reference_identifier(t &estree.EsTree, node int) bool {
	if t.typ(node) != .identifier {
		return false
	}
	parent := t.nodes[node].parent
	if parent < 0 {
		return true
	}
	if t.typ(parent) in [.ts_property_signature, .ts_method_signature] {
		return (t.flag(parent, .computed) or { false }) || t.node(parent, .key) or { -1 } != node
	}
	return un_is_reference_identifier(t, node)
}

// unb_call_callee_needs_parens ports shouldAddParenthesesToCallExpressionCallee
// (utils/should-add-parentheses-to-call-expression-callee.js): a precedence lower than a call's,
// or a `new` expression.
fn unb_call_callee_needs_parens(t &estree.EsTree, node int) bool {
	return unb_precedence(t, node) < unb_precedence_call || t.typ(node) == .new_expression
}

// unb_should_add_parens_to_unary_replacement ports shouldAddParenthesesToUnaryExpressionReplacement
// (utils/should-add-parentheses-to-unary-expression-replacement.js): replacing the node with a
// unary expression needs grouping in what is around it (the left operand of `**`, a member object,
// a callee, a tag or a superclass), unless the node or a TypeScript wrapper around it is
// parenthesized (before `**`, parentheses around `as`, `satisfies` and `<T>` do not count: TypeScript
// drops them).
fn (c &Checker) unb_should_add_parens_to_unary_replacement(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	expression := unb_outermost_ts(t, node)
	parent := t.nodes[expression].parent
	if parent < 0 {
		return false
	}
	parent_type := t.typ(parent)
	is_exponentiation_left_operand := parent_type == .binary_expression
		&& (t.string_of(parent, .operator) or { '' }) == '**'
		&& t.node(parent, .left) or { -1 } == expression
	for current := node; current >= 0; current = t.nodes[current].parent {
		if c.un_is_parenthesized(t, tokens, current) && (!is_exponentiation_left_operand
			|| t.typ(current) !in [.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion]) {
			return false
		}
		if current == expression {
			break
		}
	}
	return is_exponentiation_left_operand
		|| (parent_type == .member_expression && t.node(parent, .object) or { -1 } == expression)
		|| (parent_type in [.call_expression, .new_expression]
			&& t.node(parent, .callee) or { -1 } == expression)
		|| (parent_type == .tagged_template_expression && t.node(parent, .tag) or { -1 } == expression)
		|| (parent_type in [.class_declaration, .class_expression]
			&& t.node(parent, .super_class) or { -1 } == expression)
}

// unb_is_same_reference ports isSameReference (utils/is-same-reference.js): two
// expressions that reference the same value, through optional chains and TypeScript wrappers;
// static strings (template literals without expressions too) compare by their value.
fn (mut c Checker) unb_is_same_reference(t &estree.EsTree, left_node int, right_node int) bool {
	left := unb_unwrap_chain_and_ts(t, left_node)
	right := unb_unwrap_chain_and_ts(t, right_node)
	if left_value := unb_static_string_value(t, left) {
		right_value := unb_static_string_value(t, right) or { return false }
		return left_value == right_value
	}
	if t.typ(left) != t.typ(right) {
		return false
	}
	match t.typ(left) {
		.super, .this_expression {
			return true
		}
		.identifier, .private_identifier {
			return t.string_of(left, .name) or { '' } == t.string_of(right, .name) or { '' }
		}
		.literal {
			return un_equal_literal_value(t, left, right)
		}
		.member_expression {
			left_object := t.node(left, .object) or { return false }
			right_object := t.node(right, .object) or { return false }
			if name := c.un_static_property_name(t, left) {
				// `x.y = x["y"]`
				return c.unb_is_same_reference(t, left_object, right_object)
					&& name == c.un_static_property_name(t, right) or { return false }
			}
			return (t.flag(left, .computed) or { false }) == (t.flag(right, .computed) or { false })
				&& c.unb_is_same_reference(t, left_object, right_object)
				&& c.unb_is_same_reference(t, t.node(left, .property) or { return false }, t.node(right,
					.property) or { return false })
		}
		else {
			return false
		}
	}
}

// unb_is_same_node ports isSameNode (shared/nullish-check.js): the same reference, or the same
// text; an update expression is never the same.
fn (mut c Checker) unb_is_same_node(t &estree.EsTree, left int, right int) bool {
	if c.unb_is_same_reference(t, left, right) {
		return true
	}
	if t.typ(left) != t.typ(right) {
		return false
	}
	match t.typ(left) {
		.await_expression {
			return c.unb_is_same_node(t, t.node(left, .argument) or { return false }, t.node(right,
				.argument) or { return false })
		}
		.logical_expression {
			return t.string_of(left, .operator) or { '' } == t.string_of(right, .operator) or { '' }
				&& c.unb_is_same_node(t, t.node(left, .left) or { return false }, t.node(right, .left) or {
					return false
				}) && c.unb_is_same_node(t, t.node(left, .right) or { return false }, t.node(right,
				.right) or { return false })
		}
		.unary_expression {
			return t.string_of(left, .operator) or { '' } == t.string_of(right, .operator) or { '' }
				&& t.flag(left, .prefix) or { false } == t.flag(right, .prefix) or { false }
				&& c.unb_is_same_node(t, t.node(left, .argument) or { return false }, t.node(right,
					.argument) or { return false })
		}
		.update_expression {
			return false
		}
		else {}
	}
	return c.un_text(t, left) == c.un_text(t, right)
}

// UnbNullishTest is what getNullishTest (shared/nullish-check.js) gives: the checked reference,
// the kind of the check ('nullish' for `==`/`!=`, else 'null' or 'undefined'; '' for a test of
// both) and whether the test is true when the reference is nullish.
struct UnbNullishTest {
	reference            int
	kind                 string
	is_true_when_nullish bool
}

// unb_nullish_kind ports getNullishKind: 'null', 'undefined' or ''.
fn (c &Checker) unb_nullish_kind(t &estree.EsTree, node int) string {
	if c.unb_is_null_literal(t, node) {
		return 'null'
	}
	return if un_is_undefined(t, node) { 'undefined' } else { '' }
}

// unb_nullish_binary_check ports getNullishBinaryCheck: `x == null`, `undefined !== x`…
fn (c &Checker) unb_nullish_binary_check(t &estree.EsTree, node int) ?UnbNullishTest {
	if node < 0 || t.typ(node) != .binary_expression {
		return none
	}
	operator := t.string_of(node, .operator) or { return none }
	if operator !in ['==', '===', '!=', '!=='] {
		return none
	}
	left := t.node(node, .left) or { return none }
	right := t.node(node, .right) or { return none }
	left_kind := c.unb_nullish_kind(t, left)
	right_kind := c.unb_nullish_kind(t, right)
	if (left_kind != '') == (right_kind != '') {
		return none
	}
	return UnbNullishTest{
		reference:            if left_kind != '' { right } else { left }
		kind:                 if operator.len == 2 {
			'nullish'
		} else if left_kind != '' {
			left_kind
		} else {
			right_kind
		}
		is_true_when_nullish: operator in ['==', '===']
	}
}

fn unb_checks_null_and_undefined(left UnbNullishTest, right UnbNullishTest) bool {
	return (left.kind == 'null' && right.kind == 'undefined')
		|| (left.kind == 'undefined' && right.kind == 'null')
}

// unb_nullish_test ports getNullishTest: the checked reference of `foo == null`,
// `foo != undefined` or `foo === null || foo === undefined`.
fn (mut c Checker) unb_nullish_test(t &estree.EsTree, node int) ?UnbNullishTest {
	if binary_check := c.unb_nullish_binary_check(t, node) {
		if binary_check.kind == 'nullish' {
			return binary_check
		}
	}
	if t.typ(node) != .logical_expression {
		return none
	}
	left := c.unb_nullish_binary_check(t, t.node(node, .left) or { return none })?
	right := c.unb_nullish_binary_check(t, t.node(node, .right) or { return none })?
	if !c.unb_is_same_node(t, left.reference, right.reference) {
		return none
	}
	operator := t.string_of(node, .operator) or { '' }
	if operator == '||' && left.is_true_when_nullish && right.is_true_when_nullish
		&& unb_checks_null_and_undefined(left, right) {
		return UnbNullishTest{
			reference:            left.reference
			is_true_when_nullish: true
		}
	}
	if operator == '&&' && !left.is_true_when_nullish && !right.is_true_when_nullish
		&& unb_checks_null_and_undefined(left, right) {
		return UnbNullishTest{
			reference:            left.reference
			is_true_when_nullish: false
		}
	}
	return none
}

// unb_member_access_operator_range ports getMemberAccessOperatorRange (utils/member-expression.js):
// from the end of the object (with its parentheses) to the property, or to the end of the `[`.
fn (c &Checker) unb_member_access_operator_range(t &estree.EsTree, tokens &SourceTokens, member int) (int, int) {
	object := t.node(member, .object) or { return t.nodes[member].start, t.nodes[member].start }
	_, start := c.un_parenthesized_range(t, tokens, object)
	property := t.node(member, .property) or { return start, start }
	if !(t.flag(member, .computed) or { false }) {
		return start, t.nodes[property].start
	}
	mut offset := t.nodes[property].start
	for {
		token := tokens.before(offset, false) or { return start, offset }
		if c.token_text(token) == '[' {
			return start, token.end
		}
		offset = token.start
	}
	return start, offset
}

// unb_negated_expression_text ports getNegatedExpressionText (utils/get-negated-expression-text.js):
// `!` and the node, in parentheses when it binds more loosely than `!`.
fn (c &Checker) unb_negated_expression_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	return '!' + c.unb_expression_text(t, tokens, node, unb_should_add_parens_to_unary_argument(t, node))
}

// unb_function_return_expression ports getFunctionReturnExpression (utils/function-body.js): the
// concise body of an arrow function, or the argument of a body that is only a `return`; -1 for
// none.
fn unb_function_return_expression(t &estree.EsTree, function int) int {
	body := t.node(function, .body) or { return -1 }
	if t.typ(body) != .block_statement {
		return body
	}
	statements := t.list(body, .body) or { return -1 }
	if statements.len == 1 && t.typ(statements[0]) == .return_statement {
		return t.node(statements[0], .argument) or { -1 }
	}
	return -1
}

// unb_combine_boolean_states ports combineBooleanStates (utils/get-type-boolean-state.js):
// 'boolean', 'non-boolean' or 'unknown'.
fn unb_combine_boolean_states(states []string) string {
	if states.len == 0 || 'unknown' in states {
		return 'unknown'
	}
	return if states.all(it == 'boolean') { 'boolean' } else { 'non-boolean' }
}

// unb_jsdoc_type_boolean_state ports getTypeBooleanState of utils/get-jsdoc-boolean-state.js.
fn unb_jsdoc_type_boolean_state(typ UnbJsdocType, allow_nullish bool, function_types_are_boolean bool) string {
	match typ.kind {
		'union' {
			members := unb_jsdoc_members(typ)
			types := if allow_nullish { members.filter(it.kind != 'nullish') } else { members }
			return unb_combine_boolean_states(types.map(unb_jsdoc_type_boolean_state(it,
				allow_nullish, function_types_are_boolean)))
		}
		'intersection' {
			members := unb_jsdoc_members(typ).filter(it.kind != 'non-primitive')
			return if members.len > 0 {
				unb_combine_boolean_states(members.map(unb_jsdoc_type_boolean_state(it,
					allow_nullish, function_types_are_boolean)))
			} else {
				'non-boolean'
			}
		}
		'nullable', 'optional' {
			return if allow_nullish {
				unb_jsdoc_type_boolean_state(typ.children[0], allow_nullish, function_types_are_boolean)
			} else {
				'unknown'
			}
		}
		'function' {
			return if function_types_are_boolean {
				unb_jsdoc_type_boolean_state(typ.children[0], allow_nullish, false)
			} else {
				'non-boolean'
			}
		}
		else {
			state := unb_jsdoc_node_kind(typ, UnbTypeOptions{
				family:                .builtin
				target_type_names:     ['boolean']
				non_target_type_names: ['Array', 'ReadonlyArray', 'Promise', 'PromiseLike']
			})
			return match state {
				.target { 'boolean' }
				.non_target { 'non-boolean' }
				else { 'unknown' }
			}
		}
	}
}

// unb_jsdoc_boolean_state ports getJSDocumentBooleanState (utils/get-jsdoc-boolean-state.js).
fn unb_jsdoc_boolean_state(annotation UnbJsdocAnnotation, allow_nullish bool, function_types_are_boolean bool) string {
	if annotation.optional && !allow_nullish {
		return 'unknown'
	}
	typ := annotation.typ or { return 'unknown' }
	return unb_jsdoc_type_boolean_state(typ, allow_nullish, function_types_are_boolean)
}

// isBoolean (utils/is-boolean.js): an expression known to evaluate to a boolean, from
// its annotations (TypeScript and JSDoc), its static value, its syntax, the functions it calls,
// the constants it reads and, when the parser has a program, its type. Where JavaScript's call
// stack would overflow (alias chains thousands of constants long), the check fails with an error,
// as the RangeError does upstream; veslint stops at unb_boolean_max_depth nested expressions (or
// constants of getKnownExpressionKind), where its stack is safe.

const unb_boolean_max_depth = 2000

const unb_boolean_binary_operators = ['>', '>=', '<', '<=', '==', '===', '!=', '!==', 'in', 'instanceof']

const unb_boolean_global_functions = ['Boolean', 'isFinite', 'isNaN']

const unb_boolean_static_methods = {
	'Array':       ['isArray']
	'ArrayBuffer': ['isView']
	'Atomics':     ['isLockFree']
	'Error':       ['isError']
	'Number':      ['isFinite', 'isInteger', 'isNaN', 'isSafeInteger']
	'Object':      ['hasOwn', 'is', 'isExtensible', 'isFrozen', 'isSealed']
	'Reflect':     ['defineProperty', 'deleteProperty', 'has', 'isExtensible', 'preventExtensions',
		'set', 'setPrototypeOf']
	'URL':         ['canParse']
}

const unb_boolean_methods_by_expression_kind = {
	'array':           ['every', 'includes', 'some']
	'keyedCollection': ['has']
	'regexp':          ['test']
	'set':             ['has', 'isDisjointFrom', 'isSubsetOf', 'isSupersetOf']
	'string':          ['endsWith', 'includes', 'isWellFormed', 'startsWith']
	'weakSet':         ['has']
}

const unb_boolean_properties_by_expression_kind = {
	'regexp': ['dotAll', 'global', 'hasIndices', 'ignoreCase', 'multiline', 'sticky', 'unicode',
		'unicodeSets']
}

// Identifiers use their binding types, and the others cannot produce primitive booleans
// (excludedStaticBooleanNodeTypes).
const unb_excluded_static_boolean_types = [estree.NodeType.array_expression,
	.arrow_function_expression, .class_expression, .function_expression, .identifier, .new_expression,
	.object_expression, .tagged_template_expression, .template_literal]

// unb_is_boolean_operator_expression ports isBooleanOperatorExpression: a comparison, `!` or `delete`.
fn unb_is_boolean_operator_expression(t &estree.EsTree, node int) bool {
	operator := t.string_of(node, .operator) or { return false }
	return match t.typ(node) {
		.binary_expression { operator in unb_boolean_binary_operators }
		.unary_expression { operator in ['!', 'delete'] }
		else { false }
	}
}

// unb_boolean_options are those of isKnownNonBoolean.
fn unb_boolean_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                .boolean_
		target_type_names:     ['boolean']
		non_target_type_names: ['Array', 'ReadonlyArray', 'Promise', 'PromiseLike']
	}
}

// unb_named_type_options are those of createNamedTypeChecker.
fn unb_named_type_options(names []string) UnbTypeOptions {
	return UnbTypeOptions{
		family:               .builtin
		check_class_heritage: false
		target_type_names:    names
	}
}

// unb_mutable_keyed_collection_options are those of isMutableKeyedCollection.
fn unb_mutable_keyed_collection_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                   .builtin
		check_class_heritage:     false
		target_type_names:        ['Map', 'Set', 'WeakMap', 'WeakSet']
		non_target_type_names:    ['ReadonlyMap', 'ReadonlySet']
		target_constructor_names: ['Map', 'Set', 'WeakMap', 'WeakSet']
	}
}

// unb_is_boolean_target_type_annotation is the isTargetTypeAnnotation hook of isKnownNonBoolean:
// `boolean`, `true` or `false`.
fn unb_is_boolean_target_type_annotation(t &estree.EsTree, node int) bool {
	if t.typ(node) == .ts_boolean_keyword {
		return true
	}
	return t.typ(node) == .ts_literal_type && t.get(t.node(node, .literal) or { return false }, .value) is bool
}

// unb_is_boolean_ts_type ports isBooleanTypeScriptType: `boolean`, `true` or `false`, a union of them
// or what is constrained to them.
fn (mut c Checker) unb_is_boolean_ts_type(t TypeResponse) !bool {
	if t.flags & type_flag_union != 0 {
		for part in c.members_of(t)! {
			if !c.unb_is_boolean_ts_type(part)! {
				return false
			}
		}
		return true
	}
	constraint := c.base_constraint(t)!
	if !constraint.is_null() && constraint.id != t.id {
		return c.unb_is_boolean_ts_type(constraint)
	}
	return t.flags & type_flag_boolean_like != 0
}

// unb_symbol_at ports checker.getSymbolAtLocation for a node of the file.
fn (mut c Checker) unb_symbol_at(t &estree.EsTree, node int, mut ctx UnbTypeContext) ?SymbolResponse {
	if c.vue_wrap_text.snippet != unsafe { nil } {
		return none
	}
	ts := t.ts_node(node)?
	c.resolve_node_types([ts], ctx.abs_path, mut ctx.stats) or { return none }
	symbols := c.name_symbols([c.nodes.handle(node_key(ts))?]) or { return none }
	return if symbols.len == 1 && !symbols[0].is_null() { symbols[0] } else { none }
}

// unb_stable_property_name ports getStablePropertyName: the static name of the property of a member
// expression.
fn (mut c Checker) unb_stable_property_name(root C.vt_node, t &estree.EsTree, member int) ?string {
	property := t.node(member, .property)?
	if !(t.flag(member, .computed) or { false }) {
		return if t.typ(property) == .private_identifier {
			none
		} else {
			t.string_of(property, .name)
		}
	}
	result := c.unb_static_value_for_control_flow(root, t, property)?
	return if result.value.kind in [.string_, .number_] {
		js_any_string_value(result.value)
	} else {
		none
	}
}

// unb_ts_property_names ports getTypeScriptPropertyNames: the names of the properties a member
// expression can read.
fn (mut c Checker) unb_ts_property_names(t &estree.EsTree, member int, mut ctx UnbTypeContext) ?[]string {
	if name := c.unb_stable_property_name(ctx.root, t, member) {
		return [name]
	}
	property := t.node(member, .property)?
	if !c.unc_has_strict_null_checks() || t.typ(property) != .identifier {
		return none
	}
	// Use the type only for keys supplied by the caller. An unchecked read can infer a literal key type.
	if !c.unc_is_unassigned_parameter(ctx.root, t, c.unb_find_variable(ctx.root, t, property)) {
		return none
	}
	key := c.unb_symbol_at(t, property, mut ctx)?
	key_type := c.symbol_type(key.id) or { return none }
	types := if key_type.flags & type_flag_union != 0 {
		c.members_of(key_type) or { return none }
	} else {
		[key_type]
	}
	mut key_names := []string{}
	for typ in types {
		if typ.flags & (type_flag_string_literal | type_flag_number_literal) == 0 {
			return none
		}
		value := typ.value
		key_names << if value is string { value } else { js_number_to_string(value.f64()) }
	}
	return key_names
}

// unb_declared_type_node is the ESTree node of the type of a declaration
// (`tsNodeToESTreeNodeMap.get(declaration.type)`), -1 when it has none or is in another file.
fn (mut c Checker) unb_declared_type_node(t &estree.EsTree, declaration string) int {
	if declaration == '' || c.ast_path == '' || handle_path(declaration) != c.ast.path {
		return -1
	}
	tree := c.file_ast_tree() or { return -1 }
	node := skip_type_parentheses(tree, tree.node_child(handle_index(declaration), 'type'))
	if node == 0 {
		return -1
	}
	start := c.file_offset_of_ts_byte(tree.node_token_start(node))
	end := c.file_offset_of_ts_end(tree.node_end_byte(node))
	for i, candidate in t.nodes {
		parent := candidate.parent
		if candidate.start == start && candidate.end == end
			&& !(parent >= 0 && t.nodes[parent].start == start && t.nodes[parent].end == end) {
			return i
		}
	}
	return -1
}

// unb_is_known_boolean_property is isKnownProperty of hasBooleanPropertyType: a property whose type is
// boolean, the way `expression` reads it.
fn (mut c Checker) unb_is_known_boolean_property(t &estree.EsTree, expression int, property SymbolResponse, mut ctx UnbTypeContext) !bool {
	has_fallback := t.typ(expression) == .logical_expression
	if property.is_null() || (!has_fallback && unc_is_optional_symbol(property)) {
		return false
	}
	if c.unc_has_strict_null_checks() {
		// A call can change a property without invalidating TypeScript's narrowing at the read.
		mut typ := c.symbol_type(property.id)!
		if t.typ(expression) == .await_expression {
			awaited := c.awaited_type(typ)!
			if !awaited.found {
				return false
			}
			typ = awaited.typ
		} else if has_fallback {
			typ = c.unc_non_nullable_type(typ)!
		}
		return c.unb_is_boolean_ts_type(typ)!
	}
	// Without strict null checks, only the source annotation distinguishes `boolean` from `boolean | undefined`.
	annotation := c.unb_declared_type_node(t, property.value_declaration)
	mut visited := map[int]bool{}
	return c.unb_is_boolean_type_annotation(t, annotation, mut ctx, mut visited)
}

// unb_has_boolean_property_type ports hasBooleanPropertyType: every property the member expression
// `operand` can read, for `expression` (itself, its `await` or its fallback), is boolean.
fn (mut c Checker) unb_has_boolean_property_type(t &estree.EsTree, expression int, operand int, mut ctx UnbTypeContext) !bool {
	property := t.node(operand, .property) or { return false }
	if t.typ(property) == .private_identifier {
		symbol := c.unb_symbol_at(t, property, mut ctx) or { return false }
		return c.unb_is_known_boolean_property(t, expression, symbol, mut ctx)!
	}
	key_names := c.unb_ts_property_names(t, operand, mut ctx) or { return false }
	receiver := unb_unwrap_ts(t, t.node(operand, .object) or { return false })
	// TypeScript can keep a nested receiver narrowed after a call changes it.
	if t.typ(receiver) in [.member_expression, .chain_expression] {
		return false
	}
	mut receiver_type := TypeResponse{}
	if t.typ(receiver) == .identifier {
		if symbol := c.unb_symbol_at(t, receiver, mut ctx) {
			receiver_type = c.symbol_type(symbol.id)!
		}
	}
	if receiver_type.is_null() {
		receiver_type = c.unb_type_of(t, receiver, ctx.abs_path, mut ctx.stats) or { return false }
	}
	if t.typ(expression) == .logical_expression {
		receiver_type = c.unc_non_nullable_type(receiver_type)!
	}
	receiver_type = c.apparent_of(receiver_type)!
	receiver_types := if receiver_type.flags & type_flag_union != 0 {
		c.members_of(receiver_type)!
	} else {
		[receiver_type]
	}
	// Array methods can remove or shift tuple elements without updating their declared types.
	reads_index := (t.flag(operand, .computed) or { false })
		&& key_names.any(it != '' && it.bytes().all(it.is_digit()))
	for typ in receiver_types {
		if reads_index && c.client.is_array_like_type(c.snapshot, c.project, typ.id)! {
			return false
		}
		for name in key_names {
			if !c.unb_is_known_boolean_property(t, expression, c.property(typ, name)!, mut ctx)! {
				return false
			}
		}
	}
	return true
}

// unb_has_boolean_type ports hasBooleanType. The checker can assign a boolean type even when an
// unchecked read may return `undefined`.
fn (mut c Checker) unb_has_boolean_type(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	typ := c.unb_type_of(t, node, ctx.abs_path, mut ctx.stats) or { return false }
	if !(c.unb_is_boolean_ts_type(typ) or { false }) {
		return false
	}
	return !c.unb_is_known_non_target(t, node, unb_boolean_options(), mut ctx)
}

// unb_function_of_declaration is the ESTree function of a declaration of the file with a body
// (`tsNodeToESTreeNodeMap.get(declaration)`, and its `value`), -1 for none.
fn (mut c Checker) unb_function_of_declaration(t &estree.EsTree, tree tsgo.AstTree, declaration int) int {
	body := tree.node_child(declaration, 'body')
	start := c.file_offset_of_ts_byte(tree.node_token_start(body))
	end := c.file_offset_of_ts_end(tree.node_end_byte(body))
	mut found := -1
	mut found_start := end
	for i in 0 .. t.nodes.len {
		if !unb_is_function(t, i) {
			continue
		}
		function_body := t.node(i, .body) or { continue }
		// The body of an arrow function has no parentheses in the ESTree.
		if t.nodes[function_body].start >= start && t.nodes[function_body].end <= end
			&& t.nodes[function_body].start < found_start {
			found = i
			found_start = t.nodes[function_body].start
		}
	}
	return found
}

// unb_is_boolean_call_type is what isBooleanTypeInformation asks of a call with a boolean type.
fn (mut c Checker) unb_is_boolean_call_type(t &estree.EsTree, node int, mut ctx UnbTypeContext) !bool {
	ts := t.ts_node(node) or { return true }
	declaration := c.resolved_signature(ts)!.declaration
	if declaration == '' || c.ast_path == '' || handle_path(declaration) != c.ast.path {
		return true
	}
	tree := c.file_ast_tree()!
	index := handle_index(declaration)
	if tree.node_child(index, 'body') == 0 || tree.node_child(index, 'type') != 0 {
		return true
	}
	// An inferred return type can hide an unchecked read in a local function.
	function := c.unb_function_of_declaration(t, tree, index)
	if function < 0 {
		return true
	}
	if annotation := c.unb_jsdoc_return_type(ctx.root, t, function) {
		if unb_jsdoc_boolean_state(annotation, false, false) == 'boolean' {
			return true
		}
	}
	// The resolved signature can still refer to a replaced function, including script globals written through `globalThis`.
	callee := unb_unwrap_ts(t, t.node(node, .callee) or { return false })
	if callee != function && !(c.ix_source_type() == 'module'
		&& c.unc_function_from_identifier(ctx.root, t, callee) == function) {
		return false
	}
	expression := unb_function_return_expression(t, function)
	return expression >= 0 && (unb_is_boolean_operator_expression(t, expression)
		|| c.unb_is_boolean_static_value(t, expression, mut ctx))
}

// unb_is_boolean_type_information ports isBooleanTypeInformation: the type of the expression is boolean,
// and nothing that could make it `undefined` at run time is hidden from the checker.
fn (mut c Checker) unb_is_boolean_type_information(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if !c.unb_has_boolean_type(t, node, mut ctx) {
		return false
	}
	if t.typ(node) == .call_expression {
		return c.unb_is_boolean_call_type(t, node, mut ctx) or { false }
	}
	operand := if t.typ(node) == .await_expression {
		t.node(node, .argument) or { return false }
	} else {
		node
	}
	binding := if t.typ(operand) == .logical_expression {
		unb_unwrap_chain_and_ts(t, t.node(operand, .left) or { return false })
	} else {
		operand
	}
	if t.typ(binding) == .identifier {
		v := c.unb_find_variable(ctx.root, t, binding)
		tree := c.scope_tree(ctx.root)
		if v >= 0 {
			own := tree.scopes[tree.variables[v].scope].variable_scope
			// TypeScript can retain a narrowed type across a call that writes to the binding.
			for r in tree.variables[v].references {
				reference := tree.references[r]
				if reference.write && tree.scopes[reference.from].variable_scope != own {
					return false
				}
			}
		}
		if binding == operand && !c.unc_has_strict_null_checks() {
			// Loose checker types can erase nullability from explicit annotations.
			for def in if v >= 0 { tree.variables[v].defs } else { []ScopeDefinition{} } {
				name := c.es_index_of(t, def.name) or { continue }
				mut visited := map[int]bool{}
				if (t.flag(name, .optional) or { false }) || c.unb_has_nullish_type_annotation(t,
					t.node(name, .type_annotation) or { -1 }, mut ctx, mut visited) {
					return false
				}
			}
			if annotation := c.unb_jsdoc_type_annotation(ctx.root, t, binding) {
				return unb_jsdoc_boolean_state(annotation, true, false) != 'boolean'
			}
			return true
		}
	}
	return t.typ(binding) != .member_expression
		|| c.unb_has_boolean_property_type(t, node, binding, mut ctx) or { false }
}

// unb_is_boolean_static_value ports isBooleanStaticValue. veslint only lints TypeScript, where a folded
// boolean can still have a wider type: it takes type information.
fn (mut c Checker) unb_is_boolean_static_value(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if t.typ(node) == .literal {
		return t.get(node, .value) is bool
	}
	if t.typ(node) in unb_excluded_static_boolean_types || !c.scope_setup.type_information {
		return false
	}
	result := c.unb_static_value_for_control_flow(ctx.root, t, node) or { return false }
	return result.value.kind == .boolean_ && !c.unb_has_jsdoc_type_reference(ctx.root, t, node)
		&& c.unb_has_boolean_type(t, node, mut ctx)
}

fn unb_call_signatures(t &estree.EsTree, members []int) []int {
	return members.filter(t.typ(it) == .ts_call_signature_declaration)
}

// unb_is_boolean_call_signature_members ports isBooleanCallSignatureMembers.
fn (mut c Checker) unb_is_boolean_call_signature_members(t &estree.EsTree, members []int, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	signatures := unb_call_signatures(t, members)
	if signatures.len == 0 {
		return false
	}
	for signature in signatures {
		if !c.unb_is_boolean_type_annotation(t, t.node(signature, .return_type) or { -1 }, mut
			ctx, mut visited) {
			return false
		}
	}
	return true
}

enum UnbTypeReferencePredicate {
	boolean_
	boolean_function
	function
	nullish
}

// unb_is_type_reference ports isTypeReference and its predicates (isBooleanTypeReference,
// isBooleanFunctionTypeReference, isFunctionTypeReference): the type alias or interface the
// parser binds the name of the reference to. The scope it is given upstream is only that of
// definitions that are not types, which no predicate reads.
fn (mut c Checker) unb_is_type_reference(t &estree.EsTree, node int, predicate UnbTypeReferencePredicate, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	type_name := t.node(node, .type_name) or { return false }
	if t.typ(type_name) != .identifier {
		return false
	}
	name_ts := t.ts_node(type_name) or { return false }
	tree := c.scope_tree(ctx.root)
	scope := c.unb_scope_of(ctx.root, t, node)
	mut v := -1
	for r in tree.scopes[scope].references {
		if node_key(tree.references[r].identifier) == node_key(name_ts) {
			v = tree.references[r].resolved
			break
		}
	}
	if v < 0 || visited[v] {
		return false
	}
	visited[v] = true
	mut result := false
	defs := tree.variables[v].defs
	if defs.len > 0 && defs[0].kind == .type_definition {
		if definition := c.es_index_of(t, defs[0].node) {
			typ := t.typ(definition)
			members := if typ == .ts_interface_declaration {
				t.list(t.node(definition, .body) or { -1 }, .body) or { []int{} }
			} else {
				[]int{}
			}
			annotation := t.node(definition, .type_annotation) or { -1 }
			result = match predicate {
				.boolean_ {
					typ == .ts_type_alias_declaration
						&& c.unb_is_boolean_type_annotation(t, annotation, mut ctx, mut visited)
				}
				.boolean_function {
					(typ == .ts_type_alias_declaration
						&& c.unb_is_boolean_function_type_annotation(t, annotation, mut ctx, mut visited))
						|| (typ == .ts_interface_declaration
							&& c.unb_is_boolean_call_signature_members(t, members, mut ctx, mut visited))
				}
				.function {
					(typ == .ts_type_alias_declaration
						&& c.unb_is_function_type_annotation(t, annotation, mut ctx, mut visited))
						|| (typ == .ts_interface_declaration && unb_call_signatures(t, members).len > 0)
				}
				.nullish {
					typ == .ts_type_alias_declaration
						&& c.unb_has_nullish_type_annotation(t, annotation, mut ctx, mut visited)
				}
			}
		}
	}
	visited.delete(v)
	return result
}

// unb_is_boolean_type_annotation ports isBooleanTypeAnnotation.
fn (mut c Checker) unb_is_boolean_type_annotation(t &estree.EsTree, node int, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unb_is_boolean_type_annotation(t, t.node(node, .type_annotation) or { -1 }, mut
				ctx, mut visited)
		}
		.ts_boolean_keyword {
			return true
		}
		.ts_literal_type {
			return t.get(t.node(node, .literal) or { return false }, .value) is bool
		}
		.ts_type_reference {
			return c.unb_is_type_reference(t, node, .boolean_, mut ctx, mut visited)
		}
		.ts_type_predicate {
			return !(t.flag(node, .asserts) or { false })
		}
		.ts_union_type {
			for typ in t.list(node, .types) or { []int{} } {
				if !c.unb_is_boolean_type_annotation(t, typ, mut ctx, mut visited) {
					return false
				}
			}
			return true
		}
		else {
			return false
		}
	}
}

// unb_has_nullish_type_annotation ports hasNullishTypeAnnotation: null, undefined or void is one of the
// types.
fn (mut c Checker) unb_has_nullish_type_annotation(t &estree.EsTree, node int, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unb_has_nullish_type_annotation(t, t.node(node, .type_annotation) or { -1 }, mut
				ctx, mut visited)
		}
		.ts_union_type {
			for typ in t.list(node, .types) or { []int{} } {
				if c.unb_has_nullish_type_annotation(t, typ, mut ctx, mut visited) {
					return true
				}
			}
			return false
		}
		.ts_type_reference {
			return c.unb_is_type_reference(t, node, .nullish, mut ctx, mut visited)
		}
		.ts_literal_type {
			literal := t.node(node, .literal) or { return false }
			return t.typ(literal) == .literal && t.get(literal, .value) is estree.Null
				&& t.get(literal, .regex) !is estree.RegexInfo && t.string_of(literal, .bigint) == none
		}
		else {
			return t.typ(node) in [.ts_null_keyword, .ts_undefined_keyword, .ts_void_keyword]
		}
	}
}

// unb_is_function_type_annotation ports isFunctionTypeAnnotation.
fn (mut c Checker) unb_is_function_type_annotation(t &estree.EsTree, node int, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unb_is_function_type_annotation(t, t.node(node, .type_annotation) or { -1 }, mut
				ctx, mut visited)
		}
		.ts_function_type {
			return true
		}
		.ts_type_literal {
			return unb_call_signatures(t, t.list(node, .members) or { []int{} }).len > 0
		}
		.ts_type_reference {
			return c.unb_is_type_reference(t, node, .function, mut ctx, mut visited)
		}
		.ts_union_type {
			types := (t.list(node, .types) or { []int{} }).filter(t.typ(it) !in [
				.ts_null_keyword,
				.ts_undefined_keyword,
			])
			if types.len == 0 {
				return false
			}
			for typ in types {
				if !c.unb_is_function_type_annotation(t, typ, mut ctx, mut visited) {
					return false
				}
			}
			return true
		}
		else {
			return false
		}
	}
}

// unb_is_boolean_function_type_annotation ports isBooleanFunctionTypeAnnotation.
fn (mut c Checker) unb_is_boolean_function_type_annotation(t &estree.EsTree, node int, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unb_is_boolean_function_type_annotation(t, t.node(node, .type_annotation) or {
				-1
			}, mut ctx, mut visited)
		}
		.ts_function_type {
			return c.unb_is_boolean_type_annotation(t, t.node(node, .return_type) or { -1 }, mut
				ctx, mut visited)
		}
		.ts_type_literal {
			return c.unb_is_boolean_call_signature_members(t, t.list(node, .members) or { []int{} }, mut
				ctx, mut visited)
		}
		.ts_type_reference {
			return c.unb_is_type_reference(t, node, .boolean_function, mut ctx, mut visited)
		}
		.ts_union_type {
			for typ in t.list(node, .types) or { []int{} } {
				if !c.unb_is_boolean_function_type_annotation(t, typ, mut ctx, mut visited) {
					return false
				}
			}
			return true
		}
		else {
			return false
		}
	}
}

// unb_has_boolean_return_annotation is isBooleanTypeAnnotation(node.returnType) with a new set of
// visited type references.
fn (mut c Checker) unb_has_boolean_return_annotation(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	mut type_visited := map[int]bool{}
	return c.unb_is_boolean_type_annotation(t, t.node(node, .return_type) or { -1 }, mut ctx, mut
		type_visited)
}

// unb_is_boolean_function ports isBooleanFunction.
fn (mut c Checker) unb_is_boolean_function(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !bool {
	if (t.flag(node, .async) or { false }) || (t.flag(node, .generator) or { false }) {
		return false
	}
	if annotation := c.unb_jsdoc_return_type(ctx.root, t, node) {
		return unb_jsdoc_boolean_state(annotation, false, false) == 'boolean'
	}
	if c.unb_has_boolean_return_annotation(t, node, mut ctx) {
		return true
	}
	if t.node(node, .body) == none {
		return false
	}
	return c.unb_isb_expression(t, unb_function_return_expression(t, node), depth, mut ctx, mut
		visited)!
}

// unb_is_simple_const_variable_definition ports isSimpleConstVariableDefinition, true for the
// constant of a for-in or for-of loop too, which has no initializer.
fn unb_is_simple_const_variable_definition(def ScopeDefinition) bool {
	if def.kind != .variable || def.parent_kind != 'const' {
		return false
	}
	id := def.decl_id or { return false }
	return node_key(id) == node_key(def.name)
}

// unb_has_stable_function_name_definitions ports hasStableFunctionNameDefinitions: function
// declarations of a function expression name or of a strict scope that is not the global one.
fn (mut c Checker) unb_has_stable_function_name_definitions(root C.vt_node, v int) bool {
	tree := c.scope_tree(root)
	variable := tree.variables[v]
	kind := tree.scopes[variable.scope].kind
	return (kind == .function_expression_name || (kind != .global && tree.is_strict(variable.scope)))
		&& variable.defs.all(it.kind == .function_name)
}

// unb_is_boolean_function_reference ports isBooleanFunctionReference: an identifier bound to
// functions that return booleans.
fn (mut c Checker) unb_is_boolean_function_reference(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !bool {
	if node < 0 || t.typ(node) != .identifier {
		return false
	}
	v := c.unb_find_variable(ctx.root, t, node)
	if v < 0 || visited[v] {
		return false
	}
	visited[v] = true
	tree := c.scope_tree(ctx.root)
	defs := tree.variables[v].defs
	references := tree.variables[v].references.map(tree.references[it])
	mut is_boolean := false
	if defs.len > 1 && c.unb_has_stable_function_name_definitions(ctx.root, v) {
		overloads := defs.filter(t.typ(c.es_index_of(t, it.node) or { -1 }) == .ts_declare_function)
		function_defs := if overloads.len > 0 { overloads } else { defs }
		if references.all(!it.write) {
			is_boolean = true
			for def in function_defs {
				function := c.es_index_of(t, def.node) or { -1 }
				if function < 0 || !c.unb_is_boolean_function(t, function, depth, mut ctx, mut visited)! {
					is_boolean = false
					break
				}
			}
		}
	} else if defs.len == 1 {
		def := defs[0]
		name := c.es_index_of(t, def.name) or { -1 }
		annotation_type := if name >= 0 { t.node(name, .type_annotation) or { -1 } } else { -1 }
		if annotation := c.unb_jsdoc_type_annotation(ctx.root, t, name) {
			initializer := c.unb_definition_initializer(t, def)
			value := if initializer >= 0 { unb_unwrap_ts(t, initializer) } else { -1 }
			return_type := unb_jsdoc_callable_return_type(annotation.typ)
			value_return_type := if value >= 0 { t.node(value, .return_type) or { -1 } } else { -1 }
			if !(value >= 0 && ((t.flag(value, .async) or { false })
				|| (t.flag(value, .generator) or { false })))
				&& !(def.kind == .parameter && (value_return_type >= 0
					|| unb_has_type_assertion(t, initializer)))
				&& !unb_has_write_after_initialization(tree, v) {
				is_boolean = if value_return_type >= 0 {
					c.unb_has_boolean_return_annotation(t, value, mut ctx)
				} else if rt := return_type {
					!annotation.optional && unb_jsdoc_boolean_state(UnbJsdocAnnotation{
						typ: rt
					}, false, false) == 'boolean'
				} else {
					false
				}
			}
		} else if annotation_type >= 0 {
			mut type_visited := map[int]bool{}
			is_boolean = c.unb_is_boolean_function_type_annotation(t, annotation_type, mut ctx, mut
				type_visited)
		} else {
			mut function := -1
			if c.unb_has_stable_function_name_definitions(ctx.root, v) {
				if references.all(!it.write) {
					function = c.es_index_of(t, def.node) or { -1 }
				}
			} else if def.kind == .variable && unb_is_simple_declarator(def)
				&& references.all(!it.write || it.init) {
				mut initializer := if init := def.init {
					c.es_index_of(t, init) or { -1 }
				} else {
					-1
				}
				for initializer >= 0
					&& t.typ(initializer) in [.ts_satisfies_expression, .ts_non_null_expression] {
					initializer = t.node(initializer, .expression) or { -1 }
				}
				if initializer >= 0
					&& t.typ(initializer) in [.arrow_function_expression, .function_expression] {
					function = initializer
				}
			}
			is_boolean = function >= 0 && (t.node(function, .return_type) == none
				|| c.unb_has_boolean_return_annotation(t, function, mut ctx))
				&& c.unb_is_boolean_function(t, function, depth, mut ctx, mut visited)!
		}
	}
	visited.delete(v)
	return is_boolean
}

// unb_is_boolean_identifier ports isBooleanIdentifier: a constant with a boolean value, or a binding with
// a boolean annotation or type.
fn (mut c Checker) unb_is_boolean_identifier(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !bool {
	v := c.unb_find_variable(ctx.root, t, node)
	if def := c.unb_single_definition(ctx.root, v) {
		name := c.es_index_of(t, def.name) or { -1 }
		annotation := if name >= 0 { t.node(name, .type_annotation) or { -1 } } else { -1 }
		if annotation < 0 && unb_is_simple_const_variable_definition(def) {
			if visited[v] {
				return false
			}
			// An unchecked read can return `undefined` despite the inferred type of its alias.
			visited[v] = true
			init := c.unb_initializer(t, def) or { -1 }
			is_boolean := c.unb_isb_expression(t, init, depth, mut ctx, mut visited)!
			visited.delete(v)
			return is_boolean
		}
		mut type_visited := map[int]bool{}
		if annotation >= 0 && !(t.flag(name, .optional) or { false })
			&& c.unb_is_boolean_type_annotation(t, annotation, mut ctx, mut type_visited) {
			return true
		}
	}
	return c.unb_is_boolean_type_information(t, node, mut ctx)
}

// unb_is_boolean_ts_expression ports isBooleanTypeScriptExpression: `as`, `<T>` and `satisfies`.
fn (mut c Checker) unb_is_boolean_ts_expression(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !bool {
	annotation := t.node(node, .type_annotation) or { -1 }
	mut type_visited := map[int]bool{}
	if c.unb_is_boolean_type_annotation(t, annotation, mut ctx, mut type_visited) {
		return true
	}
	if (t.typ(node) == .ts_satisfies_expression
		|| (annotation >= 0 && t.typ(annotation) in [.ts_any_keyword, .ts_unknown_keyword]))
		&& c.unb_isb_expression(t, t.node(node, .expression) or { -1 }, depth, mut ctx, mut
			visited)! {
		return true
	}
	return c.unb_is_boolean_type_information(t, node, mut ctx)
}

// unb_known_literal_expression_kind ports getKnownLiteralExpressionKind.
fn unb_known_literal_expression_kind(t &estree.EsTree, node int) string {
	if t.get(node, .value) is string {
		return 'string'
	}
	return if t.get(node, .regex) is estree.RegexInfo { 'regexp' } else { '' }
}

// unb_known_constructor_expression_kind ports getKnownConstructorExpressionKind.
fn (mut c Checker) unb_known_constructor_expression_kind(t &estree.EsTree, node int, mut ctx UnbTypeContext) string {
	callee := t.node(node, .callee) or { return '' }
	if t.typ(callee) != .identifier || !c.es_is_global_reference(ctx.root, t.ts_node(callee) or {
		return ''
	}) {
		return ''
	}
	name := t.string_of(callee, .name) or { '' }
	if name == 'Array' || name in unb_typed_arrays {
		return 'array'
	}
	return match name {
		'RegExp' { 'regexp' }
		'Map', 'WeakMap', 'URLSearchParams', 'Headers', 'FormData' { 'keyedCollection' }
		'Set' { 'set' }
		'WeakSet' { 'weakSet' }
		else { '' }
	}
}

// unb_direct_builtin_receiver ports getDirectBuiltinReceiver: the array, string, regular expression or
// `new` of a builtin class the node is, itself or through constants written before it; -1 for none. Its
// runtime syntax, since TypeScript can keep a receiver narrowed after it changes.
fn (mut c Checker) unb_direct_builtin_receiver(t &estree.EsTree, from int, mut ctx UnbTypeContext) int {
	node := unb_unwrap_ts(t, from)
	if node < 0 {
		return -1
	}
	if initializer := c.un_const_initializer(ctx.root, t, node) {
		return if t.nodes[initializer].end <= t.nodes[node].start {
			c.unb_direct_builtin_receiver(t, initializer, mut ctx)
		} else {
			-1
		}
	}
	is_builtin := match t.typ(node) {
		.array_expression, .template_literal { true }
		.literal { unb_known_literal_expression_kind(t, node) != '' }
		.new_expression { c.unb_known_constructor_expression_kind(t, node, mut ctx) != '' }
		else { false }
	}
	return if is_builtin { node } else { -1 }
}

// unb_type_checked_expression_kind ports getTypeCheckedExpressionKind: the first of the
// expressionKindCheckers whose isTarget the node is.
fn (mut c Checker) unb_type_checked_expression_kind(t &estree.EsTree, node int, mut ctx UnbTypeContext) string {
	if c.unb_is_target(t, node, unb_indexed_collection_options(), mut ctx) {
		return 'array'
	}
	if c.unb_is_target(t, node, unb_named_type_options(['Map', 'ReadonlyMap', 'WeakMap',
		'URLSearchParams', 'Headers', 'FormData']), mut ctx) {
		return 'keyedCollection'
	}
	if c.unb_is_target(t, node, unb_named_type_options(['RegExp']), mut ctx) {
		return 'regexp'
	}
	if c.unb_is_target(t, node, unb_named_type_options(['Set', 'ReadonlySet']), mut ctx) {
		return 'set'
	}
	if c.unb_is_string(t, node, mut ctx) {
		return 'string'
	}
	if c.unb_is_target(t, node, unb_named_type_options(['WeakSet']), mut ctx) {
		return 'weakSet'
	}
	return ''
}

// unb_known_identifier_expression_kind ports getKnownIdentifierExpressionKind.
fn (mut c Checker) unb_known_identifier_expression_kind(t &estree.EsTree, node int, mut ctx UnbTypeContext, mut visited map[int]bool) !string {
	kind := c.unb_type_checked_expression_kind(t, node, mut ctx)
	if kind != '' || c.unb_jsdoc_type_annotation(ctx.root, t, node) != none {
		return kind
	}
	v := c.unb_find_variable(ctx.root, t, node)
	def := c.unb_single_definition(ctx.root, v) or { return '' }
	if visited[v] || !unb_is_simple_const_variable_definition(def) {
		return ''
	}
	if visited.len >= unb_boolean_max_depth {
		return error('Maximum call stack size exceeded')
	}
	visited[v] = true
	init := c.unb_initializer(t, def) or { -1 }
	result := c.unb_known_expression_kind(t, init, mut ctx, mut visited)!
	visited.delete(v)
	return result
}

// unb_known_expression_kind ports getKnownExpressionKind: 'array', 'keyedCollection', 'regexp',
// 'set', 'string', 'weakSet' or ''.
fn (mut c Checker) unb_known_expression_kind(t &estree.EsTree, node int, mut ctx UnbTypeContext, mut visited map[int]bool) !string {
	if node < 0 {
		return ''
	}
	match t.typ(node) {
		.array_expression {
			return 'array'
		}
		.literal {
			return unb_known_literal_expression_kind(t, node)
		}
		.template_literal {
			return 'string'
		}
		.new_expression {
			kind := c.unb_known_constructor_expression_kind(t, node, mut ctx)
			return if kind != '' {
				kind
			} else {
				c.unb_type_checked_expression_kind(t, node, mut ctx)
			}
		}
		.identifier {
			return c.unb_known_identifier_expression_kind(t, node, mut ctx, mut visited)!
		}
		.ts_non_null_expression, .ts_satisfies_expression {
			return c.unb_known_expression_kind(t, t.node(node, .expression) or { -1 }, mut ctx, mut
				visited)!
		}
		else {
			return c.unb_type_checked_expression_kind(t, node, mut ctx)
		}
	}
}

// unb_is_boolean_wrapped_expression ports isBooleanWrappedExpression: (whether it decides, the
// answer).
fn (mut c Checker) unb_is_boolean_wrapped_expression(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !(bool, bool) {
	match t.typ(node) {
		.yield_expression {
			// Plain `yield` receives the argument to `.next()`, which can be omitted. `yield*` returns the delegate's completion value.
			return !(t.flag(node, .delegate) or { false }), false
		}
		.await_expression {
			return true, c.unb_isb_expression(t, t.node(node, .argument) or { -1 }, depth, mut ctx, mut
				visited)!
		}
		.ts_non_null_expression {
			return true, c.unb_isb_expression(t, t.node(node, .expression) or { -1 }, depth, mut
				ctx, mut visited)!
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { []int{} }
			return true, c.unb_isb_expression(t, if expressions.len > 0 {
				expressions.last()
			} else {
				-1
			}, depth, mut ctx, mut visited)!
		}
		.assignment_expression {
			return true, (t.string_of(node, .operator) or { '' }) == '='
				&& c.unb_isb_expression(t, t.node(node, .right) or { -1 }, depth, mut ctx, mut visited)!
		}
		else {
			return false, false
		}
	}
}

// unb_is_known_boolean_function_reference ports isKnownBooleanFunctionReference: `Boolean`, `isNaN`,
// `globalThis.isNaN`, `Array.isArray`…
fn (mut c Checker) unb_is_known_boolean_function_reference(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if un_is_type(t, node, .identifier) {
		return (t.string_of(node, .name) or { '' }) in unb_boolean_global_functions
			&& c.es_is_global_reference(ctx.root, t.ts_node(node) or { return false })
	}
	if !un_is_type(t, node, .member_expression) || (t.flag(node, .optional) or { false }) {
		return false
	}
	object := t.node(node, .object) or { return false }
	if t.typ(object) != .identifier || !c.es_is_global_reference(ctx.root, t.ts_node(object) or {
		return false
	}) {
		return false
	}
	name := t.string_of(object, .name) or { '' }
	methods := if name == 'globalThis' {
		unb_boolean_global_functions
	} else {
		unb_boolean_static_methods[name] or { return false }
	}
	return (c.unb_stable_property_name(ctx.root, t, node) or { return false }) in methods
}

// unb_is_known_boolean_instance_method_call ports isKnownBooleanInstanceMethodCall: `set.has()`,
// `string.startsWith()`, `map.delete()`…, by the callee and the receiver (-1: none).
fn (mut c Checker) unb_is_known_boolean_instance_method_call(t &estree.EsTree, callee int, receiver int, mut ctx UnbTypeContext) !bool {
	if !un_is_type(t, callee, .member_expression) || receiver < 0 {
		return false
	}
	method := c.unb_stable_property_name(ctx.root, t, callee) or { '' }
	if method == 'delete' {
		return c.unb_is_target(t, receiver, unb_mutable_keyed_collection_options(), mut ctx)
	}
	mut visited := map[int]bool{}
	methods := unb_boolean_methods_by_expression_kind[c.unb_known_expression_kind(t, receiver, mut
		ctx, mut visited)!] or { return false }
	return method in methods
}

// unb_is_known_boolean_property_read ports isKnownBooleanPropertyRead: `regexp.global`…, by the member
// expression and the receiver (-1: none).
fn (mut c Checker) unb_is_known_boolean_property_read(t &estree.EsTree, node int, receiver int, mut ctx UnbTypeContext) !bool {
	if !un_is_type(t, node, .member_expression) || (t.flag(node, .optional) or { false })
		|| receiver < 0 {
		return false
	}
	mut visited := map[int]bool{}
	properties := unb_boolean_properties_by_expression_kind[c.unb_known_expression_kind(t, receiver, mut
		ctx, mut visited)!] or { return false }
	return (c.unb_stable_property_name(ctx.root, t, node) or { return false }) in properties
}

// unb_is_builtin_boolean_call_expression ports isBuiltinBooleanCallExpression: a call of a function of
// JavaScript that returns a boolean, told by its syntax.
fn (mut c Checker) unb_is_builtin_boolean_call_expression(t &estree.EsTree, node int, mut ctx UnbTypeContext) !bool {
	callee := t.node(node, .callee) or { return false }
	return c.unb_is_known_boolean_function_reference(t, callee, mut ctx)
		|| c.unb_is_known_boolean_instance_method_call(t, callee, c.unb_direct_builtin_receiver(t,
			t.node(callee, .object) or { -1 }, mut ctx), mut ctx)!
}

// unb_is_builtin_boolean_property_read ports isBuiltinBooleanPropertyRead.
fn (mut c Checker) unb_is_builtin_boolean_property_read(t &estree.EsTree, node int, mut ctx UnbTypeContext) !bool {
	return c.unb_is_known_boolean_property_read(t, node, c.unb_direct_builtin_receiver(t,
		t.node(node, .object) or { -1 }, mut ctx), mut ctx)!
}

// unb_is_boolean_call_expression: the CallExpression of isBooleanExpressionBySyntax.
fn (mut c Checker) unb_is_boolean_call_expression(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !bool {
	callee := t.node(node, .callee) or { return false }
	return c.unb_is_known_boolean_function_reference(t, callee, mut ctx)
		|| c.unb_is_known_boolean_instance_method_call(t, callee, t.node(callee, .object) or { -1 }, mut
			ctx)! || c.unb_is_boolean_function_reference(t, callee, depth, mut ctx, mut visited)!
		|| c.unb_is_boolean_type_information(t, node, mut ctx)
}

// unb_is_boolean_expression_by_syntax ports isBooleanExpressionBySyntax: (whether it decides,
// the answer).
fn (mut c Checker) unb_is_boolean_expression_by_syntax(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !(bool, bool) {
	match t.typ(node) {
		.identifier {
			return true, c.unb_is_boolean_identifier(t, node, depth, mut ctx, mut visited)!
		}
		.unary_expression, .binary_expression {
			return true, unb_is_boolean_operator_expression(t, node)
		}
		.logical_expression {
			return true, c.unb_isb_expression(t, t.node(node, .left) or { -1 }, depth, mut ctx, mut
				visited)! && c.unb_isb_expression(t, t.node(node, .right) or { -1 }, depth, mut ctx, mut
				visited)!
		}
		.conditional_expression {
			return true, c.unb_isb_expression(t, t.node(node, .consequent) or { -1 }, depth, mut ctx, mut
				visited)! && c.unb_isb_expression(t, t.node(node, .alternate) or { -1 }, depth, mut
				ctx, mut visited)!
		}
		.ts_as_expression, .ts_type_assertion, .ts_satisfies_expression {
			return true, c.unb_is_boolean_ts_expression(t, node, depth, mut ctx, mut visited)!
		}
		.call_expression {
			return true, c.unb_is_boolean_call_expression(t, node, depth, mut ctx, mut visited)!
		}
		.member_expression {
			// `isKnownBooleanPropertyRead(node, context) || undefined`
			return if c.unb_is_known_boolean_property_read(t, node, t.node(node, .object) or { -1 }, mut
				ctx)! {
				true, true
			} else {
				false, false
			}
		}
		else {
			return c.unb_is_boolean_wrapped_expression(t, node, depth, mut ctx, mut visited)!
		}
	}
}

// unb_isb_expression ports isBooleanExpression of utils/is-boolean.js; `depth` is how many of
// them are running.
fn (mut c Checker) unb_isb_expression(t &estree.EsTree, node int, depth int, mut ctx UnbTypeContext, mut visited map[int]bool) !bool {
	if node < 0 {
		return false
	}
	if depth >= unb_boolean_max_depth {
		return error('Maximum call stack size exceeded')
	}
	// An optional chain can produce `undefined` even when wrapped in a TypeScript assertion.
	if un_is_type(t, unb_unwrap_ts(t, node), .chain_expression) {
		return c.unb_is_boolean_static_value(t, node, mut ctx)
	}
	if annotation := c.unb_jsdoc_type_annotation(ctx.root, t, node) {
		return unb_jsdoc_boolean_state(annotation, false, false) == 'boolean'
			|| c.unb_is_boolean_type_information(t, node, mut ctx)
	}
	if annotation := t.node(node, .type_annotation) {
		mut type_visited := map[int]bool{}
		if c.unb_is_boolean_type_annotation(t, annotation, mut ctx, mut type_visited) {
			return true
		}
	}
	if c.unb_is_boolean_static_value(t, node, mut ctx) {
		return true
	}
	decided, is_boolean := c.unb_is_boolean_expression_by_syntax(t, node, depth + 1, mut ctx, mut
		visited)!
	return if decided { is_boolean } else { c.unb_is_boolean_type_information(t, node, mut ctx) }
}

// unb_is_boolean ports isBoolean (isBooleanExpression, the default export of utils/is-boolean.js);
// an error where the stack would overflow upstream.
fn (mut c Checker) unb_is_boolean(t &estree.EsTree, node int, mut ctx UnbTypeContext) !bool {
	mut visited := map[int]bool{}
	return c.unb_isb_expression(t, node, 0, mut ctx, mut visited)!
}

// unb_node_tokens ports sourceCode.getTokens(node): the tokens of the node, without comments.
fn unb_node_tokens(t &estree.EsTree, tokens &SourceTokens, node int) []SourceToken {
	return tokens.inside(t.nodes[node].start, t.nodes[node].end, false)
}

// unb_is_same_tokens ports isSameTokens (utils/is-same-tokens.js): the same types and values.
fn (c &Checker) unb_is_same_tokens(left []SourceToken, right []SourceToken) bool {
	if left.len != right.len {
		return false
	}
	for i, token in left {
		if token.kind != right[i].kind || c.token_text(token) != c.token_text(right[i]) {
			return false
		}
	}
	return true
}

// unb_has_same_type_arguments ports hasSameTypeArguments (utils/type-arguments.js): the same
// explicit type arguments, token by token; none on both sides matches too.
fn (c &Checker) unb_has_same_type_arguments(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	left_arguments := t.node(left, .type_arguments) or { -1 }
	right_arguments := t.node(right, .type_arguments) or { -1 }
	if left_arguments < 0 || right_arguments < 0 {
		return left_arguments < 0 && right_arguments < 0
	}
	return c.unb_is_same_tokens(unb_node_tokens(t, tokens, left_arguments), unb_node_tokens(t,
		tokens, right_arguments))
}

// unb_conditional_child_text ports getConditionalExpressionChildText (utils/
// should-add-parentheses-to-conditional-expression-child.js): the text of the node with its
// parentheses, and the ones it needs as a branch or the test of a ternary.
fn (c &Checker) unb_conditional_child_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	text := c.un_parenthesized_text(t, tokens, node)
	if !c.un_is_parenthesized(t, tokens, node) && t.typ(node) in [
		.conditional_expression,
		.await_expression,
		.assignment_expression,
		.yield_expression,
		.sequence_expression,
		.ts_as_expression,
		.ts_type_assertion,
	] {
		return '(${text})'
	}
	return text
}

// unb_should_add_parens_to_await_argument ports shouldAddParenthesesToAwaitExpressionArgument: what
// binds looser than `await`.
fn unb_should_add_parens_to_await_argument(t &estree.EsTree, node int) bool {
	return unb_precedence(t, node) < unb_precedence_unary
}

// unb_sibling ports getSiblingNode (utils/get-sibling-node.js): the node `offset` places away in
// the first list of its parent that holds it, -1 for none. In a .svelte file each <script> is a parent
// of its own, and a statement that wraps the template's code is beside none.
fn unb_sibling(t &estree.EsTree, node int, offset int) int {
	parent := t.nodes[node].parent
	if parent < 0 {
		return -1
	}
	for key in estree.keys_of(t.typ(parent)) {
		list := t.list(parent, key) or { continue }
		index := list.index(node)
		if index >= 0 {
			next := index + offset
			return if next >= 0 && next < list.len && t.in_one_list(node, list[next]) {
				list[next]
			} else {
				-1
			}
		}
	}
	return -1
}

// unb_is_in_program: the parent of the node is the Program (`node.parent.type === 'Program'`). In a
// .svelte file it is never so: a statement of a <script> is in a SvelteScriptElement.
fn unb_is_in_program(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return parent >= 0 && t.typ(parent) == .program && t.statement_owners.len == 0
}

// unb_last_trailing_comment_on_same_line ports getLastTrailingCommentOnSameLine (utils/
// comments.js): the last comment right after the node that starts on the line where the node ends
// (`ignore_directives`: and does not disable or enable rules).
fn (c &Checker) unb_last_trailing_comment_on_same_line(t &estree.EsTree, tokens &SourceTokens, node int, ignore_directives bool) ?SourceToken {
	end_line, _ := t.line_column(t.nodes[node].end)
	comments := tokens.comments_after(t.nodes[node].end)
	for i := comments.len - 1; i >= 0; i-- {
		line, _ := t.line_column(comments[i].start)
		if line == end_line && !(ignore_directives && c.unb_is_disable_or_enable_directive(comments[i])) {
			return comments[i]
		}
	}
	return none
}

// unb_is_const_enum_reference ports isConstEnumReference (utils/is-const-enum-reference.js): with
// type information, the node references a `const enum` (through an alias).
fn (mut c Checker) unb_is_const_enum_reference(t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if !c.scope_setup.type_information || c.vue_wrap_text.snippet != unsafe { nil } {
		return false
	}
	ts := t.ts_node(node) or { return false }
	c.resolve_node_types([ts], ctx.abs_path, mut ctx.stats) or { return false }
	handle := c.nodes.handle(node_key(ts)) or { return false }
	symbols := c.client.symbols_at_locations(c.snapshot, c.project, [handle]) or { return false }
	if symbols.len != 1 || symbols[0].is_null() {
		return false
	}
	mut symbol := symbols[0]
	if symbol.flags & u32(2097152) != 0 {
		symbol = c.aliased_symbol(symbol.id) or { return false }
		if symbol.is_null() {
			return false
		}
	}
	return symbol.flags & u32(128) != 0
}

// The helpers of shared/minimal-ternary.js: isMinimalTernary,
// isTypeSafeToMinimize and getMinimalExpressionText, for branches that share a shape with one
// varying part (`call(a)` and `call(b)` are `call(test ? a : b)`).

// UnbMinimalOptions are the options of minimalTernaryOptionsSchema.
struct UnbMinimalOptions {
	check_varying_base           bool
	check_computed_member_access bool
	check_nested_ternaries       bool // only of prefer-ternary
}

// unb_minimal_options reads the options object of minimalTernaryOptionsSchema (its defaults are
// false).
fn unb_minimal_options(rule string, options []json2.Any) !UnbMinimalOptions {
	mut names_ := ['checkVaryingBase', 'checkComputedMemberAccess']
	if rule == unicorn_prefer_ternary {
		names_ << 'checkNestedTernaries'
	}
	o := option_object(rule, options, names_)!
	return UnbMinimalOptions{
		check_varying_base:           o.bool_value('checkVaryingBase')!
		check_computed_member_access: o.bool_value('checkComputedMemberAccess')!
		check_nested_ternaries:       o.bool_value('checkNestedTernaries')!
	}
}

// unb_minimal_expression_tokens ports getExpressionTokens: the tokens, without the trailing comma
// of an object.
fn unb_minimal_expression_tokens(c &Checker, t &estree.EsTree, tokens &SourceTokens, node int) []SourceToken {
	list := unb_node_tokens(t, tokens, node)
	if t.typ(node) == .object_expression && list.len >= 2 && c.token_text(list[list.len - 2]) == ',' {
		mut out := list[..list.len - 2].clone()
		out << list.last()
		return out
	}
	return list
}

// unb_is_function_or_class: isFunction or a ClassExpression.
const unb_function_or_class_types = [estree.NodeType.function_declaration, .function_expression,
	.arrow_function_expression, .class_expression]

// unb_is_same_expression ports isSameExpression (shared/minimal-ternary.js).
fn (c &Checker) unb_is_same_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	if left < 0 || right < 0 {
		return false
	}
	if left_value := unb_static_string_value(t, left) {
		right_value := unb_static_string_value(t, right) or { return false }
		return left_value == right_value
	}
	if c.src[t.nodes[left].start..t.nodes[left].end] == c.src[t.nodes[right].start..t.nodes[right].end] {
		return true
	}
	if t.typ(left) == .member_expression && t.typ(right) == .member_expression
		&& (t.flag(left, .computed) or { false }) == (t.flag(right, .computed) or { false })
		&& (t.flag(left, .optional) or { false }) == (t.flag(right, .optional) or { false })
		&& c.unb_is_same_expression(t, tokens, t.node(left, .property) or { -1 }, t.node(right,
			.property) or { -1 }) {
		return c.unb_is_same_expression(t, tokens, t.node(left, .object) or { -1 }, t.node(right,
			.object) or { -1 })
	}
	// Line breaks can change behavior inside statement bodies through automatic semicolon insertion.
	return c.unb_is_same_tokens(unb_minimal_expression_tokens(c, t, tokens, left), unb_minimal_expression_tokens(c,
		t, tokens, right)) && !unb_contains_type(t, left, unb_function_or_class_types)
		&& !unb_contains_type(t, right, unb_function_or_class_types)
}

// unb_is_safe_shared_expression ports isSafeSharedExpression.
fn unb_is_safe_shared_expression(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.identifier, .literal, .super, .this_expression]
		|| unb_static_string_value(t, node) != none
}

// unb_is_safe_shared_access ports isSafeSharedAccess: a safe expression or a chain of members of one.
fn unb_is_safe_shared_access(t &estree.EsTree, node int) bool {
	if unb_is_safe_shared_expression(t, node) {
		return true
	}
	if t.typ(node) != .member_expression {
		return false
	}
	object := t.node(node, .object) or { return false }
	property := t.node(node, .property) or { return false }
	return unb_is_safe_shared_access(t, object) && (!(t.flag(node, .computed) or { false })
		|| unb_is_safe_shared_expression(t, property))
}

// unb_minimal_property_name ports getStaticPropertyName (shared/minimal-ternary.js):
// getPropertyName of eslint-utils in the scope of the node.
fn (mut c Checker) unb_minimal_property_name(t &estree.EsTree, node int) ?string {
	return c.property_name(t.ts_node(node)?)
}

fn unb_is_different_identifier(t &estree.EsTree, left int, right int) bool {
	return t.typ(left) == .identifier && t.typ(right) == .identifier
		&& t.string_of(left, .name) or { '' } != t.string_of(right, .name) or { '' }
}

// unb_has_same_object_with_different_static_property ports
// hasSameObjectWithDifferentStaticProperty (`object.a` and `object.b`).
fn (mut c Checker) unb_has_same_object_with_different_static_property(t &estree.EsTree, tokens &SourceTokens, left int, right int, mut ctx UnbTypeContext) bool {
	if t.typ(left) != .member_expression || t.typ(right) != .member_expression
		|| unb_has_optional_chain_element(t, left) || unb_has_optional_chain_element(t, right) {
		return false
	}
	left_object := t.node(left, .object) or { return false }
	right_object := t.node(right, .object) or { return false }
	if !unb_is_safe_shared_access(t, left_object)
		|| !c.unb_is_same_expression(t, tokens, left_object, right_object)
		|| c.unb_is_const_enum_reference(t, left_object, mut ctx) {
		return false
	}
	left_name := c.unb_minimal_property_name(t, left) or { return false }
	right_name := c.unb_minimal_property_name(t, right) or { return false }
	return left_name != right_name
}

// unb_has_same_static_property_with_different_object ports
// hasSameStaticPropertyWithDifferentObject (`a.value` and `b.value`).
fn (mut c Checker) unb_has_same_static_property_with_different_object(t &estree.EsTree, tokens &SourceTokens, left int, right int, mut ctx UnbTypeContext) bool {
	if t.typ(left) != .member_expression || t.typ(right) != .member_expression
		|| unb_has_optional_chain_element(t, left) || unb_has_optional_chain_element(t, right) {
		return false
	}
	left_object := t.node(left, .object) or { return false }
	right_object := t.node(right, .object) or { return false }
	if t.typ(left_object) == .super || t.typ(right_object) == .super
		|| c.unb_is_const_enum_reference(t, left_object, mut ctx)
		|| c.unb_is_const_enum_reference(t, right_object, mut ctx) {
		return false
	}
	left_name := c.unb_minimal_property_name(t, left) or { return false }
	right_name := c.unb_minimal_property_name(t, right) or { return false }
	return left_name == right_name && !c.unb_is_same_expression(t, tokens, left_object, right_object)
}

// unb_has_minimal_callee_difference ports hasMinimalCalleeDifference: the opt-in callee changes.
fn (mut c Checker) unb_has_minimal_callee_difference(t &estree.EsTree, tokens &SourceTokens, left int, right int, o UnbMinimalOptions, mut ctx UnbTypeContext) bool {
	return (o.check_varying_base && unb_is_different_identifier(t, left, right))
		|| (o.check_computed_member_access
			&& c.unb_has_same_object_with_different_static_property(t, tokens, left, right, mut ctx))
		|| (o.check_varying_base
			&& c.unb_has_same_static_property_with_different_object(t, tokens, left, right, mut ctx))
}

// unb_minimal_different_item_index ports getMinimalDifferentItemIndex: the index of the only
// item that differs, none when several (or a ternary) differ or all are the same.
fn (c &Checker) unb_minimal_different_item_index(t &estree.EsTree, tokens &SourceTokens, left_items []int, right_items []int) ?int {
	if left_items.len != right_items.len {
		return none
	}
	mut different := -1
	for index, left_item in left_items {
		right_item := right_items[index]
		if c.unb_is_same_expression(t, tokens, left_item, right_item) {
			continue
		}
		if different >= 0 || (left_item >= 0 && t.typ(left_item) == .conditional_expression)
			|| (right_item >= 0 && t.typ(right_item) == .conditional_expression) {
			return none
		}
		different = index
	}
	return if different >= 0 { different } else { none }
}

fn (c &Checker) unb_has_same_items(t &estree.EsTree, tokens &SourceTokens, left_items []int, right_items []int) bool {
	if left_items.len != right_items.len {
		return false
	}
	for index, item in left_items {
		if !c.unb_is_same_expression(t, tokens, item, right_items[index]) {
			return false
		}
	}
	return true
}

// unb_has_one_minimal_value_difference ports hasOneMinimalValueDifference: one item differs and
// the shared ones before it are safe to evaluate before the condition.
fn (c &Checker) unb_has_one_minimal_value_difference(t &estree.EsTree, tokens &SourceTokens, left_items []int, right_items []int) bool {
	different := c.unb_minimal_different_item_index(t, tokens, left_items, right_items) or {
		return false
	}
	return left_items[..different].all(unb_is_safe_shared_access(t, it))
}

// unb_minimal_items ports getExpressionItems: the values of the properties of an object, the
// elements of an array, the arguments of a call.
fn unb_minimal_items(t &estree.EsTree, node int) []int {
	if t.typ(node) == .object_expression {
		return (t.list(node, .properties) or { []int{} }).map(t.node(it, .value) or { -1 })
	}
	if elements := t.list(node, .elements) {
		return elements
	}
	return t.list(node, .arguments) or { []int{} }
}

fn (mut c Checker) unb_is_minimal_object_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	if t.typ(left) != .object_expression || t.typ(right) != .object_expression {
		return false
	}
	left_properties := t.list(left, .properties) or { return false }
	right_properties := t.list(right, .properties) or { return false }
	if left_properties.len != right_properties.len {
		return false
	}
	mut all_properties := left_properties.clone()
	all_properties << right_properties
	for property in all_properties {
		if t.typ(property) != .property || (t.flag(property, .computed) or { false })
			|| (t.flag(property, .method) or { false })
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return false
		}
		if !(t.flag(property, .shorthand) or { false })
			&& c.unb_minimal_property_name(t, property) or { '' } == '__proto__' {
			return false
		}
	}
	for index, property in left_properties {
		left_name := c.unb_minimal_property_name(t, property)
		right_name := c.unb_minimal_property_name(t, right_properties[index])
		if left_name == none || right_name == none {
			if left_name != none || right_name != none {
				return false
			}
			continue
		}
		if (left_name or { '' }) != (right_name or { '' }) {
			return false
		}
	}
	return c.unb_has_one_minimal_value_difference(t, tokens, unb_minimal_items(t, left),
		unb_minimal_items(t, right))
}

fn (c &Checker) unb_is_minimal_array_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	if t.typ(left) != .array_expression || t.typ(right) != .array_expression {
		return false
	}
	left_elements := t.list(left, .elements) or { return false }
	right_elements := t.list(right, .elements) or { return false }
	return left_elements.all(it >= 0 && t.typ(it) != .spread_element)
		&& right_elements.all(it >= 0 && t.typ(it) != .spread_element)
		&& c.unb_has_one_minimal_value_difference(t, tokens, left_elements, right_elements)
}

fn unb_has_spread_argument(t &estree.EsTree, node int) bool {
	return (t.list(node, .arguments) or { []int{} }).any(t.typ(it) == .spread_element)
}

fn (c &Checker) unb_is_minimal_new_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	if t.typ(left) != .new_expression || t.typ(right) != .new_expression {
		return false
	}
	left_callee := t.node(left, .callee) or { return false }
	right_callee := t.node(right, .callee) or { return false }
	if t.typ(left_callee) != .identifier || t.typ(right_callee) != .identifier
		|| t.string_of(left_callee, .name) or { '' } != t.string_of(right_callee, .name) or { '' }
		|| unb_has_spread_argument(t, left) || unb_has_spread_argument(t, right) {
		return false
	}
	return c.unb_has_same_type_arguments(t, tokens, left, right)
		&& c.unb_has_one_minimal_value_difference(t, tokens, t.list(left, .arguments) or { []int{} },
			t.list(right, .arguments) or { []int{} })
}

fn (mut c Checker) unb_is_minimal_call_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int, o UnbMinimalOptions, mut ctx UnbTypeContext) bool {
	if t.typ(left) != .call_expression || t.typ(right) != .call_expression
		|| unb_has_optional_chain_element(t, left) || unb_has_optional_chain_element(t, right)
		|| unb_has_spread_argument(t, left) || unb_has_spread_argument(t, right) {
		return false
	}
	left_callee := t.node(left, .callee) or { return false }
	right_callee := t.node(right, .callee) or { return false }
	left_arguments := t.list(left, .arguments) or { []int{} }
	right_arguments := t.list(right, .arguments) or { []int{} }
	if c.unb_is_same_expression(t, tokens, left_callee, right_callee)
		&& unb_is_safe_shared_access(t, left_callee)
		&& c.unb_minimal_different_item_index(t, tokens, left_arguments, right_arguments) != none {
		return true
	}
	return c.unb_has_same_items(t, tokens, left_arguments, right_arguments)
		&& c.unb_has_minimal_callee_difference(t, tokens, left_callee, right_callee, o, mut ctx)
}

fn unb_is_private_brand_check(t &estree.EsTree, node int) bool {
	return t.string_of(node, .operator) or { '' } == 'in'
		&& t.typ(t.node(node, .left) or { return false }) == .private_identifier
}

fn (c &Checker) unb_is_minimal_binary_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	if t.typ(left) != .binary_expression || t.typ(right) != .binary_expression
		|| t.string_of(left, .operator) or { '' } != t.string_of(right, .operator) or { '' }
		|| unb_is_private_brand_check(t, left) || unb_is_private_brand_check(t, right) {
		return false
	}
	left_left := t.node(left, .left) or { return false }
	is_left_same := c.unb_is_same_expression(t, tokens, left_left, t.node(right, .left) or { -1 })
	is_right_same := c.unb_is_same_expression(t, tokens, t.node(left, .right) or { -1 },
		t.node(right, .right) or { -1 })
	if is_left_same == is_right_same {
		return false
	}
	return is_right_same || unb_is_safe_shared_access(t, left_left)
}

// unb_has_same_object_with_different_dynamic_key ports hasSameObjectWithDifferentDynamicKey
// (`object[a]` and `object[b]`).
fn (mut c Checker) unb_has_same_object_with_different_dynamic_key(t &estree.EsTree, tokens &SourceTokens, left int, right int) bool {
	if t.typ(left) != .member_expression || t.typ(right) != .member_expression
		|| !(t.flag(left, .computed) or { false }) || !(t.flag(right, .computed) or { false })
		|| unb_has_optional_chain_element(t, left) || unb_has_optional_chain_element(t, right) {
		return false
	}
	left_object := t.node(left, .object) or { return false }
	if !unb_is_safe_shared_access(t, left_object)
		|| !c.unb_is_same_expression(t, tokens, left_object, t.node(right, .object) or { -1 }) {
		return false
	}
	return c.unb_minimal_property_name(t, left) == none
		&& c.unb_minimal_property_name(t, right) == none
		&& !c.unb_is_same_expression(t, tokens, t.node(left, .property) or { -1 }, t.node(right,
			.property) or { -1 })
}

fn (mut c Checker) unb_is_minimal_member_expression(t &estree.EsTree, tokens &SourceTokens, left int, right int, o UnbMinimalOptions, mut ctx UnbTypeContext) bool {
	return c.unb_has_same_object_with_different_dynamic_key(t, tokens, left, right)
		|| (o.check_computed_member_access
			&& c.unb_has_same_object_with_different_static_property(t, tokens, left, right, mut ctx))
		|| (o.check_varying_base
			&& c.unb_has_same_static_property_with_different_object(t, tokens, left, right, mut ctx))
}

// unb_is_minimal_ternary ports isMinimalTernary: the expressions share a supported shape with one
// varying part.
fn (mut c Checker) unb_is_minimal_ternary(t &estree.EsTree, tokens &SourceTokens, consequent int, alternate int, o UnbMinimalOptions, mut ctx UnbTypeContext) bool {
	if t.typ(consequent) != t.typ(alternate) {
		return false
	}
	return c.unb_is_minimal_call_expression(t, tokens, consequent, alternate, o, mut ctx)
		|| c.unb_is_minimal_binary_expression(t, tokens, consequent, alternate)
		|| c.unb_is_minimal_member_expression(t, tokens, consequent, alternate, o, mut ctx)
		|| c.unb_is_minimal_object_expression(t, tokens, consequent, alternate)
		|| c.unb_is_minimal_array_expression(t, tokens, consequent, alternate)
		|| c.unb_is_minimal_new_expression(t, tokens, consequent, alternate)
}

// unb_is_safe_to_reorder_expression ports isSafeToReorderExpression: known forms that may move
// before the condition.
fn unb_is_safe_to_reorder_expression(t &estree.EsTree, n int) bool {
	node := unb_unwrap_ts(t, n)
	if node < 0 {
		return false
	}
	if unb_is_safe_shared_expression(t, node) {
		return true
	}
	match t.typ(node) {
		.member_expression {
			property := t.node(node, .property) or { return false }
			return unb_is_safe_to_reorder_expression(t, t.node(node, .object) or { return false })
				&& (!(t.flag(node, .computed) or { false }) || unb_is_safe_shared_expression(t, property))
		}
		.chain_expression {
			return unb_is_safe_to_reorder_expression(t, t.node(node, .expression) or { return false })
		}
		.unary_expression {
			return t.string_of(node, .operator) or { '' } in ['!', 'typeof', 'void']
				&& unb_is_safe_to_reorder_expression(t, t.node(node, .argument) or { return false })
		}
		.binary_expression {
			return t.string_of(node, .operator) or { '' } in ['===', '!==']
				&& unb_is_safe_to_reorder_expression(t, t.node(node, .left) or { return false })
				&& unb_is_safe_to_reorder_expression(t, t.node(node, .right) or { return false })
		}
		.logical_expression {
			return unb_is_safe_to_reorder_expression(t, t.node(node, .left) or { return false })
				&& unb_is_safe_to_reorder_expression(t, t.node(node, .right) or { return false })
		}
		.conditional_expression {
			return unb_is_safe_to_reorder_expression(t, t.node(node, .test) or { return false })
				&& unb_is_safe_to_reorder_expression(t, t.node(node, .consequent) or { return false })
				&& unb_is_safe_to_reorder_expression(t, t.node(node, .alternate) or { return false })
		}
		else {
			return false
		}
	}
}

fn unb_can_move_before_condition(t &estree.EsTree, node int) bool {
	return unb_is_safe_to_reorder_expression(t, node) && !unb_has_side_effect(t, node, false)
}

// unb_are_types_compatible ports areTypesCompatible: each type is assignable to the other.
fn (mut c Checker) unb_are_types_compatible(left TypeResponse, right TypeResponse) !bool {
	return c.assignable(left.id, right.id)! && c.assignable(right.id, left.id)!
}

// unb_has_compatible_expression_types ports hasCompatibleExpressionTypes; none where
// getTypeAtLocation has no type (where upstream the callback would throw).
fn (mut c Checker) unb_has_compatible_expression_types(t &estree.EsTree, left int, right int, mut ctx UnbTypeContext) ?bool {
	if left < 0 || right < 0 {
		return none
	}
	left_type := c.unb_type_of(t, left, ctx.abs_path, mut ctx.stats)?
	right_type := c.unb_type_of(t, right, ctx.abs_path, mut ctx.stats)?
	if !(c.unb_are_types_compatible(left_type, right_type) or { return none }) {
		return false
	}
	if unb_static_string_value(t, left) != none && unb_static_string_value(t, right) != none {
		return true
	}
	right_children := t.children(right)
	for index, child in t.children(left) {
		if !c.unb_has_compatible_expression_types(t, child, if index < right_children.len {
			right_children[index]
		} else {
			-1
		}, mut ctx)? {
			return false
		}
	}
	return true
}

// unb_minimal_expression_parts are the parts getTypeSafetyToMinimize compares.
fn unb_minimal_expression_parts(t &estree.EsTree, node int) []int {
	if t.typ(node) == .binary_expression {
		return [t.node(node, .left) or { -1 }, t.node(node, .right) or { -1 }]
	}
	if t.typ(node) == .member_expression {
		return [t.node(node, .object) or { -1 }]
	}
	return unb_minimal_items(t, node)
}

// unb_can_affect_call_control_flow ports canAffectCallControlFlow: the call asserts, never returns or
// narrows what uses its result.
fn (mut c Checker) unb_can_affect_call_control_flow(t &estree.EsTree, node int, signature SignatureResponse, typ TypeResponse) ?bool {
	if t.typ(node) != .call_expression || signature.id == 0 {
		return false
	}
	predicate := c.type_predicate(signature.id) or { return none }
	// AssertsThis and AssertsIdentifier.
	if (predicate.found && predicate.kind in [2, 3]) || typ.flags & type_flag_never != 0 {
		return true
	}
	parent := t.nodes[node].parent
	expression := if un_is_type(t, parent, .conditional_expression) { parent } else { node }
	return predicate.found && !unc_is_value_not_usable(t, expression)
}

// unb_is_independently_checked_rest_type ports isIndependentlyCheckedRestType: TypeScript checks each
// of the arguments of the rest parameter by itself.
fn (mut c Checker) unb_is_independently_checked_rest_type(typ TypeResponse) !bool {
	if !typ.is_tuple_type {
		return typ.intrinsic_name == 'any' || c.is_array(typ)!
	}
	flags := c.target_of(typ)!.element_flags
	mut fixed := 0
	for fixed < flags.len && flags[fixed] & element_flags_variable == 0 {
		fixed++
	}
	// ElementFlags.Rest
	return fixed == flags.len || (fixed == flags.len - 1 && flags.last() == 4)
}

// unb_can_minimize_rest_call ports canMinimizeRestCall, for two calls with the same signature.
fn (mut c Checker) unb_can_minimize_rest_call(t &estree.EsTree, consequent int, alternate int, resolved SignatureResponse, mut ctx UnbTypeContext) ?bool {
	declared := c.signature_parameters(resolved) or { return none }
	if declared.len == 0 {
		return none
	}
	for call in [consequent, alternate] {
		callee := t.node(call, .callee)?
		callee_type := c.unb_type_of(t, callee, ctx.abs_path, mut ctx.stats)?
		is_super := t.typ(callee) == .super
		visible := c.signatures_of(callee_type, if is_super || t.typ(call) == .new_expression {
			signature_kind_construct
		} else {
			signature_kind_call
		}) or { return none }
		// A combined argument may select another overload even if the original calls selected the same one.
		if visible.len != 1 {
			return false
		}
		signature := if is_super || unb_has_type_arguments(t, call) { resolved } else { visible[0] }
		parameters := c.signature_parameters(signature) or { return none }
		if parameters.len == 0 || parameters.last().value_declaration == ''
			|| parameters.last().value_declaration != declared.last().value_declaration {
			return false
		}
		rest_type := c.symbol_type(parameters.last().id) or { return none }
		if !(c.unb_is_independently_checked_rest_type(rest_type) or { return none }) {
			return false
		}
	}
	return true
}

// unb_type_safety_to_minimize ports getTypeSafetyToMinimize: whether factoring the branches
// preserves their types; none without type information (or where upstream it would throw).
fn (mut c Checker) unb_type_safety_to_minimize(t &estree.EsTree, tokens &SourceTokens, consequent int, alternate int, mut ctx UnbTypeContext) ?bool {
	if c.vue_wrap_text.snippet != unsafe { nil } {
		if !c.scope_setup.type_information {
			return none
		}
		// TypeScript has no node for an expression of a Vue template: it gives its error type for all of
		// them, which is compatible with itself, and no signature for the calls.
		return t.typ(consequent) !in [.call_expression, .new_expression]
			|| !c.unb_is_same_expression(t, tokens, t.node(consequent, .callee)?, t.node(alternate, .callee)?)
	}
	typ := c.unb_type_of(t, consequent, ctx.abs_path, mut ctx.stats)?
	alternate_parts := unb_minimal_expression_parts(t, alternate)
	for index, part in unb_minimal_expression_parts(t, consequent) {
		other := if index < alternate_parts.len { alternate_parts[index] } else { -1 }
		if c.unb_is_same_expression(t, tokens, part, other)
			&& !c.unb_has_compatible_expression_types(t, part, other, mut ctx)? {
			return false
		}
	}
	if t.typ(consequent) == .binary_expression {
		for key in [estree.Key.left, .right] {
			consequent_operand := c.unb_type_of(t, t.node(consequent, key)?, ctx.abs_path, mut
				ctx.stats)?
			alternate_operand := c.unb_type_of(t, t.node(alternate, key)?, ctx.abs_path, mut
				ctx.stats)?
			consequent_base := c.client.base_type_of_literal(c.snapshot, c.project, consequent_operand.id) or {
				return none
			}
			alternate_base := c.client.base_type_of_literal(c.snapshot, c.project, alternate_operand.id) or {
				return none
			}
			if !(c.unb_are_types_compatible(consequent_base, alternate_base) or { return none }) {
				return false
			}
		}
		return true
	}
	if t.typ(consequent) == .member_expression {
		return true
	}
	alternate_type := c.unb_type_of(t, alternate, ctx.abs_path, mut ctx.stats)?
	// Combining distinct branch types can lose discriminant correlations and generic or tuple inference.
	if !(c.unb_are_types_compatible(typ, alternate_type) or { return none }) {
		return false
	}
	if t.typ(consequent) in [.call_expression, .new_expression] {
		consequent_callee := t.node(consequent, .callee)?
		alternate_callee := t.node(alternate, .callee)?
		// hasCompatibleMemberReceivers
		if t.typ(consequent_callee) == .member_expression
			&& t.typ(alternate_callee) == .member_expression {
			left_object := t.node(consequent_callee, .object)?
			right_object := t.node(alternate_callee, .object)?
			if c.unb_is_same_expression(t, tokens, left_object, right_object)
				&& !c.unb_has_compatible_expression_types(t, left_object, right_object, mut ctx)? {
				return false
			}
		}
		consequent_node := t.ts_node(consequent)?
		alternate_node := t.ts_node(alternate)?
		consequent_signature := c.resolved_signature(consequent_node) or { return none }
		alternate_signature := c.resolved_signature(alternate_node) or { return none }
		if c.unb_can_affect_call_control_flow(t, consequent, consequent_signature, typ)?
			|| c.unb_can_affect_call_control_flow(t, alternate, alternate_signature, alternate_type)? {
			return false
		}
		if !c.unb_is_same_expression(t, tokens, consequent_callee, alternate_callee) {
			consequent_callee_type := c.unb_type_of(t, consequent_callee, ctx.abs_path, mut
				ctx.stats)?
			alternate_callee_type := c.unb_type_of(t, alternate_callee, ctx.abs_path, mut ctx.stats)?
			return c.unb_are_types_compatible(consequent_callee_type, alternate_callee_type) or {
				return none
			}
		}
		// Separate overloads or generic instantiations can accept each branch while rejecting their combined arguments.
		if consequent_signature.id == 0 || consequent_signature.declaration == ''
			|| alternate_signature.id == 0
			|| consequent_signature.declaration != alternate_signature.declaration
			|| consequent_signature.parameters.len != alternate_signature.parameters.len {
			return false
		}
		// Rest parameters checked as a group can correlate argument types that lose their relationship when combined.
		if consequent_signature.flags & signature_flag_has_rest_parameter != 0 {
			if consequent_signature.id != alternate_signature.id {
				return false
			}
			return c.unb_can_minimize_rest_call(t, consequent, alternate, consequent_signature, mut ctx)
		}
		consequent_handle := c.nodes.handle(node_key(consequent_node)) or { return none }
		alternate_handle := c.nodes.handle(node_key(alternate_node)) or { return none }
		consequent_parameters := c.signature_parameters(consequent_signature) or { return none }
		alternate_parameters := c.signature_parameters(alternate_signature) or { return none }
		if consequent_parameters.len != alternate_parameters.len {
			return none
		}
		for index, parameter in consequent_parameters {
			consequent_parameter_type := c.client.type_of_symbol_at_location(c.snapshot,
				c.project, parameter.id, consequent_handle) or { return none }
			alternate_parameter_type := c.client.type_of_symbol_at_location(c.snapshot,
				c.project, alternate_parameters[index].id, alternate_handle) or { return none }
			if !(c.unb_are_types_compatible(consequent_parameter_type, alternate_parameter_type) or {
				return none
			}) {
				return false
			}
		}
		return true
	}
	return true
}

// unb_is_syntax_safe_to_minimize ports isSyntaxSafeToMinimize: without type information, the
// shared values of an object must be literals (every file veslint lints is TypeScript).
fn (c &Checker) unb_is_syntax_safe_to_minimize(t &estree.EsTree, tokens &SourceTokens, consequent int, alternate int) bool {
	if t.typ(consequent) != .object_expression {
		return true
	}
	consequent_items := unb_minimal_items(t, consequent)
	different := c.unb_minimal_different_item_index(t, tokens, consequent_items, unb_minimal_items(t,
		alternate)) or { -1 }
	for index, item in consequent_items {
		if index != different && t.typ(item) != .literal && unb_static_string_value(t, item) == none {
			return false
		}
	}
	return true
}

// unb_is_type_safe_to_minimize ports isTypeSafeToMinimize.
fn (mut c Checker) unb_is_type_safe_to_minimize(t &estree.EsTree, tokens &SourceTokens, consequent int, alternate int, mut ctx UnbTypeContext) bool {
	if safe := c.unb_type_safety_to_minimize(t, tokens, consequent, alternate, mut ctx) {
		return safe
	}
	return c.unb_is_syntax_safe_to_minimize(t, tokens, consequent, alternate)
}

// unb_minimal_text is getText of getMinimalExpressionText: the parenthesized text, and parentheses
// for a sequence or a ternary.
fn (c &Checker) unb_minimal_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	text := c.un_parenthesized_text(t, tokens, node)
	if t.typ(node) in [.sequence_expression, .conditional_expression]
		&& !c.un_is_parenthesized(t, tokens, node) {
		return '(${text})'
	}
	return text
}

fn unb_is_literal_or_static_string(t &estree.EsTree, node int) bool {
	return t.typ(node) == .literal || unb_static_string_value(t, node) != none
}

// unb_minimal_expression_text ports getMinimalExpressionText: the minimal expression, none when
// its evaluation order or syntax would be unsafe.
fn (c &Checker) unb_minimal_expression_text(t &estree.EsTree, tokens &SourceTokens, left int, right int, condition int) ?string {
	condition_text := c.unb_conditional_child_text(t, tokens, condition)
	conditional_text := fn [c, t, tokens, condition_text] (consequent int, alternate int) string {
		return '${condition_text} ? ${c.unb_minimal_text(t, tokens, consequent)} : ${c.unb_minimal_text(t, tokens, alternate)}'
	}
	if t.typ(left) == .identifier {
		if t.string_of(left, .name) or { '' } == 'eval' || t.string_of(right, .name) or { '' } == 'eval' {
			return none
		}
		return '(${conditional_text(left, right)})'
	}
	replace := fn [c, t, left] (node int, text string) string {
		return c.vue_wrap_source(t.nodes[left].start, t.nodes[node].start) + text +
			c.vue_wrap_source(t.nodes[node].end, t.nodes[left].end)
	}
	// Literal values cannot be changed by the condition.
	can_move_before_test := fn [t, condition] (expressions []int) bool {
		return expressions.all(unb_is_literal_or_static_string(t, it))
			|| (unb_can_move_before_condition(t, condition)
				&& expressions.all(unb_can_move_before_condition(t, it)))
	}
	if t.typ(left) == .member_expression {
		left_object := t.node(left, .object)?
		right_object := t.node(right, .object)?
		if !c.unb_is_same_expression(t, tokens, left_object, right_object) {
			for member in [left, right] {
				property := t.node(member, .property)?
				if (t.flag(member, .computed) or { false }) && t.typ(property) != .literal
					&& unb_static_string_value(t, property) == none {
					return none
				}
			}
			return replace(left_object, '(${conditional_text(left_object, right_object)})')
		}
		if !can_move_before_test([left_object]) {
			return none
		}
		key_text := fn [c, t, tokens] (member int) string {
			property := t.node(member, .property) or { return '' }
			if t.flag(member, .computed) or { false } {
				return c.unb_minimal_text(t, tokens, property)
			}
			return '"${t.string_of(property, .name) or { '' }}"'
		}
		return '${c.unb_minimal_text(t, tokens, left_object)}[${condition_text} ? ${key_text(left)} : ${key_text(right)}]'
	}
	if t.typ(left) == .binary_expression {
		left_left := t.node(left, .left)?
		is_left_same := c.unb_is_same_expression(t, tokens, left_left, t.node(right, .left)?)
		if is_left_same && !can_move_before_test([left_left]) {
			return none
		}
		key := if is_left_same { estree.Key.right } else { estree.Key.left }
		left_part := t.node(left, key)?
		return replace(left_part, '(${conditional_text(left_part, t.node(right, key)?)})')
	}
	if t.typ(left) in [.call_expression, .new_expression] {
		if !c.unb_has_same_type_arguments(t, tokens, left, right) {
			return none
		}
		left_callee := t.node(left, .callee)?
		right_callee := t.node(right, .callee)?
		if !c.unb_is_same_expression(t, tokens, left_callee, right_callee) {
			callee_text := c.unb_minimal_expression_text(t, tokens, left_callee, right_callee,
				condition)?
			return replace(left_callee, callee_text)
		}
		if !can_move_before_test([left_callee]) {
			return none
		}
	}
	left_items := unb_minimal_items(t, left)
	right_items := unb_minimal_items(t, right)
	different := c.unb_minimal_different_item_index(t, tokens, left_items, right_items) or {
		left_items.len
	}
	if !can_move_before_test(left_items[..different]) {
		return none
	}
	if different >= left_items.len {
		return none
	}
	if t.typ(left) == .object_expression {
		for item in [left_items[different], right_items[different]] {
			typ := t.typ(unb_unwrap_ts(t, item))
			if int(typ) >= int(estree.NodeType.ts_abstract_accessor_property)
				|| typ in [.arrow_function_expression, .function_expression, .class_expression] {
				return none
			}
		}
	}
	text := conditional_text(left_items[different], right_items[different])
	if t.typ(left) == .object_expression {
		property := (t.list(left, .properties)?)[different]
		if t.flag(property, .shorthand) or { false } {
			key := t.node(property, .key)?
			return replace(property, '${c.src[t.nodes[key].start..t.nodes[key].end]}: ${text}')
		}
	}
	return replace(left_items[different], text)
}
