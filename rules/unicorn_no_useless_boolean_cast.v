module rules

import estree
import time

// Port of the `unicorn/no-useless-boolean-cast` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix and its suggestion. For ESLint every file here has TypeScript's node maps, so
// `needsTypeReview` of the original is true.

const unnubca_messages = {
	'no-useless-boolean-cast': '`{{cast}}` is unnecessary in `Array#{{method}}()` callbacks.'
	'remove-boolean-cast':     'Remove the boolean cast.'
}

// UnnubcaEdit is what the rule does with a cast it could remove (getCastEdit).
enum UnnubcaEdit {
	undecided
	fix
	suggest
	keep
}

// unnubca_has_nullish_type ports hasNullishOrVoidType: the cast gives a boolean for an operand that can be
// null, undefined or void, maybe through the constraint of a type parameter.
fn (mut c Checker) unnubca_has_nullish_type(ctx &UnCtx, node int) !bool {
	typ := c.un_ts_type(ctx, node) or { return false }
	for member in c.constituents(typ)! {
		for part in c.constituents(c.constrained(member)!)! {
			if part.intrinsic_name == 'void' || unc_is_nullish_type(part) {
				return true
			}
		}
	}
	return false
}

// unnubca_is_optional_chain_result ports isOptionalChainResult.
fn unnubca_is_optional_chain_result(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.chain_expression {
			return unb_has_optional_chain_element(t, node)
		}
		.logical_expression {
			return unnubca_is_optional_chain_result(t, unconditions_right(t, node))
				|| (unconditions_operator(t, node) == '&&'
					&& unnubca_is_optional_chain_result(t, unconditions_left(t, node)))
		}
		.conditional_expression {
			return unnubca_is_optional_chain_result(t, t.node(node, .consequent) or { -1 })
				|| unnubca_is_optional_chain_result(t, t.node(node, .alternate) or { -1 })
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return false }
			return unnubca_is_optional_chain_result(t, expressions.last())
		}
		else {
			return false
		}
	}
}

// unnubca_cast_argument ports getCastArgument: the operand of `!!x` or `Boolean(x)`, -1 for another node.
fn (mut c Checker) unnubca_cast_argument(ctx &UnCtx, callback int, cast int) int {
	t := ctx.t
	if cast < 0 {
		return -1
	}
	if un_is_logic_not(t, cast) {
		negation := t.node(cast, .argument) or { return -1 }
		return if un_is_logic_not(t, negation) { t.node(negation, .argument) or { -1 } } else { -1 }
	}
	// A type argument of `Boolean()` can give the operand a contextual type.
	if !c.un_is_global_boolean_call(ctx, cast) || unb_has_type_arguments(t, cast) {
		return -1
	}
	argument := (t.list(cast, .arguments) or { return -1 })[0]
	// `value => Boolean(value)` is for prefer-native-coercion-functions.
	params := t.list(callback, .params) or { []int{} }
	if params.len > 0 && t.typ(params[0]) == .identifier
		&& un_is_same_identifier(t, params[0], argument)
		&& unb_function_return_expression(t, callback) == cast {
		return -1
	}
	return argument
}

// unnubca_has_boolean_result ports hasBooleanResult.
fn (mut c Checker) unnubca_has_boolean_result(mut ctx UnCtx, argument int) !bool {
	t := ctx.t
	if !c.unb_is_boolean(t, argument, mut ctx.types)! {
		return false
	}
	typ := c.un_ts_type(ctx, argument) or {
		return t.typ(argument) in [.binary_expression, .literal, .unary_expression]
	}
	return c.assignable(typ.id, c.intrinsic('getBooleanType')!.id)!
}

// unnubca_type_checked_edit ports getTypeCheckedEdit: what the signatures the method can call the callback
// with let do.
fn (mut c Checker) unnubca_type_checked_edit(ctx &UnCtx, callback int, argument int, can_change_predicate bool) !UnnubcaEdit {
	t := ctx.t
	c.un_ts_type(ctx, t.nodes[callback].parent) or { return .undecided }
	c.un_ts_type(ctx, callback) or { return .undecided }
	contextual := c.contextual_type(t.ts_node(callback) or { return .undecided })!
	if contextual.is_null() {
		return .undecided
	}
	signatures := c.signatures_of(contextual, signature_kind_call)!
	if signatures.len == 0 {
		return .undecided
	}
	typ := c.un_ts_type(ctx, argument) or { return .undecided }
	is_boolean := typ.id == c.intrinsic('getBooleanType')!.id
	mut edit := if can_change_predicate && is_boolean { UnnubcaEdit.suggest } else { .fix }
	for signature in signatures {
		if c.type_predicate(signature.id)!.found {
			// The predicate TypeScript infers can depend on the type `boolean` itself and on what is
			// before the `return`.
			if !is_boolean || unb_function_return_expression(t, callback) < 0 {
				edit = .suggest
			}
		} else if !c.assignable(typ.id, c.return_type(signature.id)!.id)! {
			return .keep
		}
	}
	return edit
}

// unnubca_edit ports getCastEdit.
fn (mut c Checker) unnubca_edit(mut ctx UnCtx, callback int, cast int, argument int, method string) !UnnubcaEdit {
	t := ctx.t
	if c.unb_has_jsdoc_expression_type(t, ctx.tokens, callback)
		|| c.unb_has_jsdoc_expression_type(t, ctx.tokens, cast) {
		return .keep
	}
	// For TypeScript a `@returns` is a type only in a JavaScript file.
	if t.node(callback, .return_type) != none || (!c.unconditions_is_typescript_program()
		&& c.unb_jsdoc_return_type(ctx.root, t, callback) != none) {
		return if c.unnubca_has_boolean_result(mut ctx, argument)! {
			UnnubcaEdit.fix
		} else {
			.keep
		}
	}
	has_predicates := method in unc_methods_with_type_predicates
	// Without a `Boolean()`, or in a return after other statements, TypeScript can infer another
	// predicate.
	can_change_predicate := has_predicates && (t.typ(cast) == .call_expression
		|| unb_function_return_expression(t, callback) < 0)
	call := t.nodes[callback].parent
	mut edit := c.unnubca_type_checked_edit(ctx, callback, argument, can_change_predicate) or {
		UnnubcaEdit.undecided
	}
	if edit == .undecided {
		is_boolean := c.unnubca_has_boolean_result(mut ctx, argument)!
		// The `find` and `findIndex` of a typed array ask for a boolean.
		if !is_boolean && method in ['find', 'findIndex']
			&& !c.un_is_array(mut ctx, t.node(t.node(call, .callee) or { return .keep }, .object) or {
				return .keep
			}) {
			return .keep
		}
		if has_predicates && (can_change_predicate || !is_boolean) {
			edit = .suggest
		}
	}
	// With type arguments the call takes the overload of the predicate, and no other.
	if edit == .suggest && unb_has_type_arguments(t, call) {
		return .keep
	}
	return if edit == .undecided { UnnubcaEdit.fix } else { edit }
}

// unnubca_problem ports getProblem: the problem, if any, of what a callback returns.
fn (mut c Checker) unnubca_problem(mut ctx UnCtx, callback int, cast int) ![]Finding {
	t := ctx.t
	method := unc_array_predicate_method(t, callback) or { return [] }
	call := t.nodes[callback].parent
	if (t.list(call, .arguments) or { []int{} }).len > 2 || t.flag(callback, .async) or { false }
		|| t.flag(callback, .generator) or { false } {
		return []
	}
	argument := c.unnubca_cast_argument(ctx, callback, cast)
	if argument < 0
		|| c.un_is_known_non_indexed_collection(mut ctx, t.node(t.node(call, .callee) or { return [] }, .object) or {
			return []
		}) || c.unc_has_custom_method_signatures(t, call, mut ctx.types)
		|| unnubca_is_optional_chain_result(t, argument)
		|| c.unnubca_has_nullish_type(ctx, argument) or { false } {
		return []
	}
	edit := c.unnubca_edit(mut ctx, callback, cast, argument, method)!
	if edit == .keep {
		return []
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, cast)
		message_id: 'no-useless-boolean-cast'
		data:       {
			'cast':   if t.typ(cast) == .call_expression { 'Boolean()' } else { '!!' }
			'method': method
		}
	}
	mut fixes := [
		fix_replace_range(t.nodes[cast].start, t.nodes[cast].end, if t.node(callback, .body) or { -1 } == cast {
			c.unc_concise_arrow_body_text(t, ctx.tokens, argument)
		} else {
			c.un_parenthesized_text(t, ctx.tokens, argument)
		}),
	]
	fixes << c.unb_fix_space_around_keyword(t, ctx.tokens, cast)
	return [
		c.uncollections_comment_safe(ctx.tokens, if edit == .fix {
			c.unarrays2_with_fixes(finding, fixes)
		} else {
			c.unarrays2_with_suggestion(finding, 'remove-boolean-cast', {}, fixes)
		}, unb_node_range(t, cast), [c.unb_parenthesized_range(t, ctx.tokens, argument)]),
	]
}

fn (mut c Checker) lint_unicorn_no_useless_boolean_cast(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.arrow_function_expression {
				stats.checked++
				findings << c.unnubca_problem(mut ctx, node, t.node(node, .body) or { continue })!
			}
			.return_statement {
				stats.checked++
				findings << c.unnubca_problem(mut ctx, unc_enclosing_function(t, node), t.node(node,
					.argument) or { continue })!
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
