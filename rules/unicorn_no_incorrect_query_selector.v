module rules

import estree
import time

// Port of the `unicorn/no-incorrect-query-selector` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes.

const udiq_messages = {
	'first-match':                'Prefer `.querySelector()` when only the first match is used.'
	'id-selector':                'Prefer `.querySelector()` for a simple ID selector.'
	'length-check':               'Check `.length` instead of the `NodeList` object itself.'
	'query-selector-all-nullish': 'Check `.length` instead of comparing the `NodeList` object with `null` or `undefined`.'
	'query-selector-undefined':   'Compare the result of `.querySelector()` with `null` instead of `undefined`.'
}

fn (mut c Checker) lint_unicorn_no_incorrect_query_selector(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression {
				stats.checked++
				if udiq_is_first_index(t, node) {
					findings << c.udiq_first_match(t, tokens, node, t.node(node, .object) or {
						continue
					}) or { continue }
				}
			}
			.call_expression {
				stats.checked++
				if udiq_is_first_item(t, node) {
					callee := t.node(node, .callee) or { continue }
					findings << c.udiq_first_match(t, tokens, node, t.node(callee, .object) or {
						continue
					}) or { continue }
				} else if finding := c.udiq_length_check(&ctx, node) {
					findings << finding
				} else if finding := c.udiq_id_selector(t, node) {
					findings << finding
				}
			}
			.binary_expression {
				stats.checked++
				findings << c.udiq_comparison(&ctx, node) or { continue }
			}
			.identifier {
				findings << c.udiq_length_check(&ctx, node) or { continue }
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// udiq_is_query ports isQuerySelectorCall and isQuerySelectorAllCall.
fn udiq_is_query(t &estree.EsTree, node int, method string) bool {
	if !un_is_method_call(t, node,
		methods:          [method]
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	return !unc_is_node_value_not_dom_node(t, t.node(callee, .object) or { return false })
}

// udiq_is_first_index ports isQuerySelectorAllZeroIndexAccess: `a.querySelectorAll('b')[0]`.
fn udiq_is_first_index(t &estree.EsTree, node int) bool {
	return un_is_member(t, node, computed: true, optional: false)
		&& udiq_is_query(t, t.node(node, .object) or { -1 }, 'querySelectorAll')
		&& unb_is_number_literal_of(t, t.node(node, .property) or { -1 }, 0)
}

// udiq_is_first_item ports isFirstQuerySelectorAllItemCall: `a.querySelectorAll('b').item(0)`.
fn udiq_is_first_item(t &estree.EsTree, node int) bool {
	if !un_is_method_call(t, node,
		methods:          ['at', 'item']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	return udiq_is_query(t, t.node(callee, .object) or { -1 }, 'querySelectorAll')
		&& unb_is_number_literal_of(t, (t.list(node, .arguments) or { return false })[0], 0)
}

// udiq_first_match ports getFirstElementAccessProblem.
fn (c &Checker) udiq_first_match(t &estree.EsTree, tokens &SourceTokens, node int, call int) ?Finding {
	if unb_is_left_hand_side(t, node) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'first-match'
	}
	_, call_end := c.un_parenthesized_range(t, tokens, call)
	if un_has_comment_in_range(tokens, call_end, t.nodes[node].end) {
		return finding
	}
	property := t.node(t.node(call, .callee)?, .property)?
	mut fixes := [
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'querySelector'),
	]
	if t.typ(node) == .member_expression {
		fixes << c.unc_remove_member_property(t, tokens, node)?
	} else {
		fixes << c.un_remove_method_call(t, tokens, node)
	}
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}
}

// udiq_is_call_or_constant: the node is the call, or the identifier of a `const` initialized with it.
fn (mut c Checker) udiq_is_call_or_constant(ctx &UnCtx, node int, method string) bool {
	if udiq_is_query(ctx.t, node, method) {
		return true
	}
	return udiq_is_query(ctx.t, c.un_const_initializer(ctx.root, ctx.t, node) or { return false },
		method)
}

// udiq_length_check ports getLengthCheckProblem: the list of querySelectorAll() is always truthy.
fn (mut c Checker) udiq_length_check(ctx &UnCtx, node int) ?Finding {
	t := ctx.t
	parent := t.nodes[node].parent
	if parent < 0 || (t.typ(parent) !in [.if_statement, .conditional_expression, .while_statement,
		.do_while_statement, .for_statement, .logical_expression, .unary_expression, .call_expression]
		&& t.foreign[parent] or { '' } != 'SvelteIfBlock') {
		return none
	}
	ancestor, negative := c.un_boolean_ancestor_in(ctx, node)
	if !un_is_control_flow_test(t, ancestor)
		|| !c.udiq_is_call_or_constant(ctx, node, 'querySelectorAll') {
		return none
	}
	// The whole ancestor is replaced by the text of the node.
	is_safe := !c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, ancestor), [unb_node_range(t, node)], false)
		&& ctx.tokens.comments_after(t.nodes[ancestor].end).len == 0
	comparison := if negative { '=== 0' } else { '> 0' }
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'length-check'
		has_fix:    is_safe
		fix:        fix_replace_range(t.nodes[ancestor].start, t.nodes[ancestor].end, '${c.un_text(t, node)}.length ${comparison}')
	}
}

// udiq_id_selector is the end of the listener of CallExpression: `a.querySelectorAll('#b')`.
fn (c &Checker) udiq_id_selector(t &estree.EsTree, node int) ?Finding {
	if !udiq_is_query(t, node, 'querySelectorAll') {
		return none
	}
	parent := t.nodes[node].parent
	if udiq_is_first_index(t, parent) || udiq_is_first_item(t, parent)
		|| (un_is_type(t, parent, .member_expression) && t.node(parent, .object) or { -1 } == node
			&& udiq_is_first_item(t, t.nodes[parent].parent)) {
		return none
	}
	selector := un_static_string_value(t, (t.list(node, .arguments)?)[0])?
	// /^#[\-A-Z_a-z][\w\-]*$/v
	if selector.len < 2 || selector[0] != `#` || (selector[1] >= `0` && selector[1] <= `9`)
		|| !selector[1..].bytes().all(it == `-` || undom_is_word(rune(it))) {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(t, t.node(t.node(node, .callee)?, .property)?)
		message_id: 'id-selector'
	}
}

// udiq_is_nullish ports isNullishNode.
fn (mut c Checker) udiq_is_nullish(ctx &UnCtx, node int) bool {
	return c.unb_is_null_literal(ctx.t, node) || (un_is_undefined(ctx.t, node)
		&& c.es_is_global_reference(ctx.root, ctx.t.ts_node(node) or { return false }))
}

// udiq_compared_value ports getQuerySelectorComparison: the nullish value the call is compared with.
fn (mut c Checker) udiq_compared_value(ctx &UnCtx, node int, method string) ?int {
	left := ctx.t.node(node, .left)?
	right := ctx.t.node(node, .right)?
	if c.udiq_is_call_or_constant(ctx, left, method) && c.udiq_is_nullish(ctx, right) {
		return right
	}
	if c.udiq_is_call_or_constant(ctx, right, method) && c.udiq_is_nullish(ctx, left) {
		return left
	}
	return none
}

// udiq_comparison is the listener of BinaryExpression.
fn (mut c Checker) udiq_comparison(ctx &UnCtx, node int) ?Finding {
	operator := ctx.t.string_of(node, .operator)?
	if operator !in ['==', '===', '!=', '!=='] {
		return none
	}
	if c.udiq_compared_value(ctx, node, 'querySelectorAll') != none {
		return Finding{
			stmt:       c.es_tree_position(ctx.t, node)
			message_id: 'query-selector-all-nullish'
		}
	}
	value := c.udiq_compared_value(ctx, node, 'querySelector')?
	if operator !in ['===', '!=='] || !un_is_undefined(ctx.t, value) {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(ctx.t, node)
		message_id: 'query-selector-undefined'
	}
}
