module rules

import estree
import treesitter { Ident }

// Helpers that the rules of ESLint 10.17.0 of this group share (no-eval, no-param-reassign, no-undef,
// no-undefined, no-unneeded-ternary, prefer-named-capture-group, require-unicode-regexp…), on the ESTree of
// the estree module.

// cmi_is_type tells whether a node, that may be absent (-1), is an ESTree node of that type: a node that
// is not ESTree's (EsTree.foreign) is of none.
fn cmi_is_type(t &estree.EsTree, node int, typ estree.NodeType) bool {
	return node >= 0 && t.typ(node) == typ && node !in t.foreign
}

// cmi_identifier_position is the place of a report on the identifier of a reference or a definition of the
// scope tree: that of its ESTree node, which has the type annotation of a declared name in its range.
fn (mut c Checker) cmi_identifier_position(t &estree.EsTree, identifier C.vt_node) Ident {
	node := c.un_reference_node(t, identifier) or { return c.es_binding_position(identifier) }
	return c.es_tree_position(t, node)
}

// cmi_precedence ports getPrecedence of ast-utils: -1 for a node that is not of the standard.
fn cmi_precedence(t &estree.EsTree, node int) int {
	operator := t.string_of(node, .operator) or { '' }
	match t.typ(node) {
		.sequence_expression {
			return 0
		}
		.assignment_expression, .arrow_function_expression, .yield_expression {
			return 1
		}
		.conditional_expression {
			return 3
		}
		.logical_expression {
			return if operator == '&&' { 5 } else { 4 }
		}
		.binary_expression {
			return es_binary_precedence(operator)
		}
		.unary_expression, .await_expression {
			return 16
		}
		.update_expression {
			return 17
		}
		.call_expression, .chain_expression, .import_expression {
			return 18
		}
		.new_expression {
			return 19
		}
		.accessor_property, .decorator {
			return -1
		}
		else {
			return if t.type_name(node).starts_with('TS') { -1 } else { 20 }
		}
	}
}

// cmi_parenthesised_range ports the loop of getParenthesisedText of ast-utils: the range of the node with
// every pair of parentheses around it, those of the syntax of its parent included.
fn (c &Checker) cmi_parenthesised_range(t &estree.EsTree, tokens &SourceTokens, node int) (int, int) {
	mut start := t.nodes[node].start
	mut end := t.nodes[node].end
	for {
		before := tokens.before(start, false) or { break }
		after := tokens.after(end, false) or { break }
		if !c.token_is(before, '(') || !c.token_is(after, ')')
			|| c.un_is_svelte_wrapper_paren(before.start, start, end) {
			break
		}
		start = before.start
		end = after.end
	}
	return start, end
}

// cmi_string_if_constant ports getStringIfConstant of eslint-utils in UTF-16 units, with the scope of the
// node or, with `no_scope`, without an initial scope (no identifier is static).
fn (mut c Checker) cmi_string_if_constant(t &estree.EsTree, node int, no_scope bool) ?[]u16 {
	if node < 0 || t.typ(node) == .spread_element {
		return none
	}
	ts := unwrap_parens(t.ts_node(node)?)
	mut ctx := &StvContext{
		no_scope: no_scope
	}
	result := c.stv_eval_top(ts, mut ctx)
	if !result.found {
		// A regular expression V8 rejects: its value is null.
		if regex := t.prop(node, .regex) {
			return utf16_units('/${regex.str}/${regex.str2}')
		}
		return none
	}
	if result.value.kind == .symbol_ {
		return stv_symbol_string(result.value)
	}
	return ctx.realm.to_units(result.value)
}

// cmi_regexp_calls are the calls and constructions of the global RegExp that ReferenceTracker finds, as
// nodes of the ESTree.
fn (mut c Checker) cmi_regexp_calls(root C.vt_node, t &estree.EsTree) []int {
	mut out := []int{}
	trace := {
		'RegExp': EsTrace{
			call:      true
			construct: true
		}
	}
	for traced in c.es_global_references(root, trace) {
		call := c.es_index_of(t, traced.node) or { continue }
		if t.typ(call) in [.call_expression, .new_expression] {
			out << call
		}
	}
	return out
}
