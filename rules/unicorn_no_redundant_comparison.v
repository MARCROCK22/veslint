module rules

import estree
import math
import time

// Port of the `unicorn/no-redundant-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const unnrc_messages = {
	'no-redundant-comparison':            'This comparison is redundant because it is already implied by the other conditions.'
	'no-redundant-comparison/suggestion': 'Remove this redundant comparison.'
}

// UnnrcComparison is a comparison of the `&&` chain; `node` is its operand.
struct UnnrcComparison {
	operator string
	left     int
	right    int
	node     int
}

// UnnrcPredicate is a comparison seen from one of its sides.
struct UnnrcPredicate {
	operator string
	value    int
	node     int
}

// unnrc_implies ports impliesNumeric: a bound on a value makes another bound on it true.
fn unnrc_implies(p_operator string, p_value f64, q_operator string, q_value f64) bool {
	is_lower := p_operator in ['>', '>=']
	if is_lower != (q_operator in ['>', '>=']) {
		return false
	}
	if p_value != q_value {
		return (p_value > q_value) == is_lower
	}
	return p_operator in ['>', '<'] || q_operator in ['>=', '<=']
}

// unnrc_number is the static value of the node when it is a number that is not NaN.
fn (mut c Checker) unnrc_number(mut ctx UnCtx, node int) ?f64 {
	value := c.un_static_value_if_no_side_effects(mut ctx, un_unwrap_ts_expression(ctx.t, node))?
	return if value.value.kind == .number_ && !math.is_nan(value.value.number) {
		value.value.number
	} else {
		none
	}
}

// unnrc_entails ports entails: `a` being true guarantees `b`.
fn (mut c Checker) unnrc_entails(mut ctx UnCtx, a UnnrcPredicate, b UnnrcPredicate) bool {
	if a.operator == b.operator && c.ups_is_same(ctx.t, a.value, b.value) {
		return true
	}
	if a.operator !in ['>', '>=', '<', '<='] || b.operator !in ['>', '>=', '<', '<='] {
		return false
	}
	a_value := c.unnrc_number(mut ctx, a.value) or { return false }
	b_value := c.unnrc_number(mut ctx, b.value) or { return false }
	return unnrc_implies(a.operator, a_value, b.operator, b_value)
}

fn (x UnnrcComparison) from_left() UnnrcPredicate {
	return UnnrcPredicate{x.operator, x.right, x.node}
}

fn (x UnnrcComparison) from_right() UnnrcPredicate {
	return UnnrcPredicate{unconditions_flip(x.operator), x.left, x.node}
}

// unnrc_for_subject ports predicateForSubject.
fn (mut c Checker) unnrc_for_subject(t &estree.EsTree, x UnnrcComparison, reference int) ?UnnrcPredicate {
	if c.ups_is_same(t, x.left, reference) {
		return x.from_left()
	}
	return if c.ups_is_same(t, x.right, reference) { x.from_right() } else { none }
}

fn (mut c Checker) unnrc_in_class(t &estree.EsTree, members []int, reference int) bool {
	for member in members {
		if c.ups_is_same(t, member, reference) {
			return true
		}
	}
	return false
}

// unnrc_class_index is the class that has the reference, -1 for none.
fn (mut c Checker) unnrc_class_index(t &estree.EsTree, classes [][]int, reference int) int {
	for i, members in classes {
		if c.unnrc_in_class(t, members, reference) {
			return i
		}
	}
	return -1
}

// unnrc_equality_classes ports buildEqualityClasses.
fn (mut c Checker) unnrc_equality_classes(t &estree.EsTree, equalities []UnnrcComparison) [][]int {
	mut classes := [][]int{}
	for x in equalities {
		left := c.unnrc_class_index(t, classes, x.left)
		right := c.unnrc_class_index(t, classes, x.right)
		if left >= 0 && right >= 0 {
			if left != right {
				classes[left] << classes[right]
				classes.delete(right)
			}
		} else if left >= 0 {
			classes[left] << x.right
		} else if right >= 0 {
			classes[right] << x.left
		} else {
			classes << [x.left, x.right]
		}
	}
	return classes
}

// unnrc_redundant ports findRedundantComparison: the operand that the others imply, -1 for none.
fn (mut c Checker) unnrc_redundant(mut ctx UnCtx, equalities []UnnrcComparison, disequalities []UnnrcComparison, comparisons []UnnrcComparison) int {
	t := ctx.t
	for members in c.unnrc_equality_classes(t, equalities) {
		mut predicates := []UnnrcPredicate{}
		for x in comparisons {
			is_left := c.unnrc_in_class(t, members, x.left)
			if is_left != c.unnrc_in_class(t, members, x.right) {
				predicates << if is_left { x.from_left() } else { x.from_right() }
			}
		}
		for i, first in predicates {
			for second in predicates[i + 1..] {
				if c.unnrc_entails(mut ctx, first, second) {
					return second.node
				}
				if c.unnrc_entails(mut ctx, second, first) {
					return first.node
				}
			}
		}
	}
	// `a === k && a !== b` implies `b !== k`.
	for pair in disequalities {
		for sides in [[pair.left, pair.right], [pair.right, pair.left]] {
			mut value := -1
			for x in comparisons {
				predicate := c.unnrc_for_subject(t, x, sides[0]) or { continue }
				if predicate.operator == '===' {
					value = predicate.value
					break
				}
			}
			if value < 0 {
				continue
			}
			for x in comparisons {
				predicate := c.unnrc_for_subject(t, x, sides[1]) or { continue }
				if predicate.operator == '!==' && c.ups_is_same(t, predicate.value, value) {
					return x.node
				}
			}
		}
	}
	return -1
}

// unnrc_find is the redundant operand of the `&&` chain, -1 for none.
fn (mut c Checker) unnrc_find(mut ctx UnCtx, node int) int {
	t := ctx.t
	mut equalities := []UnnrcComparison{}
	mut disequalities := []UnnrcComparison{}
	mut comparisons := []UnnrcComparison{}
	mut first, mut last := -1, -1
	operands := un_logical_operands(t, node, '&&')
	// classifyOperands
	for i, operand in operands {
		expression := un_unwrap_ts_expression(t, operand)
		if !unndc_is_comparison(t, expression) {
			continue
		}
		x := UnnrcComparison{
			operator: unconditions_operator(t, expression)
			left:     unconditions_left(t, expression)
			right:    unconditions_right(t, expression)
			node:     operand
		}
		is_left, is_right := unconditions_is_reference(t, x.left), unconditions_is_reference(t, x.right)
		if is_left && is_right && x.operator in ['===', '!=='] {
			if c.ups_is_same(t, x.left, x.right) {
				continue
			}
			if x.operator == '===' {
				equalities << x
			} else {
				disequalities << x
			}
		} else if is_left || is_right {
			comparisons << x
		} else {
			continue
		}
		if first < 0 {
			first = i
		}
		last = i
	}
	if comparisons.len == 0 || (equalities.len == 0 && disequalities.len == 0)
		|| operands[first..last + 1].any(unconditions_has_effect(t, it)) {
		return -1
	}
	return c.unnrc_redundant(mut ctx, equalities, disequalities, comparisons)
}

fn (mut c Checker) lint_unicorn_no_redundant_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !un_is_logical(t, node) || unconditions_operator(t, node) != '&&'
			|| !unc_is_outermost_logical(t, node) {
			continue
		}
		stats.checked++
		redundant := c.unnrc_find(mut ctx, node)
		if redundant < 0 {
			continue
		}
		parent := t.nodes[redundant].parent
		left := c.unb_parenthesized_range(t, tokens, unconditions_left(t, parent))
		right := c.unb_parenthesized_range(t, tokens, unconditions_right(t, parent))
		is_left := redundant == unconditions_left(t, parent)
		range := if is_left {
			UnbRange{left.start, right.start}
		} else {
			UnbRange{left.end, right.end}
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, redundant)
			message_id: 'no-redundant-comparison'
		}
		if un_has_comment_in_range(tokens, range.start, range.end) {
			findings << finding
			continue
		}
		replacement := if is_left && c.unb_needs_semicolon(t, tokens, tokens.before(range.start, false), c.src[range.end..range.end + 1]) {
			';'
		} else {
			''
		}
		fixes := [fix_replace_range(range.start, range.end, replacement)]
		// Without the comparison, a getter or a conversion of its operands does not run.
		findings << if un_has_side_effect(t, redundant,
			consider_getters:                  true
			consider_implicit_type_conversion: true
		) {
			c.unarrays2_with_suggestion(finding, 'no-redundant-comparison/suggestion', map[string]string{},
				fixes)
		} else {
			c.unarrays2_with_fixes(finding, fixes)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
