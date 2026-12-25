module rules

import time

// Port of the `unicorn/prefer-iterator-helpers` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const upiterhelp_messages = {
	'prefer-iterator-helpers':                  'Prefer `Iterator#{{method}}()` over materializing an array.'
	'prefer-iterator-helpers/suggestion':       'Use `Iterator#{{method}}()`.'
	'prefer-iterator-helpers/slice':            'Prefer `{{replacement}}` before materializing the iterator instead of slicing the array.'
	'prefer-iterator-helpers/slice-suggestion': 'Use `{{replacement}}.toArray()`.'
}

fn (mut c Checker) lint_unicorn_prefer_iterator_helpers(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if finding := c.upiterhelp_slice_problem(mut ctx, node) {
			findings << finding
		} else if finding := c.upiterhelp_terminal_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upiterhelp_can_observe_array_argument ports canObserveArrayArgument: the callback can read the array,
// which an iterator does not pass.
fn (mut c Checker) upiterhelp_can_observe_array_argument(ctx &UnCtx, from int, array_parameter_index int) bool {
	t := ctx.t
	mut callback := unuita_unwrap(t, from)
	if t.typ(callback) == .identifier {
		// Overload signatures can require arguments that the implementation does not declare.
		if c.un_only_definition(ctx, c.un_find_variable(ctx, callback)) == none {
			return true
		}
		callback = c.unc_function_from_identifier(ctx.root, t, callback)
	}
	if callback < 0 || !unb_is_function(t, callback) {
		return true
	}
	params := t.list(callback, .params) or { []int{} }
	if params.len > array_parameter_index
		|| (params.len > 0 && t.typ(params.last()) == .rest_element) {
		return true
	}
	return t.typ(callback) != .arrow_function_expression
		&& unb_node_tokens(t, ctx.tokens, callback).any(it.kind == .identifier
			&& c.token_text(it) == 'arguments')
}

// upiterhelp_temporary_array ports getIteratorFromTemporaryArray: the iterator of `[...iterator]` or of
// `Array.from(iterator)`, -1 for none.
fn (mut c Checker) upiterhelp_temporary_array(mut ctx UnCtx, node int) int {
	t := ctx.t
	mut iterator := -1
	if t.typ(node) == .array_expression {
		elements := t.list(node, .elements) or { return -1 }
		if elements.len != 1 || !un_is_type(t, elements[0], .spread_element) {
			return -1
		}
		iterator = t.node(elements[0], .argument) or { return -1 }
	} else if !unb_has_type_arguments(t, node) && un_is_method_call(t, node,
		objects:          ['Array']
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	) {
		iterator = un_argument_at(t, node, 0)
	} else {
		return -1
	}
	mut visited := map[int]bool{}
	return if c.unuita_is_iterator_expression(mut ctx, iterator, mut visited) {
		iterator
	} else {
		-1
	}
}

// upiterhelp_to_array_receiver ports getIteratorFromToArray, -1 for none.
fn (c &Checker) upiterhelp_to_array_receiver(ctx &UnCtx, node int) int {
	t := ctx.t
	if t.typ(node) != .call_expression || unb_has_type_arguments(t, node)
		|| !un_is_method_call(t, node,
			methods:          ['toArray']
			arguments_length: 0
			optional_call:    false
			optional_member:  false
			computed:         false
		) || c.un_has_unparenthesized_optional_chain_element(t, ctx.tokens, node) {
		return -1
	}
	return t.node(t.node(node, .callee) or { return -1 }, .object) or { -1 }
}

// upiterhelp_iterator_text ports getIteratorText: the array ends an optional chain and allows what
// cannot start a statement.
fn (c &Checker) upiterhelp_iterator_text(ctx &UnCtx, iterator int) string {
	t := ctx.t
	text := c.un_parenthesized_text(t, ctx.tokens, iterator)
	if c.un_is_parenthesized(t, ctx.tokens, iterator) {
		return text
	}
	inside := unb_node_tokens(t, ctx.tokens, iterator)
	first := if inside.len > 0 { c.token_text(inside[0]) } else { '' }
	return if t.typ(iterator) == .chain_expression
		|| first in ['{', '<', 'function', 'class', 'async']
		|| c.unb_member_object_needs_parens(t, ctx.tokens, iterator, iterator) {
		'(${text})'
	} else {
		text
	}
}

// upiterhelp_suggest ports getSuggestion: the finding with the suggestion, or without it when a comment
// would go.
fn (c &Checker) upiterhelp_suggest(ctx &UnCtx, finding Finding, node int, iterator int, suffix string, message_id string) Finding {
	t := ctx.t
	tokens := ctx.tokens
	range := unb_node_range(t, node)
	if c.unb_would_remove_comments(tokens, range, [
		c.unb_parenthesized_range(t, tokens, iterator),
	], false) {
		return finding
	}
	mut text := c.upiterhelp_iterator_text(ctx, iterator) + suffix
	if c.unb_needs_semicolon(t, tokens, tokens.before(range.start, false), text) {
		text = ';${text}'
	}
	mut fixes := [fix_replace_range(range.start, range.end, text)]
	fixes << c.un_fix_space_around_keyword(t, tokens, node)
	return c.uncollections_suggest(finding, message_id, finding.data, fixes)
}

// upiterhelp_terminal_problem ports getTerminalMethodProblem: `[...iterator].find(callback)`.
fn (mut c Checker) upiterhelp_terminal_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !(un_is_method_call(t, node,
		methods:          ['every', 'find', 'forEach', 'some']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	) || un_is_method_call(t, node,
		methods:           ['reduce']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
		computed:          false
	)) {
		return none
	}
	callee := t.node(node, .callee)?
	method := t.string_of(t.node(callee, .property)?, .name)?
	if c.upiterhelp_can_observe_array_argument(ctx, un_argument_at(t, node, 0), if method == 'reduce' {
		3
	} else {
		2
	}) {
		return none
	}
	temporary_array := t.node(callee, .object)?
	iterator := c.upiterhelp_temporary_array(mut ctx, temporary_array)
	if iterator < 0 {
		return none
	}
	return c.upiterhelp_suggest(ctx, Finding{
		stmt:       c.es_tree_position(t, temporary_array)
		message_id: 'prefer-iterator-helpers'
		data:       {
			'method': method
		}
	}, temporary_array, iterator, '', 'prefer-iterator-helpers/suggestion')
}

// upiterhelp_slice_calls ports getSliceHelperCalls: the `drop()` and `take()` of a `slice()` with known
// bounds, '' for none.
fn (mut c Checker) upiterhelp_slice_calls(mut ctx UnCtx, node int) string {
	mut bounds := []i64{}
	for argument in ctx.t.list(node, .arguments) or { return '' } {
		result := c.un_static_value_for_control_flow(mut ctx, argument) or { return '' }
		if !un_is_safe_integer(result.value) || result.value.number < 0 {
			return ''
		}
		bounds << i64(result.value.number)
	}
	if bounds.len == 0 {
		return ''
	}
	start := bounds[0]
	if bounds.len > 1 && bounds[1] <= start {
		return 'take(0)'
	}
	mut calls := []string{}
	if start > 0 {
		calls << 'drop(${start})'
	}
	if bounds.len > 1 {
		calls << 'take(${bounds[1] - start})'
	}
	return calls.join('.')
}

// upiterhelp_slice_problem ports getSliceProblem: `iterator.toArray().slice(1)`.
fn (mut c Checker) upiterhelp_slice_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:           ['slice']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
		computed:          false
	) || unb_has_type_arguments(t, node) {
		return none
	}
	callee := t.node(node, .callee)?
	temporary_array := t.node(callee, .object)?
	mut iterator := c.upiterhelp_to_array_receiver(ctx, temporary_array)
	if iterator < 0 {
		iterator = c.upiterhelp_temporary_array(mut ctx, temporary_array)
	}
	if iterator < 0 || t.typ(iterator) == .super {
		return none
	}
	replacement := c.upiterhelp_slice_calls(mut ctx, node)
	if replacement == '' {
		return none
	}
	return c.upiterhelp_suggest(ctx, Finding{
		stmt:       c.es_tree_position(t, t.node(callee, .property)?)
		message_id: 'prefer-iterator-helpers/slice'
		data:       {
			'replacement': replacement
		}
	}, node, iterator, '.${replacement}.toArray()', 'prefer-iterator-helpers/slice-suggestion')
}
