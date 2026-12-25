module rules

import estree
import time

// Port of the `unicorn/prefer-url-can-parse` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix.

const upucp_messages = {
	'prefer-url-can-parse': 'Prefer `URL.canParse()` over constructing a `URL` in a try/catch for validation.'
}

fn (mut c Checker) lint_unicorn_prefer_url_can_parse(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .try_statement {
			continue
		}
		stats.checked++
		if finding := c.upucp_problem(ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upucp_problem ports createProblem.
fn (mut c Checker) upucp_problem(ctx &UnCtx, node int) ?Finding {
	t := ctx.t
	handler := t.node(node, .handler)?
	if param := t.node(handler, .param) {
		if t.typ(param) != .identifier {
			return none
		}
	}
	if t.node(node, .finalizer) != none {
		return none
	}
	block := t.list(t.node(node, .block)?, .body)?
	catch_block := t.list(t.node(handler, .body)?, .body)?
	if block.len != 2 || catch_block.len != 1 || t.typ(block[0]) != .expression_statement {
		return none
	}
	expression := t.node(block[0], .expression)?
	if !un_is_new(t, expression, minimum_arguments: 1, maximum_arguments: 2)
		|| !c.upucp_is_url_constructor(ctx, t.node(expression, .callee)?) {
		return none
	}
	arguments := t.list(expression, .arguments)?
	for argument in arguments {
		if c.upucp_has_unsafe_node(ctx, argument, argument)
			|| un_has_side_effect(t, argument, consider_implicit_type_conversion: true) {
			return none
		}
	}
	mut replacement := 'return '
	mut is_valid := false
	if t.typ(block[1]) == .return_statement {
		is_valid = upucp_returned_boolean(t, block[1])?
		if is_valid == upucp_returned_boolean(t, catch_block[0])? {
			return none
		}
	} else {
		assignment := upucp_boolean_assignment(t, block[1])?
		other := upucp_boolean_assignment(t, catch_block[0])?
		left := t.node(assignment, .left)?
		other_left := t.node(other, .left)?
		name := t.string_of(left, .name)?
		is_valid = unc_boolean_literal(t, t.node(assignment, .right)?)?
		if name != t.string_of(other_left, .name)?
			|| c.unb_find_variable(ctx.root, t, left) != c.unb_find_variable(ctx.root, t, other_left)
			|| is_valid == unc_boolean_literal(t, t.node(other, .right)?)? {
			return none
		}
		replacement = '${name} = '
	}
	if !is_valid {
		replacement += '!'
	}
	texts := arguments.map(c.unb_call_argument_text(t, ctx.tokens, it)).join(', ')
	replacement += '${c.un_text(t, t.node(expression, .callee)?)}.canParse(${texts});'
	range := unb_node_range(t, node)
	can_fix := !c.unb_would_remove_comments(ctx.tokens, range, [], false)
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-url-can-parse'
		has_fix:    can_fix
		fix:        if can_fix {
			fix_replace_range(range.start, range.end, replacement)
		} else {
			Fix{}
		}
	}
}

// upucp_returned_boolean ports getBooleanReturnValue.
fn upucp_returned_boolean(t &estree.EsTree, statement int) ?bool {
	if t.typ(statement) != .return_statement {
		return none
	}
	return unc_boolean_literal(t, t.node(statement, .argument)?)
}

// upucp_boolean_assignment ports getBooleanAssignment: `name = true`.
fn upucp_boolean_assignment(t &estree.EsTree, statement int) ?int {
	if t.typ(statement) != .expression_statement {
		return none
	}
	expression := t.node(statement, .expression)?
	if t.typ(expression) != .assignment_expression
		|| (t.string_of(expression, .operator) or { '' }) != '='
		|| t.typ(t.node(expression, .left)?) != .identifier {
		return none
	}
	unc_boolean_literal(t, t.node(expression, .right)?)?
	return expression
}

// ---- the constructor

// upucp_is_global_or_erased ports isGlobalOrErasedIdentifier: the global, also when the file only
// declares a type or an ambient variable with its name.
fn (mut c Checker) upucp_is_global_or_erased(ctx &UnCtx, node int, name string) bool {
	t := ctx.t
	if t.typ(node) != .identifier || (t.string_of(node, .name) or { '' }) != name {
		return false
	}
	if c.unb_is_global_identifier(ctx.root, t, node) {
		return true
	}
	defs := c.unweb_definitions(ctx, node)
	return defs.len > 0 && defs.all(c.unc_is_type_only_definition(t, it)
		|| c.upucp_is_ambient(t, it))
}

// upucp_is_ambient ports isAmbientDeclaration: `declare const URL: …`.
fn (mut c Checker) upucp_is_ambient(t &estree.EsTree, def ScopeDefinition) bool {
	if def.kind != .variable {
		return false
	}
	node := c.es_index_of(t, def.node) or { return false }
	return t.nodes[node].parent >= 0 && (t.flag(t.nodes[node].parent, .declare_) or { false })
}

// upucp_is_url_constructor ports isUrlConstructor.
fn (mut c Checker) upucp_is_url_constructor(ctx &UnCtx, node int) bool {
	return ctx.t.typ(node) == .identifier && (c.upucp_is_global_or_erased(ctx, node, 'URL')
		|| c.unweb_definitions(ctx, node).any(c.unweb_is_url_import(ctx.t, it)
			&& !c.unc_is_type_only_definition(ctx.t, it)))
}

// ---- the arguments: `canParse()` still throws if the conversion to a string of one fails

// upucp_has_unsafe_node says whether the node or one inside it is an isUnsafeUrlArgumentNode.
fn (mut c Checker) upucp_has_unsafe_node(ctx &UnCtx, node int, argument int) bool {
	t := ctx.t
	if c.upucp_may_throw(ctx, node) || t.typ(node) == .tagged_template_expression
		|| (t.typ(node) == .template_literal && (t.list(node, .expressions) or { []int{} }).len > 0)
		|| ((node == argument || un_is_type(t, t.nodes[node].parent, .array_expression))
			&& c.upucp_has_unsafe_initializer(ctx, node)) {
		return true
	}
	for child in t.children(node) {
		if c.upucp_has_unsafe_node(ctx, child, argument) {
			return true
		}
	}
	return false
}

// upucp_may_throw ports hasPotentiallyThrowingCoercion.
fn (mut c Checker) upucp_may_throw(ctx &UnCtx, from int) bool {
	t := ctx.t
	mut node := unb_unwrap_chain_and_ts(t, from)
	if t.typ(node) in [.object_expression, .class_expression] {
		return true
	}
	if t.typ(node) == .call_expression {
		node = unb_unwrap_chain_and_ts(t, t.node(node, .callee) or { return false })
		if c.upucp_is_global_or_erased(ctx, node, 'Symbol') {
			return true
		}
	}
	return t.typ(node) == .member_expression && c.upucp_is_global_or_erased(ctx,
		unb_unwrap_chain_and_ts(t, t.node(node, .object) or { return false }), 'Symbol')
}

// upucp_coerced ports getCoercedValue.
fn upucp_coerced(t &estree.EsTree, from int) int {
	mut node := unb_unwrap_chain_and_ts(t, from)
	for t.typ(node) == .sequence_expression {
		expressions := t.list(node, .expressions) or { return node }
		node = unb_unwrap_chain_and_ts(t, expressions.last())
	}
	return node
}

// upucp_has_unsafe_initializer ports hasUnsafeConstInitializer.
fn (mut c Checker) upucp_has_unsafe_initializer(ctx &UnCtx, node int) bool {
	t := ctx.t
	mut visited := map[int]bool{}
	mut declarator := c.unc_const_variable_declarator(ctx.root, t, upucp_coerced(t, node))
	for declarator >= 0 {
		if visited[declarator] {
			return true
		}
		value := upucp_coerced(t, t.node(declarator, .init) or { return true })
		if t.typ(value) == .array_expression || c.upucp_may_throw(ctx, value) {
			return true
		}
		visited[declarator] = true
		declarator = c.unc_const_variable_declarator(ctx.root, t, value)
	}
	return false
}
