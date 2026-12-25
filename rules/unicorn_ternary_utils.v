module rules

import estree

// Short ways to read a node, for the rules of eslint-plugin-unicorn 81.0.2 about ternaries, operators
// and numbers.

// unternary_node is `node[key]`, -1 for none.
fn unternary_node(t &estree.EsTree, node int, key estree.Key) int {
	return if node < 0 { -1 } else { t.node(node, key) or { -1 } }
}

// unternary_flag is a boolean property of the node, false for none.
fn unternary_flag(t &estree.EsTree, node int, key estree.Key) bool {
	return node >= 0 && (t.flag(node, key) or { false })
}

// unternary_operator is `node.operator`, '' for none.
fn unternary_operator(t &estree.EsTree, node int) string {
	return if node < 0 { '' } else { t.string_of(node, .operator) or { '' } }
}

// unternary_arguments are the arguments of a call.
fn unternary_arguments(t &estree.EsTree, call int) []int {
	return t.list(call, .arguments) or { []int{} }
}

// unternary_name is the name of an Identifier, '' for another node.
fn unternary_name(t &estree.EsTree, node int) string {
	return if un_is_type(t, node, .identifier) { t.string_of(node, .name) or { '' } } else { '' }
}

// unternary_operator_token is the token of the operator after the left side of a binary expression or
// an assignment: `sourceCode.getTokenAfter(left, token => token.value === operator)`.
fn (c &Checker) unternary_operator_token(t &estree.EsTree, tokens &SourceTokens, node int, operator string) ?SourceToken {
	left := t.node(node, .left)?
	return c.un_token_after_punctuator(tokens, t.nodes[left].end, operator)
}
