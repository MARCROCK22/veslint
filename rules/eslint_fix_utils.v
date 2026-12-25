module rules

import treesitter { node_end, node_field, node_kind, node_start }

// Port of lib/rules/utils/fix-utils.js of ESLint 10.17.0, which eqeqeq and no-eq-null use.

// The text of the suggestion `addUndefinedComparison` of both rules.
const esfx_add_undefined_comparison = "Use '{{expectedOperator}}' to compare with both null and undefined."

// esfx_is_simple_reference ports isSimpleReference: an identifier, `this`, `super`, a meta
// property, or a chain of property accesses from one of them, which can be repeated without side
// effects.
fn esfx_is_simple_reference(n C.vt_node) bool {
	node := unwrap_parens(n)
	match node_kind(node) {
		'identifier', 'undefined', 'meta_property', 'super', 'this' {
			return true
		}
		'member_expression' {
			return esfx_is_simple_reference(node_field(node, 'object') or { return false })
		}
		'subscript_expression' {
			index := unwrap_parens(node_field(node, 'index') or { return false })
			return esfx_is_simple_reference(node_field(node, 'object') or { return false })
				&& (es_is_literal(index) || esfx_is_simple_reference(index))
		}
		else {
			return false
		}
	}
}

// esfx_add_undefined_comparison_fixes ports addUndefinedComparison: the fixes that turn `a == null`
// into `a === null || a === undefined` (and `a != null` into `a !== null && a !== undefined`);
// none when it is no loose comparison with `null` or it cannot be repeated. `operator_token` is
// the operator of the comparison.
fn (mut c Checker) esfx_add_undefined_comparison_fixes(root C.vt_node, node C.vt_node, operator_token SourceToken) []Fix {
	left := unwrap_parens(node_field(node, 'left') or { return []Fix{} })
	right := unwrap_parens(node_field(node, 'right') or { return []Fix{} })
	operator := c.token_text(operator_token)
	null_on_right := node_kind(right) == 'null'
	if operator !in ['==', '!='] || (!null_on_right && node_kind(left) != 'null') {
		return []Fix{}
	}
	operand := if null_on_right { left } else { right }
	tree := c.scope_tree(root)
	undefined := tree.find_variable(tree.get_scope(node), 'undefined', -1)
	if !esfx_is_simple_reference(operand) || undefined < 0
		|| tree.variables[undefined].defs.len > 0 {
		return []Fix{}
	}
	expected := '${operator}='
	logical := if operator == '==' { '||' } else { '&&' }
	text := c.es_text(operand)
	comparison := if null_on_right {
		'${text} ${expected} undefined'
	} else {
		'undefined ${expected} ${text}'
	}
	mut needs_parens := false
	if !c.es_is_parenthesised(node) {
		if parent, _ := es_estree_parent(node) {
			kind := estree_binary_kind(parent)
			needs_parens = kind == 'BinaryExpression'
				|| (kind == 'LogicalExpression' && operator_of(parent) != logical)
		}
	}
	start := node_start(node)
	mut fixes := []Fix{}
	if needs_parens {
		semicolon := is_start_of_expression_statement(node)
			&& c.eslint_needs_preceding_semicolon(node, start)
		fixes << fix_insert_at(start, if semicolon { ';(' } else { '(' })
	}
	fixes << fix_replace_range(operator_token.start, operator_token.end, expected)
	fixes << fix_insert_at(c.es_end(node), ' ${logical} ${comparison}' + if needs_parens {
		')'
	} else {
		''
	})
	return fixes
}

// esfx_operator_token is the operator of a binary expression: the first token after its left side,
// past the parentheses, with its text.
fn (mut c Checker) esfx_operator_token(root C.vt_node, node C.vt_node) ?SourceToken {
	tokens := c.source_tokens(root)
	operator := operator_of(node)
	mut token := tokens.after(c.es_end(unwrap_parens(node_field(node, 'left')?)), false)?
	for c.token_text(token) != operator {
		if token.start >= node_end(node) {
			return none
		}
		token = tokens.after(token.end, false)?
	}
	return token
}
