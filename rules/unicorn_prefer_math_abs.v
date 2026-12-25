module rules

import estree
import time

// Port of the `unicorn/prefer-math-abs` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its suggestions. It reads types to leave the BigInt values out.

const uprma_messages = {
	'prefer-math-abs':            'Prefer `Math.abs()` to simplify this expression.'
	'prefer-math-abs/suggestion': 'Replace with `Math.abs()`.'
}

// uprma_inverted has the comparison operators, with the one of the comparison with its sides swapped.
const uprma_inverted = {
	'>':  '<'
	'>=': '<='
	'<':  '>'
	'<=': '>='
}

// UprmaComparison is a comparison written with the value on the left; `other` is its right side.
struct UprmaComparison {
	value    int
	other    int
	operator string
}

fn (mut c Checker) lint_unicorn_prefer_math_abs(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		mut preserved := []int{}
		mut text := ''
		match t.typ(node) {
			.conditional_expression {
				stats.checked++
				value := c.uprma_ternary_value(mut ctx, node)
				if value < 0 {
					continue
				}
				preserved = [value]
				text = 'Math.abs(${c.un_parenthesized_text(t, tokens, value)})'
			}
			.logical_expression {
				stats.checked++
				range := c.uprma_range(mut ctx, node) or { continue }
				preserved = [range.value, range.other]
				text = 'Math.abs(${c.un_parenthesized_text(t, tokens, range.value)}) ${range.operator} ${c.unc_comparison_operand_text(t, tokens, range.other, range.operator)}'
			}
			else {
				continue
			}
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-math-abs'
		}
		if !preserved.all(uprma_has_no_side_effect(t, it))
			|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), preserved.map(c.unb_parenthesized_range(t,
				tokens, it)), false) {
			findings << finding
			continue
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
		_, suggestion := c.suggestion('prefer-math-abs/suggestion', {}, fixes)!
		findings << Finding{
			...finding
			suggestions: [suggestion]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uprma_has_no_side_effect ports isSideEffectFreeReference.
fn uprma_has_no_side_effect(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return node >= 0 && t.typ(node) in [.identifier, .literal, .this_expression]
}

// uprma_is_bigint_annotation ports isBigIntTypeAnnotation: `bigint`, a BigInt literal type, or a union
// or an intersection with one.
fn uprma_is_bigint_annotation(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return match t.typ(node) {
		.ts_big_int_keyword { true }
		.ts_literal_type { unb_is_bigint_literal(t, unternary_node(t, node, .literal)) }
		.ts_type_annotation {
			uprma_is_bigint_annotation(t, unternary_node(t, node, .type_annotation))
		}
		.ts_union_type, .ts_intersection_type {
			(t.list(node, .types) or { []int{} }).any(uprma_is_bigint_annotation(t, it))
		}
		else { false }
	}
}

// uprma_is_bigint ports isBigIntExpression.
fn (mut c Checker) uprma_is_bigint(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if node < 0 {
		return false
	}
	if unb_is_bigint_literal(t, node)
		|| un_is_call(t, node, names: ['BigInt'], arguments_length: 1, optional: false) {
		return true
	}
	if t.typ(node) == .unary_expression && unternary_operator(t, node) == '-'
		&& c.uprma_is_bigint(mut ctx, unternary_node(t, node, .argument)) {
		return true
	}
	// hasBigIntTypeAnnotation
	annotated := unb_unwrap_non_null(t, node)
	if unb_is_annotated_expression(t, annotated)
		&& uprma_is_bigint_annotation(t, unternary_node(t, annotated, .type_annotation)) {
		return true
	}
	return c.unb_is_bigint(t, node, UnbTypeOptions{
		...unb_bigint_options()
		treat_mixed_union_as_target: true
	}, mut ctx.types)
}

// uprma_can_be_bigint ports canBeBigInt: the expression, or a definition of its variable, is a BigInt.
fn (mut c Checker) uprma_can_be_bigint(mut ctx UnCtx, from int) bool {
	if c.uprma_is_bigint(mut ctx, from) {
		return true
	}
	// hasBigIntDefinition
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, un_unwrap_ts_expression(t, from))
	if v < 0 {
		return false
	}
	tree := c.scope_tree(ctx.root)
	for def in tree.variables[v].defs {
		mut id := -1
		mut value := -1
		match def.kind {
			.parameter {
				id = c.un_reference_node(t, def.name) or { continue }
				parent := t.nodes[id].parent
				if un_is_type(t, parent, .assignment_pattern) {
					value = unternary_node(t, parent, .right)
				}
			}
			.variable {
				if decl_id := def.decl_id {
					id = c.es_index_of(t, decl_id) or { -1 }
				}
				if init := def.init {
					value = c.es_index_of(t, init) or { -1 }
				}
			}
			else {
				continue
			}
		}
		if uprma_is_bigint_annotation(t, unternary_node(t, id, .type_annotation))
			|| c.uprma_is_bigint(mut ctx, value) {
			return true
		}
	}
	return false
}

// uprma_comparison is the operands of a relational comparison of no BigInt, as written; none for
// another node.
fn (mut c Checker) uprma_comparison(mut ctx UnCtx, node int) ?UprmaComparison {
	t := ctx.t
	operator := unternary_operator(t, node)
	if !un_is_type(t, node, .binary_expression) || operator !in uprma_inverted {
		return none
	}
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	if c.uprma_can_be_bigint(mut ctx, left) || c.uprma_can_be_bigint(mut ctx, right) {
		return none
	}
	return UprmaComparison{left, right, operator}
}

// uprma_swapped is the comparison written with its sides swapped.
fn uprma_swapped(comparison UprmaComparison) UprmaComparison {
	return UprmaComparison{comparison.other, comparison.value, uprma_inverted[comparison.operator]}
}

// uprma_is_negative_of ports isNegativeExpression: `-value`, `0 - value`, `value * -1` or `-1 * value`.
fn (mut c Checker) uprma_is_negative_of(t &estree.EsTree, node int, value int) bool {
	if node < 0 {
		return false
	}
	operator := unternary_operator(t, node)
	if t.typ(node) == .unary_expression && operator == '-' {
		return c.unb_is_same_reference(t, unternary_node(t, node, .argument), value)
	}
	if t.typ(node) != .binary_expression {
		return false
	}
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	if operator == '-' && unb_is_number_literal_of(t, left, 0) {
		return c.unb_is_same_reference(t, right, value)
	}
	return operator == '*' && ((c.unb_is_same_reference(t, left, value)
		&& unc_is_negative_one(t, right)) || (unc_is_negative_one(t, left)
		&& c.unb_is_same_reference(t, right, value)))
}

// uprma_ternary_value ports getTernaryReplacement: the value of `value < 0 ? -value : value`, -1 for
// none.
fn (mut c Checker) uprma_ternary_value(mut ctx UnCtx, node int) int {
	t := ctx.t
	mut comparison := c.uprma_comparison(mut ctx, unternary_node(t, node, .test)) or { return -1 }
	// getComparisonWithZero
	if !unb_is_number_literal_of(t, comparison.other, 0) {
		if !unb_is_number_literal_of(t, comparison.value, 0) {
			return -1
		}
		comparison = uprma_swapped(comparison)
	}
	consequent := unternary_node(t, node, .consequent)
	alternate := unternary_node(t, node, .alternate)
	negative, positive := if comparison.operator in ['<', '<='] {
		consequent, alternate
	} else {
		alternate, consequent
	}
	return if c.uprma_is_negative_of(t, negative, comparison.value)
		&& c.unb_is_same_reference(t, positive, comparison.value) {
		comparison.value
	} else {
		-1
	}
}

// uprma_range ports getLogicalExpressionReplacement: the comparison of the absolute value in
// `value > limit || value < -limit`.
fn (mut c Checker) uprma_range(mut ctx UnCtx, node int) ?UprmaComparison {
	t := ctx.t
	if unternary_operator(t, node) != '||' {
		return none
	}
	left := c.uprma_comparison(mut ctx, unternary_node(t, node, .left))?
	right := c.uprma_comparison(mut ctx, unternary_node(t, node, .right))?
	for pair in [[left, right], [right, left]] {
		// getGreaterComparison and getLessComparison
		greater := if pair[0].operator in ['>', '>='] { pair[0] } else { uprma_swapped(pair[0]) }
		less := if pair[1].operator in ['<', '<='] { pair[1] } else { uprma_swapped(pair[1]) }
		if c.unb_is_same_reference(t, greater.value, less.value)
			&& uprma_inverted[greater.operator] == less.operator
			&& c.uprma_is_negative_of(t, less.other, greater.other) {
			return greater
		}
	}
	return none
}
