module rules

import estree

// Helpers of eslint-plugin-unicorn 81.0.2 that only the rules about functions use: the text of a
// function written in another way, and trackDynamicScope and trackLocalFunctionCalls of rules/utils.

// unfunctions_parent is the parent of the node if it is of that type, -1 otherwise.
fn unfunctions_parent(t &estree.EsTree, node int, typ estree.NodeType) int {
	parent := t.nodes[node].parent
	return if un_is_type(t, parent, typ) { parent } else { -1 }
}

// unfunctions_is_child tells whether the node is that child of the parent.
fn unfunctions_is_child(t &estree.EsTree, parent int, key estree.Key, node int) bool {
	return parent >= 0 && node >= 0 && (t.node(parent, key) or { -1 }) == node
}

// unfunctions_parameters_text ports getParametersText: the parameters, without the parentheses.
fn (c &Checker) unfunctions_parameters_text(t &estree.EsTree, function int) string {
	return (t.list(function, .params) or { []int{} }).map(c.un_text(t, it)).join(', ')
}

// unfunctions_return_type_text ports getReturnTypeText: `: T`, or ''.
fn (c &Checker) unfunctions_return_type_text(t &estree.EsTree, function int) string {
	return c.un_text(t, t.node(function, .return_type) or { return '' })
}

// unfunctions_async_text is `async ` for an async function.
fn unfunctions_async_text(t &estree.EsTree, function int) string {
	return if t.flag(function, .async) or { false } { 'async ' } else { '' }
}

// unfunctions_block_text ports getFunctionExpressionBodyText (getArrowFunctionBodyText): the body as
// a block.
fn (c &Checker) unfunctions_block_text(t &estree.EsTree, tokens &SourceTokens, function int) string {
	body := t.node(function, .body) or { return '' }
	return if t.typ(body) == .block_statement {
		c.un_text(t, body)
	} else {
		'{ return ${c.un_parenthesized_text(t, tokens, body)}; }'
	}
}

// unfunctions_has_this_parameter ports hasThisParameter: `function (this: T) {}`.
fn unfunctions_has_this_parameter(t &estree.EsTree, function int) bool {
	return (t.list(function, .params) or { []int{} }).any(un_is_type(t, it, .identifier)
		&& (t.string_of(it, .name) or { '' }) == 'this')
}

// unfunctions_has_unsafe_parameter: a parameter has something an arrow function takes from outside.
fn unfunctions_has_unsafe_parameter(t &estree.EsTree, function int) bool {
	return (t.list(function, .params) or { []int{} }).any(unc_has_unsafe_arrow_conversion_reference(t,
		it))
}

// unfunctions_has_unsafe_body: the body has something an arrow function takes from outside.
fn unfunctions_has_unsafe_body(t &estree.EsTree, function int) bool {
	return unc_has_unsafe_arrow_conversion_reference(t, t.node(function, .body) or { return false })
}

// unfunctions_is_multiline tells whether the text has a line terminator of JavaScript.
fn unfunctions_is_multiline(text string) bool {
	for i in 0 .. text.len {
		if un_is_line_break_at(text, i) {
			return true
		}
	}
	return false
}
