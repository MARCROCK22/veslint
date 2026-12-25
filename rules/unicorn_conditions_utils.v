module rules

import estree

// What the rules of eslint-plugin-unicorn 81.0.2 about conditions share: utils/comparison.js, besides
// what other files have (isSame is ups_is_same, containsOptionalChain is unuu_contains_optional_chain,
// getPunctuatorBinaryExpressionOperatorToken is unexits_operator_token). A node is an index of the
// ESTree, -1 for none.

fn unconditions_operator(t &estree.EsTree, node int) string {
	return t.string_of(node, .operator) or { '' }
}

fn unconditions_left(t &estree.EsTree, node int) int {
	return t.node(node, .left) or { -1 }
}

fn unconditions_right(t &estree.EsTree, node int) int {
	return t.node(node, .right) or { -1 }
}

// unconditions_negated_equality ports negatedEqualityOperators: '' for another operator.
fn unconditions_negated_equality(operator string) string {
	return match operator {
		'===' { '!==' }
		'!==' { '===' }
		'==' { '!=' }
		'!=' { '==' }
		else { '' }
	}
}

// unconditions_negated_logical ports negatedLogicalOperators: '' for another operator.
fn unconditions_negated_logical(operator string) string {
	return match operator {
		'&&' { '||' }
		'||' { '&&' }
		else { '' }
	}
}

// unconditions_flip ports flipOperator: the operator with its operands in the opposite order.
fn unconditions_flip(operator string) string {
	return match operator {
		'<' { '>' }
		'<=' { '>=' }
		'>' { '<' }
		'>=' { '<=' }
		else { operator }
	}
}

// unconditions_is_equality tells whether the node is a comparison with `===`, `!==`, `==` or `!=`.
fn unconditions_is_equality(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .binary_expression)
		&& unconditions_negated_equality(unconditions_operator(t, node)) != ''
}

// unconditions_is_reference ports isReference: a name, a member, `this` or `super`, maybe in
// TypeScript wrappers.
fn unconditions_is_reference(t &estree.EsTree, node int) bool {
	return node >= 0
		&& t.typ(un_unwrap_ts_expression(t, node)) in [.identifier, .member_expression, .super,
			.this_expression]
}

// unconditions_operator_token is the token of the operator of a binary expression.
fn (c &Checker) unconditions_operator_token(t &estree.EsTree, tokens &SourceTokens, node int) ?SourceToken {
	return c.unexits_operator_token(tokens, t.nodes[t.node(node, .left)?].end, unconditions_operator(t,
		node))
}

// unconditions_with_operator ports getBinaryExpressionWithReplacedOperatorText: the text of the binary
// expression with another operator.
fn (c &Checker) unconditions_with_operator(t &estree.EsTree, tokens &SourceTokens, node int, operator string) string {
	token := c.unconditions_operator_token(t, tokens, node) or { return c.un_text(t, node) }
	return c.vue_wrap_source(t.nodes[node].start, token.start) + operator +
		c.vue_wrap_source(token.end, t.nodes[node].end)
}

fn unconditions_is_tagged_template(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .tagged_template_expression)
}

// unconditions_has_effect: the node has a side effect (hasSideEffect without options, which does not
// take a tagged template for a call) or a tagged template.
fn unconditions_has_effect(t &estree.EsTree, node int) bool {
	return un_has_side_effect(t, node) || unc_contains_node(t, node, unconditions_is_tagged_template)
}

// unconditions_is_typescript_program ports what no-null and no-useless-boolean-cast do instead of
// isTypeScriptSource: they look for the ScriptKind in the SourceFile of the Program, and the Program of
// svelte-eslint-parser is not in esTreeNodeToTSNodeMap.
fn (c &Checker) unconditions_is_typescript_program() bool {
	return !c.is_svelte() && c.is_typescript_source()
}
