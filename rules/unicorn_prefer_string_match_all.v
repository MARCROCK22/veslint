module rules

import estree
import regexpp
import time

// Port of the `unicorn/prefer-string-match-all` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const upsmall_messages = {
	'prefer-string-match-all': 'Prefer `String#matchAll()` over a `RegExp#exec()` loop.'
}

// upsmall_assignment ports getAssignmentExpression: the assignment of `(match = …) !== null`.
fn (c &Checker) upsmall_assignment(t &estree.EsTree, test int) int {
	if un_is_type(t, test, .binary_expression)
		&& (t.string_of(test, .operator) or { '' }) in ['!==', '!='] {
		left := t.node(test, .left) or { return -1 }
		right := t.node(test, .right) or { return -1 }
		if c.unb_is_null_literal(t, right) {
			return left
		}
		return if c.unb_is_null_literal(t, left) { right } else { -1 }
	}
	return test
}

// upsmall_previous_let ports getPreviousLetDeclaration: `let match;` right before the loop.
fn (c &Checker) upsmall_previous_let(t &estree.EsTree, node int, name string) ?int {
	parent := t.nodes[node].parent
	if t.typ(parent) !in [.program, .block_statement, .static_block, .ts_module_block] {
		return none
	}
	statements := t.list(parent, .body)?
	index := statements.index(node)
	if index < 1 {
		return none
	}
	previous := statements[index - 1]
	// The statements of two <script> elements are not one list.
	if t.typ(previous) != .variable_declaration || t.string_of(previous, .kind)? != 'let'
		|| (parent == t.root && !t.in_one_list(previous, node)) {
		return none
	}
	declarations := t.list(previous, .declarations)?
	if declarations.len != 1 || t.node(declarations[0], .init) != none {
		return none
	}
	id := t.node(declarations[0], .id)?
	return if t.typ(id) == .identifier && t.string_of(id, .name)? == name { previous } else { none }
}

// upsmall_contains ports nodeContains.
fn upsmall_contains(t &estree.EsTree, ancestor int, descendant int) bool {
	mut node := descendant
	for node >= 0 && node != ancestor {
		node = t.nodes[node].parent
	}
	return node >= 0
}

// upsmall_is_delayed ports isInsideDelayedScope: a function or a class body is between the nodes.
fn upsmall_is_delayed(t &estree.EsTree, descendant int, ancestor int) bool {
	mut node := descendant
	for node >= 0 && node != ancestor {
		if unb_is_function(t, node) || t.typ(node) == .class_body {
			return true
		}
		node = t.nodes[node].parent
	}
	return false
}

// upsmall_is_global_regexp ports isGlobalRegExpDefinition: the variable is a RegExp with the `g` flag
// that takes one character or more.
fn (mut c Checker) upsmall_is_global_regexp(ctx &UnCtx, def ScopeDefinition) bool {
	t := ctx.t
	if def.kind != .variable || def.parent_kind == 'var' {
		return false
	}
	init := c.es_index_of(t, def.init or { return false }) or { return false }
	if !un_is_regex_literal(t, init) && !un_is_new(t, init, names: ['RegExp']) {
		return false
	}
	value := c.unb_static_regexp(ctx.root, t, init) or { return false }
	if !value.flags.contains('g') {
		return false
	}
	tree := upsra_parse(estree.RegexInfo{
		pattern: regexpp.utf16_to_wtf8(value.source)
		flags:   value.flags
	}) or { return false }
	return !upsra_can_match_empty(&tree, tree.root, true)
}

// upsmall_reference_nodes are the identifiers of the references of the variable.
fn (mut c Checker) upsmall_reference_nodes(ctx &UnCtx, v int, skip_init bool, only_writes bool) []int {
	tree := c.scope_tree(ctx.root)
	mut nodes := []int{}
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if (skip_init && reference.init) || (only_writes && !reference.write) {
			continue
		}
		nodes << c.un_reference_node(ctx.t, reference.identifier) or { continue }
	}
	return nodes
}

fn (mut c Checker) upsmall_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	test := t.node(node, .test)?
	assignment := c.upsmall_assignment(t, test)
	if !un_is_type(t, assignment, .assignment_expression) || t.string_of(assignment, .operator)? != '=' {
		return none
	}
	match_node := t.node(assignment, .left)?
	call := t.node(assignment, .right)?
	if t.typ(match_node) != .identifier || !un_is_method_call(t, call,
		methods:          ['exec']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	) {
		return none
	}
	regexp_node := t.node(t.node(call, .callee)?, .object)?
	string_node := un_argument_at(t, call, 0)
	name := t.string_of(match_node, .name)?
	previous := c.upsmall_previous_let(t, node, name)?
	regexp_variable := c.un_find_variable(ctx, regexp_node)
	regexp_def := c.un_only_definition(ctx, regexp_variable)?
	if !c.upsmall_is_global_regexp(ctx, regexp_def) {
		return none
	}
	// isStaticConstStringIdentifier
	string_def := c.un_only_definition(ctx, c.un_find_variable(ctx, string_node))?
	if string_def.kind != .variable || string_def.parent_kind != 'const' {
		return none
	}
	text_value := c.un_static_value_if_no_side_effects(mut ctx, string_node)?
	if text_value.value.kind != .string_ {
		return none
	}
	// isRegExpVariableDeclaredInLoopScope
	parent := t.nodes[node].parent
	mut declaration := c.es_index_of(t, regexp_def.node)?
	for declaration >= 0 && t.typ(declaration) != .variable_declaration {
		declaration = t.nodes[declaration].parent
	}
	if declaration < 0 || t.nodes[declaration].parent != parent
		|| (parent == t.root && !t.in_one_list(declaration, node)) {
		return none
	}
	if !c.upsmall_reference_nodes(ctx, regexp_variable, true, false).all(upsmall_contains(t,
		test, it)) {
		return none
	}
	body := t.node(node, .body)?
	match_variable := c.un_find_variable(ctx, match_node)
	if match_variable < 0 {
		return none
	}
	references := c.upsmall_reference_nodes(ctx, match_variable, false, false)
	if references.any(!upsmall_contains(t, node, it))
		|| c.upsmall_reference_nodes(ctx, match_variable, false, true).any(upsmall_contains(t, body, it))
		|| references.any(upsmall_contains(t, body, it) && upsmall_is_delayed(t, it, body)) {
		return none
	}
	mut closing := tokens.before(t.nodes[body].start, false)?
	for !c.token_is(closing, ')') {
		closing = tokens.before(closing.start, false)?
	}
	start := t.nodes[node].start
	declaration_start := t.nodes[previous].start
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-string-match-all'
	}
	if c.unb_would_remove_comments(tokens, UnbRange{declaration_start, closing.end}, [],
		false) {
		return finding
	}
	string_text := c.un_text(t, string_node)
	regexp_text := c.un_text(t, regexp_node)
	return c.unarrays2_with_fixes(finding, [
		fix_remove_range(declaration_start, start),
		fix_replace_range(start, closing.end, 'for (const ${name} of ${string_text}.matchAll(${regexp_text}))'),
	])
}

fn (mut c Checker) lint_unicorn_prefer_string_match_all(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .while_statement {
			continue
		}
		stats.checked++
		if finding := c.upsmall_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
