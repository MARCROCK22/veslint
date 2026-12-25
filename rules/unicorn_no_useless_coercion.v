module rules

import estree
import time

// Port of the `unicorn/no-useless-coercion` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix and its suggestion. For ESLint every file here has TypeScript's node maps, so
// `isTypeScript` of the original is true.

const unnuco_messages = {
	'no-useless-coercion':    '{{description}} is unnecessary because the value is already a {{type}}.'
	'remove-double-negation': 'Remove the double negation.'
}

// unnuco_selected_operand ports getStaticallySelectedOperand: the branch a static test takes, -1 for
// none.
fn (mut c Checker) unnuco_selected_operand(mut ctx UnCtx, node int) int {
	t := ctx.t
	if t.typ(node) == .conditional_expression {
		test := c.un_static_value_for_control_flow(mut ctx, t.node(node, .test) or { return -1 }) or {
			return -1
		}
		return if stv_to_boolean(test.value) {
			t.node(node, .consequent) or { -1 }
		} else {
			t.node(node, .alternate) or { -1 }
		}
	}
	if t.typ(node) != .logical_expression {
		return -1
	}
	left := unconditions_left(t, node)
	value := c.un_static_value_for_control_flow(mut ctx, left) or { return -1 }
	selects_right := match unconditions_operator(t, node) {
		'??' { value.value.kind in [.null_, .undefined_] }
		'&&' { stv_to_boolean(value.value) }
		else { !stv_to_boolean(value.value) }
	}
	return if selects_right { unconditions_right(t, node) } else { left }
}

// unnuco_can_use_binding_type ports canUseBindingType: the type of the name is not that of an unchecked
// read or of a live import.
fn (mut c Checker) unnuco_can_use_binding_type(mut ctx UnCtx, node int) bool {
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, node)
	if v < 0 {
		return true
	}
	defs := c.scope_tree(ctx.root).variables[v].defs
	if defs.len != 1 {
		return defs.len == 0
	}
	if c.unc_is_unassigned_parameter(ctx.root, t, v) {
		return true
	}
	if defs[0].kind != .variable {
		return false
	}
	declarator := c.es_index_of(t, defs[0].node) or { return false }
	parent := t.nodes[declarator].parent
	return un_is_type(t, parent, .variable_declaration) && t.flag(parent, .declare_) or { false }
}

// unnuco_has_stable_receiver ports hasStablePropertyReceiver.
fn (mut c Checker) unnuco_has_stable_receiver(mut ctx UnCtx, member int) bool {
	receiver := un_unwrap_ts_expression(ctx.t, ctx.t.node(member, .object) or { return false })
	return ctx.t.typ(receiver) == .identifier && c.unnuco_can_use_binding_type(mut ctx, receiver)
}

// unnuco_is_boolean_property_read ports isBooleanPropertyRead.
fn (mut c Checker) unnuco_is_boolean_property_read(mut ctx UnCtx, node int) !bool {
	if c.unb_is_builtin_boolean_property_read(ctx.t, node, mut ctx.types)! {
		return true
	}
	if value := c.un_static_value_for_control_flow(mut ctx, node) {
		if value.value.kind == .boolean_ {
			return true
		}
	}
	return c.unnuco_has_stable_receiver(mut ctx, node)
		&& c.unb_is_boolean_type_information(ctx.t, node, mut ctx.types)
}

// unnuco_is_awaiting_boolean ports isAwaitingBoolean.
fn (mut c Checker) unnuco_is_awaiting_boolean(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if !c.unc_has_strict_null_checks() {
		return false
	}
	argument := t.node(node, .argument) or { return false }
	if t.typ(argument) == .identifier {
		// Only direct parameters, whose values come from the caller.
		v := c.unb_find_variable(ctx.root, t, argument)
		if v < 0 || !c.unc_is_unassigned_parameter(ctx.root, t, v) {
			return false
		}
	} else if t.typ(argument) != .member_expression
		|| !c.unnuco_has_stable_receiver(mut ctx, argument) {
		return false
	}
	return c.unb_is_boolean_type_information(t, node, mut ctx.types)
}

// unnuco_is_boolean_logical ports isBooleanLogicalExpression.
fn (mut c Checker) unnuco_is_boolean_logical(mut ctx UnCtx, node int) !bool {
	t := ctx.t
	if !c.unnuco_is_boolean_operand(mut ctx, unconditions_right(t, node))! {
		return false
	}
	left := unconditions_left(t, node)
	if c.unnuco_is_boolean_operand(mut ctx, left)! {
		return true
	}
	if unconditions_operator(t, node) == '&&' || !c.unc_has_strict_null_checks() {
		return false
	}
	inner := unb_unwrap_chain_and_ts(t, left)
	stable := if t.typ(inner) == .member_expression {
		c.unnuco_has_stable_receiver(mut ctx, inner)
	} else {
		inner == left && t.typ(inner) == .identifier
			&& c.unnuco_can_use_binding_type(mut ctx, inner)
	}
	return stable && c.unb_is_boolean_type_information(t, node, mut ctx.types)
}

// unnuco_is_boolean_binding ports isBooleanBinding.
fn (mut c Checker) unnuco_is_boolean_binding(mut ctx UnCtx, node int) !bool {
	t := ctx.t
	if initializer := c.un_const_initializer(ctx.root, t, node) {
		return t.nodes[initializer].end <= t.nodes[node].start
			&& c.unnuco_is_boolean_operand(mut ctx, initializer)!
	}
	return c.unnuco_can_use_binding_type(mut ctx, node)
		&& c.unb_is_boolean(t, node, mut ctx.types)!
}

// unnuco_is_boolean_call ports isBooleanCall.
fn (mut c Checker) unnuco_is_boolean_call(mut ctx UnCtx, node int) !bool {
	t := ctx.t
	callee := t.node(node, .callee) or { return false }
	if unb_is_function(t, callee) && (t.list(callee, .params) or { []int{} }).len == 0 {
		expression := unb_function_return_expression(t, callee)
		return !(t.flag(callee, .async) or { false }) && !(t.flag(callee, .generator) or { false })
			&& expression >= 0 && c.unnuco_is_boolean_operand(mut ctx, expression)!
	}
	// The type of a call can come from a stale narrowing or hide a nullable return type.
	return if c.scope_setup.type_information {
		c.unb_is_builtin_boolean_call_expression(t, node, mut ctx.types)!
	} else {
		c.unb_is_boolean(t, node, mut ctx.types)!
	}
}

// unnuco_is_boolean_operand ports isBooleanDoubleNegationOperand.
fn (mut c Checker) unnuco_is_boolean_operand(mut ctx UnCtx, from int) !bool {
	t := ctx.t
	if from < 0 {
		return false
	}
	node := un_unwrap_ts_expression(t, from)
	// The branch a static test takes depends on the lexical bindings of a module.
	if c.ix_source_type() == 'module' {
		operand := c.unnuco_selected_operand(mut ctx, node)
		if operand >= 0 {
			return c.unnuco_is_boolean_operand(mut ctx, operand)!
		}
	}
	match t.typ(node) {
		.identifier {
			return c.unnuco_is_boolean_binding(mut ctx, node)!
		}
		.conditional_expression {
			return c.unnuco_is_boolean_operand(mut ctx, t.node(node, .consequent) or { -1 })!
				&& c.unnuco_is_boolean_operand(mut ctx, t.node(node, .alternate) or { -1 })!
		}
		.logical_expression {
			return c.unnuco_is_boolean_logical(mut ctx, node)!
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return false }
			return c.unnuco_is_boolean_operand(mut ctx, expressions.last())!
		}
		.assignment_expression {
			return unconditions_operator(t, node) == '='
				&& c.unnuco_is_boolean_operand(mut ctx, unconditions_right(t, node))!
		}
		.await_expression {
			return c.unnuco_is_boolean_operand(mut ctx, t.node(node, .argument) or { -1 })!
				|| c.unnuco_is_awaiting_boolean(mut ctx, node)
		}
		.call_expression {
			return c.unnuco_is_boolean_call(mut ctx, node)!
		}
		.member_expression {
			return c.unnuco_is_boolean_property_read(mut ctx, node)!
		}
		.literal, .unary_expression, .binary_expression, .chain_expression {
			return c.unb_is_boolean(t, node, mut ctx.types)!
		}
		else {
			return false
		}
	}
}

// unnuco_can_autofix ports canAutofixDoubleNegation: removing the `!!` changes no type that TypeScript
// infers.
fn (mut c Checker) unnuco_can_autofix(mut ctx UnCtx, node int, negation int) !bool {
	t := ctx.t
	operand := t.node(negation, .argument) or { return false }
	if negation != t.node(node, .argument) or { -1 }
		|| c.unb_has_jsdoc_expression_type(t, ctx.tokens, operand)
		|| c.unb_has_jsdoc_expression_type(t, ctx.tokens, node) {
		return false
	}
	if unb_is_boolean_operator_expression(t, operand) {
		return true
	}
	if t.typ(operand) !in [.identifier, .member_expression] {
		return false
	}
	parent := t.nodes[node].parent
	if un_is_type(t, parent, .return_statement) {
		callback := unc_enclosing_function(t, parent)
		if callback >= 0 {
			method := unc_array_predicate_method(t, callback) or { '' }
			// A bare return can change the predicate TypeScript infers for the callback.
			if method in unc_methods_with_type_predicates
				&& unb_function_return_expression(t, callback) < 0 {
				return false
			}
		}
	}
	mut is_initializer := false
	if un_is_type(t, parent, .variable_declarator) {
		id := t.node(parent, .id) or { -1 }
		is_initializer = t.typ(operand) == .identifier || (un_is_type(t, id, .identifier)
			&& t.node(id, .type_annotation) != none)
	}
	if !is_initializer && (parent < 0
		|| t.typ(parent) !in [.array_expression, .return_statement, .arrow_function_expression]) {
		return false
	}
	typ := c.un_ts_type(ctx, operand) or { return false }
	boolean_type := c.intrinsic('getBooleanType')!
	if !c.unc_has_strict_null_checks() || typ.id != boolean_type.id {
		return false
	}
	whole := c.un_ts_type(ctx, node) or { return false }
	if whole.id != boolean_type.id {
		return false
	}
	if t.typ(operand) == .member_expression {
		return true
	}
	// A narrowed name can stay `boolean` after a write through another reference.
	symbol := c.unb_symbol_at(t, operand, mut ctx.types) or { return false }
	return c.symbol_type(symbol.id)!.id == boolean_type.id
}

// unnuco_fixes is the fix that leaves only the expression, none when it would remove a comment.
fn (c &Checker) unnuco_fixes(t &estree.EsTree, tokens &SourceTokens, node int, expression int, remove_grouping bool) []Fix {
	preserved := if remove_grouping {
		unb_node_range(t, expression)
	} else {
		c.unb_parenthesized_range(t, tokens, expression)
	}
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [preserved], false) {
		return []
	}
	mut fixes := []Fix{}
	if remove_grouping {
		fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.un_text(t, expression))
	} else {
		fixes << c.unc_replace_node_with_expression(t, tokens, node, expression) or { return [] }
	}
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	return fixes
}

// unnuco_problem ports getProblem, without the fix.
fn (mut c Checker) unnuco_problem(t &estree.EsTree, node int, description string, typ string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'no-useless-coercion'
		data:       {
			'description': description
			'type':        typ
		}
	}
}

// unnuco_call is the problem, if any, of `Boolean(x)`, `String(x)`, `Number(x)`, `BigInt(x)` and
// `x.toString()`.
fn (mut c Checker) unnuco_call(mut ctx UnCtx, node int) ![]Finding {
	t := ctx.t
	callee := t.node(node, .callee) or { return [] }
	args := t.list(node, .arguments) or { return [] }
	if t.flag(node, .optional) or { false } {
		return []
	}
	if t.typ(callee) == .identifier {
		if args.len != 1 || t.typ(args[0]) == .spread_element {
			return []
		}
		name := t.string_of(callee, .name) or { '' }
		if name !in ['Boolean', 'String', 'BigInt', 'Number']
			|| !c.un_is_global_identifier(ctx, callee) {
			return []
		}
		if name == 'Boolean' {
			// `Boolean()` can prevent an inferred type predicate in a function without a return type.
			function := unc_enclosing_function(t, node)
			if function >= 0 && t.node(function, .return_type) == none {
				return []
			}
		}
		is_type := match name {
			'Boolean' { c.unb_is_boolean(t, args[0], mut ctx.types)! }
			'String' { c.un_is_string(mut ctx, args[0]) }
			'BigInt' { c.un_is_bigint(mut ctx, args[0], unb_bigint_options()) }
			else { c.un_is_number(mut ctx, args[0]) }
		}
		if !is_type {
			return []
		}
		return [
			c.unarrays2_with_fixes(c.unnuco_problem(t, node, '`${name}()`', name.to_lower()), c.unnuco_fixes(t,
				ctx.tokens, node, args[0], false)),
		]
	}
	if args.len > 0 || t.typ(callee) != .member_expression || t.flag(callee, .optional) or { false }
		|| t.flag(callee, .computed) or { false } {
		return []
	}
	property := t.node(callee, .property) or { return [] }
	object := t.node(callee, .object) or { return [] }
	if t.typ(property) != .identifier || (t.string_of(property, .name) or { '' }) != 'toString'
		|| !c.un_is_string(mut ctx, object) {
		return []
	}
	return [
		c.unarrays2_with_fixes(c.unnuco_problem(t, node, '`.toString()`', 'string'), c.unnuco_fixes(t,
			ctx.tokens, node, object, false)),
	]
}

// unnuco_double_negation is the problem, if any, of `!!x`.
fn (mut c Checker) unnuco_double_negation(mut ctx UnCtx, node int) ![]Finding {
	t := ctx.t
	negation := un_unwrap_ts_expression(t, t.node(node, .argument) or { return [] })
	if !un_is_logic_not(t, negation) {
		return []
	}
	operand := t.node(negation, .argument) or { return [] }
	if !c.unnuco_is_boolean_operand(mut ctx, operand)! {
		return []
	}
	// Parentheses around a returned value can hide a narrowing when TypeScript infers a predicate.
	remove_grouping := un_is_type(t, t.nodes[node].parent, .return_statement)
		&& unb_is_boolean_operator_expression(t, operand)
	can_autofix := c.unnuco_can_autofix(mut ctx, node, negation)! && (!remove_grouping
		|| !c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), [
			unb_node_range(t, operand),
		], false))
	problem := c.unnuco_problem(t, node, '`!!`', 'boolean')
	fixes := c.unnuco_fixes(t, ctx.tokens, node, operand, can_autofix && remove_grouping)
	return if can_autofix {
		[c.unarrays2_with_fixes(problem, fixes)]
	} else {
		[c.unarrays2_with_suggestion(problem, 'remove-double-negation', problem.data, fixes)]
	}
}

// unnuco_concatenation is the problem of `x + ''` and `'' + x`.
fn (mut c Checker) unnuco_concatenation(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	left, right := t.node(node, .left)?, t.node(node, .right)?
	value := if (un_static_string_value(t, right) or { '-' }) == '' && c.un_is_string(mut ctx, left) {
		left
	} else if (un_static_string_value(t, left) or { '-' }) == '' && c.un_is_string(mut ctx, right) {
		right
	} else {
		return none
	}
	return c.unarrays2_with_fixes(c.unnuco_problem(t, node, "Concatenation with `''`", 'string'), c.unnuco_fixes(t,
		ctx.tokens, node, value, false))
}

fn (mut c Checker) lint_unicorn_no_useless_coercion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	has_direct_eval := unc_has_direct_eval(t, t.root)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.call_expression {
				stats.checked++
				findings << c.unnuco_call(mut ctx, node)!
			}
			.unary_expression {
				operator := unconditions_operator(t, node)
				if operator == '+' {
					stats.checked++
					argument := t.node(node, .argument) or { continue }
					if c.un_is_number(mut ctx, argument) {
						findings << c.unarrays2_with_fixes(c.unnuco_problem(t, node, '`+`', 'number'), c.unnuco_fixes(t,
							tokens, node, argument, false))
					}
				} else if operator == '!' && !has_direct_eval {
					stats.checked++
					findings << c.unnuco_double_negation(mut ctx, node)!
				}
			}
			.binary_expression {
				if unconditions_operator(t, node) == '+' {
					stats.checked++
					findings << c.unnuco_concatenation(mut ctx, node) or { continue }
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
