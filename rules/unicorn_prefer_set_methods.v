module rules

import estree
import time

// Port of the `unicorn/prefer-set-methods` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fixes and suggestions.

const upsetmeth_messages = {
	'prefer-set-methods/union':                   'Use `Set#union()` instead of spreading Sets into a new Set.'
	'prefer-set-methods/intersection':            'Use `Set#intersection()` instead of filtering by `Set#has()`.'
	'prefer-set-methods/intersection-suggestion': 'Use `Set#intersection()`.'
	'prefer-set-methods/difference':              'Use `Set#difference()` instead of filtering by `Set#has()`.'
	'prefer-set-methods/difference-suggestion':   'Use `Set#difference()`.'
	'prefer-set-methods/is-subset-of':            'Use `Set#isSubsetOf()` to check whether a Set is a subset of another Set.'
	'prefer-set-methods/is-disjoint-from':        'Use `Set#isDisjointFrom()` to check whether Sets have any elements in common.'
}

fn (mut c Checker) lint_unicorn_prefer_set_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		f := match t.typ(node) {
			.new_expression { c.upsetmeth_new(mut ctx, node) }
			.call_expression { c.upsetmeth_call(mut ctx, node) }
			.binary_expression { c.upsetmeth_size_comparison(mut ctx, node) }
			else { continue }
		}
		stats.checked++
		if finding := f {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upsetmeth_text ports addSemicolonIfNeeded.
fn (c &Checker) upsetmeth_text(ctx &UnCtx, node int, text string) string {
	return if unc_is_first_token_of_expression_statement(ctx.t, node)
		&& c.unb_needs_semicolon(ctx.t, ctx.tokens, ctx.tokens.before(ctx.t.nodes[node].start, false), text) {
		';${text}'
	} else {
		text
	}
}

// upsetmeth_new is the listener of NewExpression: a union, and `new Set([...a].filter(…))`.
fn (mut c Checker) upsetmeth_new(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_new(t, node, names: ['Set'], arguments_length: 1)
		|| !c.un_is_global_identifier(ctx, t.node(node, .callee)?) {
		return none
	}
	argument := un_argument_at(t, node, 0)
	if c.upsetmeth_is_spread_array(mut ctx, argument) {
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-set-methods/union'
		}
		// The type argument of the constructor can be wider than the union of the operands.
		if !unb_has_type_arguments(t, node) {
			text := c.upsetmeth_text(ctx, node, c.upsetmeth_union(ctx, argument))
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
			}
		}
		return c.uncollections_comment_safe(ctx.tokens, finding, unb_node_range(t, node), [])
	}
	return c.upsetmeth_operation_problem(mut ctx, unb_unwrap_ts(t, argument), node)
}

// upsetmeth_is_spread_array ports isSetSpreadArray: `[...set, ...set]`, whose operands can be read in
// another order.
fn (mut c Checker) upsetmeth_is_spread_array(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if t.typ(node) != .array_expression {
		return false
	}
	elements := t.list(node, .elements) or { return false }
	if elements.len < 2 {
		return false
	}
	for element in elements {
		set := c.upsetmeth_set_of_spread(mut ctx, element)
		if set < 0 {
			return false
		}
		// isSafeUnionOperand
		empty_set := un_is_new(t, set, names: ['Set'], arguments_length: 0)
			&& c.un_is_global_identifier(ctx, t.node(set, .callee) or { -1 })
		if !empty_set && unb_has_side_effect(t, set, true) {
			return false
		}
	}
	return true
}

// upsetmeth_set_of_spread is the argument of the element when isSetSpreadElement holds, -1 otherwise.
fn (mut c Checker) upsetmeth_set_of_spread(mut ctx UnCtx, element int) int {
	if !un_is_type(ctx.t, element, .spread_element) {
		return -1
	}
	argument := ctx.t.node(element, .argument) or { return -1 }
	return if c.uncollections_is_builtin_set(mut ctx, argument) { argument } else { -1 }
}

// upsetmeth_union ports getUnionReplacement.
fn (mut c Checker) upsetmeth_union(ctx &UnCtx, array int) string {
	t := ctx.t
	tokens := ctx.tokens
	parent := t.nodes[array].parent
	mut text := ''
	for i, element in t.list(array, .elements) or { []int{} } {
		argument := t.node(element, .argument) or { continue }
		if i == 0 {
			text = c.unb_member_object_text(t, tokens, argument, parent)
		} else {
			text += '.union(${c.un_parenthesized_text(t, tokens, argument)})'
		}
	}
	return if c.unb_is_in_unparenthesized_new_callee(t, tokens, parent) { '(${text})' } else { text }
}

// upsetmeth_spread_set ports getSingleSpreadSetArgument: `set` of `[...set]`, -1 for none.
fn (mut c Checker) upsetmeth_spread_set(mut ctx UnCtx, node int) int {
	t := ctx.t
	if node < 0 || t.typ(node) != .array_expression {
		return -1
	}
	elements := t.list(node, .elements) or { return -1 }
	return if elements.len == 1 { c.upsetmeth_set_of_spread(mut ctx, elements[0]) } else { -1 }
}

// UpsetmethOperation is what getSetOperation gives.
struct UpsetmethOperation {
	method    string
	other_set int
}

// upsetmeth_callback_operation is isSetCallback and getSetOperation of its body: `x => other.has(x)` and
// `x => !other.has(x)`.
fn (mut c Checker) upsetmeth_callback_operation(mut ctx UnCtx, callback int) ?UpsetmethOperation {
	t := ctx.t
	if t.typ(callback) != .arrow_function_expression || (t.flag(callback, .async) or { false }) {
		return none
	}
	params := t.list(callback, .params)?
	if params.len != 1 || t.typ(params[0]) != .identifier {
		return none
	}
	variables := c.es_declared_variables(ctx.root, t.ts_node(callback)?)
	if variables.len == 0 || c.scope_tree(ctx.root).variables[variables[0]].references.len != 1 {
		return none
	}
	body := t.node(callback, .body)?
	if set := c.upsetmeth_has_call_object(mut ctx, body, params[0]) {
		return UpsetmethOperation{'intersection', set}
	}
	if t.typ(body) != .unary_expression || (t.string_of(body, .operator) or { '' }) != '!' {
		return none
	}
	set := c.upsetmeth_has_call_object(mut ctx, t.node(body, .argument)?, params[0])?
	return UpsetmethOperation{'difference', set}
}

// upsetmeth_has_call_object ports getSetHasCallObject: `other` of `other.has(x)`.
fn (mut c Checker) upsetmeth_has_call_object(mut ctx UnCtx, node int, parameter int) ?int {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['has']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	object := t.node(t.node(node, .callee)?, .object)?
	if !c.unb_is_same_reference(t, un_argument_at(t, node, 0), parameter)
		|| c.unb_is_same_reference(t, object, parameter)
		|| !c.uncollections_is_builtin_set(mut ctx, object) || unb_has_side_effect(t, object, true) {
		return none
	}
	return object
}

// upsetmeth_operation_problem ports getSetOperationProblem: `[...a].filter(x => b.has(x))`.
fn (mut c Checker) upsetmeth_operation_problem(mut ctx UnCtx, node int, replaced int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	// isMemberObjectAfterTransparentWrappers
	outer := unb_outermost_ts(t, node)
	parent := t.nodes[outer].parent
	if (un_is_type(t, parent, .member_expression) && t.node(parent, .object) or { -1 } == outer)
		|| (node == replaced && unb_is_ts_wrapper(t, t.nodes[node].parent)) {
		return none
	}
	if !un_is_method_call(t, node,
		methods:          ['filter']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	set := c.upsetmeth_spread_set(mut ctx, t.node(t.node(node, .callee)?, .object)?)
	if set < 0 {
		return none
	}
	operation := c.upsetmeth_callback_operation(mut ctx, un_argument_at(t, node, 0))?
	mut text := '${c.unb_member_object_text(t, tokens, set, replaced)}.${operation.method}(${c.un_parenthesized_text(t,
		tokens, operation.other_set)})'
	if c.unb_is_in_unparenthesized_new_callee(t, tokens, replaced) {
		text = '(${text})'
	}
	mut fixes := [
		fix_replace_range(t.nodes[replaced].start, t.nodes[replaced].end, c.upsetmeth_text(ctx,
			replaced, text)),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, replaced)
	finding := c.uncollections_suggest(Finding{
		stmt:       c.es_tree_position(t, replaced)
		message_id: 'prefer-set-methods/${operation.method}'
	}, 'prefer-set-methods/${operation.method}-suggestion', map[string]string{}, fixes)
	return c.uncollections_comment_safe(tokens, finding, unb_node_range(t, replaced), [])
}

// upsetmeth_predicate_problem ports getSetPredicateProblem.
fn (mut c Checker) upsetmeth_predicate_problem(ctx &UnCtx, node int, set int, other_set int, method string, negated bool) Finding {
	t := ctx.t
	tokens := ctx.tokens
	mut text := '${c.unb_member_object_text(t, tokens, set, if negated { set } else { node })}.${method}(${c.un_parenthesized_text(t,
		tokens, other_set)})'
	if negated {
		text = '!${text}'
		if c.unb_should_add_parens_to_unary_replacement(t, tokens, node) {
			text = '(${text})'
		}
	}
	mut fixes := [
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.upsetmeth_text(ctx, node, text)),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	finding := c.uncollections_add_fix(Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: if method == 'isSubsetOf' {
			'prefer-set-methods/is-subset-of'
		} else {
			'prefer-set-methods/is-disjoint-from'
		}
	}, fixes)
	return c.uncollections_comment_safe(tokens, finding, unb_node_range(t, node), [])
}

// upsetmeth_call is the listener of CallExpression: `[...a].every(x => b.has(x))` and a filter.
fn (mut c Checker) upsetmeth_call(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if finding := c.upsetmeth_array_predicate(mut ctx, node) {
		return finding
	}
	// isCallOrNewExpressionPartAfterTransparentWrappers
	outer := unb_outermost_ts(t, node)
	parent := t.nodes[outer].parent
	if parent >= 0 && t.typ(parent) in [.call_expression, .new_expression]
		&& (t.node(parent, .callee) or { -1 } == outer
		|| outer in (t.list(parent, .arguments) or { []int{} })) {
		return none
	}
	return c.upsetmeth_operation_problem(mut ctx, node, node)
}

// upsetmeth_array_predicate ports getArrayPredicateProblem.
fn (mut c Checker) upsetmeth_array_predicate(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['every', 'some']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	callee := t.node(node, .callee)?
	set := c.upsetmeth_spread_set(mut ctx, t.node(callee, .object)?)
	if set < 0 {
		return none
	}
	operation := c.upsetmeth_callback_operation(mut ctx, un_argument_at(t, node, 0))?
	is_some := t.string_of(t.node(callee, .property)?, .name)? == 'some'
	// predicateMethodsByArrayMethod
	method := if is_some == (operation.method == 'intersection') {
		'isDisjointFrom'
	} else {
		'isSubsetOf'
	}
	return c.upsetmeth_predicate_problem(ctx, node, set, operation.other_set, method, is_some)
}

// upsetmeth_size_comparison ports getSetSizeComparisonProblem: `a.intersection(b).size === 0`.
fn (mut c Checker) upsetmeth_size_comparison(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	operator := t.string_of(node, .operator)?
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	if !(operator in ['===', '!=='] || (operator == '>' && unb_is_number_literal_of(t, right, 0))
		|| (operator == '<' && unb_is_number_literal_of(t, left, 0))) {
		return none
	}
	on_right := unb_is_number_literal_of(t, right, 0)
	size := if on_right { left } else { right }
	zero := if on_right { right } else { left }
	if !unb_is_number_literal_of(t, zero, 0)
		|| !un_is_member(t, size, properties: ['size'], optional: false) {
		return none
	}
	call := t.node(size, .object)?
	if !un_is_method_call(t, call,
		methods:          ['intersection', 'difference']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	callee := t.node(call, .callee)?
	set := t.node(callee, .object)?
	other_set := un_argument_at(t, call, 0)
	if !c.uncollections_is_builtin_set(mut ctx, set)
		|| !c.uncollections_is_builtin_set(mut ctx, other_set) {
		return none
	}
	method := if t.string_of(t.node(callee, .property)?, .name)? == 'intersection' {
		'isDisjointFrom'
	} else {
		'isSubsetOf'
	}
	return c.upsetmeth_predicate_problem(ctx, node, set, other_set, method, operator != '===')
}
