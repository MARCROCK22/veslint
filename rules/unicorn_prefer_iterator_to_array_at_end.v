module rules

import time

// Port of the `unicorn/prefer-iterator-to-array-at-end` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const upitertoend_messages = {
	'prefer-iterator-to-array-at-end': 'Move `.toArray()` after `.{{method}}(…)`.'
}

fn (mut c Checker) lint_unicorn_prefer_iterator_to_array_at_end(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if finding := c.upitertoend_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upitertoend_can_observe_array_argument ports canObserveArrayArgument: the callback can read the
// array, which an iterator does not pass.
fn (c &Checker) upitertoend_can_observe_array_argument(ctx &UnCtx, callback int) bool {
	t := ctx.t
	if t.typ(callback) !in [.arrow_function_expression, .function_expression] {
		return true
	}
	params := t.list(callback, .params) or { []int{} }
	return params.len > 2 || params.any(t.typ(it) == .rest_element)
		|| (t.typ(callback) == .function_expression
			&& unb_node_tokens(t, ctx.tokens, callback).any(it.kind == .identifier
				&& c.token_text(it) == 'arguments'))
}

fn (mut c Checker) upitertoend_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['filter', 'flatMap', 'map']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	callee := t.node(node, .callee)?
	to_array := t.node(callee, .object)?
	if !unuita_is_plain_to_array_call(t, to_array) {
		return none
	}
	to_array_callee := t.node(to_array, .callee)?
	callback := un_argument_at(t, node, 0)
	if c.unuita_is_known_non_iterator(mut ctx, t.node(to_array_callee, .object)?)
		|| c.upitertoend_can_observe_array_argument(ctx, callback) {
		return none
	}
	// The `flatMap()` of an array also accepts a type argument for `this`.
	if type_arguments := t.node(node, .type_arguments) {
		if (t.list(type_arguments, .params) or { []int{} }).len > 1 {
			return none
		}
	}
	method := t.string_of(t.node(callee, .property)?, .name)?
	if method == 'flatMap' {
		// An iterator's `flatMap()` needs a result it can iterate.
		result := un_function_return_expression(t, callback)
		if (t.flag(callback, .async) or { false }) || (t.flag(callback, .generator) or { false })
			|| result < 0 || t.typ(unb_unwrap_ts(t, result)) != .array_expression {
			return none
		}
	}
	data := {
		'method': method
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, t.node(to_array_callee, .property)?)
		message_id: 'prefer-iterator-to-array-at-end'
		data:       data
	}
	fix := c.upitertoend_fix(ctx, node, method) or { return finding }
	return c.uncollections_suggest(finding, 'prefer-iterator-to-array-at-end', data, [fix])
}

// upitertoend_fix ports getFix.
fn (c &Checker) upitertoend_fix(ctx &UnCtx, call int, method string) ?Fix {
	t := ctx.t
	tokens := ctx.tokens
	callee := t.node(call, .callee)?
	if c.un_is_parenthesized(t, tokens, callee)
		|| (method == 'flatMap' && unb_has_type_arguments(t, call)) {
		return none
	}
	call_tokens := c.un_call_tokens(t, tokens, call)?
	name_end := t.nodes[t.node(callee, .property)?].end
	range := unb_node_range(t, call)
	if c.unb_would_remove_comments(tokens, range, [
		UnbRange{name_end, call_tokens.closing.start},
	], false) {
		return none
	}
	iterator := t.node(t.node(t.node(callee, .object)?, .callee)?, .object)?
	iterator_text := c.unb_member_object_text(t, tokens, iterator, call)
	between := c.src[name_end..call_tokens.opening.start]
	arguments := c.unb_call_arguments_text(t, tokens, call, true)?
	return fix_replace_range(range.start, range.end, '${iterator_text}.${method}${between}(${arguments}).toArray()')
}
