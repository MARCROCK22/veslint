module rules

import estree
import time

// Port of the `unicorn/prefer-simple-sort-comparator` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unpssc_messages = {
	'prefer-simple-sort-comparator/error':      'Prefer a simple comparison function for `Array#sort()`.'
	'prefer-simple-sort-comparator/suggestion': 'Replace with `{{replacement}}`.'
}

// UnpsscBranch is a node of the tree of comparisons a comparator is made of: a number it returns
// (`leaf`), or a `test` with a tree for each result of it.
@[heap]
struct UnpsscBranch {
	leaf       int           = -1
	test       int           = -1
	consequent &UnpsscBranch = unsafe { nil }
	alternate  &UnpsscBranch = unsafe { nil }
}

fn (mut c Checker) lint_unicorn_prefer_simple_sort_comparator(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if !un_is_method_call(t, node, methods: ['sort', 'toSorted'], arguments_length: 1) {
			continue
		}
		if finding := c.unpssc_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpssc_expression ports analyzeExpression.
fn unpssc_expression(t &estree.EsTree, node int) ?&UnpsscBranch {
	if node < 0 {
		return none
	}
	// isSignedNumericLiteral
	if unc_is_numeric_literal(t, node) || (t.typ(node) == .unary_expression
		&& unarrays1_operator(t, node) in ['-', '+']
		&& unc_is_numeric_literal(t, t.node(node, .argument) or { -1 })) {
		return &UnpsscBranch{
			leaf: node
		}
	}
	if t.typ(node) != .conditional_expression {
		return none
	}
	consequent := unpssc_expression(t, t.node(node, .consequent) or { -1 })?
	alternate := unpssc_expression(t, t.node(node, .alternate) or { -1 })?
	return &UnpsscBranch{
		test:       t.node(node, .test)?
		consequent: consequent
		alternate:  alternate
	}
}

// unpssc_statements ports analyzeStatements.
fn unpssc_statements(t &estree.EsTree, statements []int) ?&UnpsscBranch {
	if statements.len == 0 {
		return none
	}
	first := statements[0]
	if t.typ(first) == .return_statement {
		return unpssc_expression(t, t.node(first, .argument)?)
	}
	if t.typ(first) != .if_statement {
		return none
	}
	consequent := unpssc_statements(t, unpssc_to_statements(t, t.node(first, .consequent)?))?
	alternate := if other := t.node(first, .alternate) {
		unpssc_statements(t, unpssc_to_statements(t, other))?
	} else {
		unpssc_statements(t, statements[1..])?
	}
	return &UnpsscBranch{
		test:       t.node(first, .test)?
		consequent: consequent
		alternate:  alternate
	}
}

// unpssc_to_statements ports toStatements.
fn unpssc_to_statements(t &estree.EsTree, node int) []int {
	return if t.typ(node) == .block_statement { t.list(node, .body) or { []int{} } } else { [node] }
}

// tests are those of the tree, the outermost first (collectTests).
fn (b &UnpsscBranch) tests() []int {
	if b.leaf >= 0 {
		return []
	}
	mut out := [b.test]
	out << b.consequent.tests()
	out << b.alternate.tests()
	return out
}

// leaves are the numbers of the tree (collectLeaves).
fn (b &UnpsscBranch) leaves() []int {
	if b.leaf >= 0 {
		return [b.leaf]
	}
	mut out := b.consequent.leaves()
	out << b.alternate.leaves()
	return out
}

// true_sign ports trueBranchSign: the sign returned when every test is true.
fn (b &UnpsscBranch) true_sign(t &estree.EsTree) int {
	return if b.leaf >= 0 { unpssc_leaf_sign(t, b.leaf) } else { b.consequent.true_sign(t) }
}

// unpssc_leaf_sign ports leafSign.
fn unpssc_leaf_sign(t &estree.EsTree, node int) int {
	value := un_static_number_value(t, node) or { return 0 }
	return if value > 0 {
		1
	} else if value < 0 {
		-1
	} else {
		0
	}
}

// unpssc_is_parameter_swap ports isParameterSwap: the same path from each of the two parameters.
fn (mut c Checker) unpssc_is_parameter_swap(t &estree.EsTree, left int, right int, first string, second string) bool {
	if un_is_type(t, left, .identifier) && un_is_type(t, right, .identifier) {
		left_name := unarrays1_name(t, left)
		right_name := unarrays1_name(t, right)
		return (left_name == first && right_name == second)
			|| (left_name == second && right_name == first)
	}
	return un_is_type(t, left, .member_expression) && un_is_type(t, right, .member_expression)
		&& c.unarrays1_same_property(t, left, right)
		&& c.unpssc_is_parameter_swap(t, t.node(left, .object) or { -1 }, t.node(right, .object) or {
			-1
		}, first, second)
}

fn unpssc_is_greater_than(t &estree.EsTree, test int) bool {
	return unarrays1_operator(t, test) in ['>', '>=']
}

// unpssc_signs_match ports branchSignsMatchSubtraction, with expectedSignForTest.
fn (mut c Checker) unpssc_signs_match(t &estree.EsTree, branch &UnpsscBranch, minuend int, subtrahend int) bool {
	if branch.leaf >= 0 {
		return true
	}
	left_is_minuend := c.un_is_same_reference(t, t.node(branch.test, .left) or { -1 }, minuend)
		&& c.un_is_same_reference(t, t.node(branch.test, .right) or { -1 }, subtrahend)
	expected := if left_is_minuend == unpssc_is_greater_than(t, branch.test) { 1 } else { -1 }
	return branch.true_sign(t) == expected
		&& c.unpssc_signs_match(t, branch.consequent, minuend, subtrahend)
		&& c.unpssc_signs_match(t, branch.alternate, minuend, subtrahend)
}

fn (mut c Checker) unpssc_is_string_or_bigint(mut ctx UnCtx, node int) bool {
	return c.unb_has_string_type(ctx.t, node, mut ctx.types)
		|| c.un_is_bigint(mut ctx, node, UnbTypeOptions{
			...unb_bigint_options()
			treat_mixed_union_as_target: true
		})
}

// unpssc_has_string_or_bigint ports hasStringOrBigIntOperands.
fn (mut c Checker) unpssc_has_string_or_bigint(mut ctx UnCtx, object int, minuend int, subtrahend int) bool {
	t := ctx.t
	if c.unpssc_is_string_or_bigint(mut ctx, minuend)
		|| c.unpssc_is_string_or_bigint(mut ctx, subtrahend) {
		return true
	}
	receiver := un_unwrap_ts_expression(t, object)
	initializer := un_unwrap_ts_expression(t, c.un_const_initializer(ctx.root, t, receiver) or {
		receiver
	})
	if !un_is_type(t, initializer, .array_expression) {
		return false
	}
	for element in t.list(initializer, .elements) or { []int{} } {
		if element >= 0 && t.typ(element) != .spread_element
			&& c.unpssc_is_string_or_bigint(mut ctx, element) {
			return true
		}
	}
	return false
}

// unpssc_can_subtract ports canUseSubtraction: strings are compared by their text, and a sort takes no
// BigInt result; the comments of the comparator would be lost.
fn (mut c Checker) unpssc_can_subtract(mut ctx UnCtx, call int, minuend int, subtrahend int) bool {
	t := ctx.t
	object := unarrays1_object(t, call)
	comparator := unarrays1_arguments(t, call)[0]
	if ctx.tokens.comments_inside(t.nodes[comparator].start, t.nodes[comparator].end).len > 0
		|| c.unb_is_target(t, object, unb_bigint_typed_array_options(), mut ctx.types) {
		return false
	}
	if t.typ(minuend) == .identifier && t.typ(subtrahend) == .identifier {
		return !c.unpssc_has_string_or_bigint(mut ctx, object, minuend, subtrahend)
	}
	return c.un_is_number(mut ctx, minuend) && c.un_is_number(mut ctx, subtrahend)
}

// unpssc_problem is what the listener does with a call of `sort()` or `toSorted()`.
fn (mut c Checker) unpssc_problem(mut ctx UnCtx, call int) ?Finding {
	t := ctx.t
	comparator := unarrays1_arguments(t, call)[0]
	if !unb_is_function(t, comparator) || unarrays1_flag(t, comparator, .async)
		|| unarrays1_flag(t, comparator, .generator) {
		return none
	}
	params := t.list(comparator, .params)?
	if params.len != 2 || params.any(t.typ(it) != .identifier) {
		return none
	}
	body := t.node(comparator, .body)?
	tree := if t.typ(body) == .block_statement {
		unpssc_statements(t, unpssc_to_statements(t, body))?
	} else {
		unpssc_expression(t, body)?
	}
	if tree.leaf >= 0 {
		return none
	}
	first := unarrays1_name(t, params[0])
	second := unarrays1_name(t, params[1])
	tests := tree.tests()
	for test in tests {
		if t.typ(test) != .binary_expression
			|| unarrays1_operator(t, test) !in ['>', '<', '>=', '<=']
			|| !c.unpssc_is_parameter_swap(t, t.node(test, .left)?, t.node(test, .right)?, first, second) {
			return none
		}
	}
	// Tests of other operands are those of a comparator with several keys.
	left := t.node(tests[0], .left)?
	right := t.node(tests[0], .right)?
	for test in tests {
		test_left := t.node(test, .left)?
		test_right := t.node(test, .right)?
		if !(c.un_is_same_reference(t, test_left, left) && c.un_is_same_reference(t, test_right, right))
			&& !(c.un_is_same_reference(t, test_left, right)
				&& c.un_is_same_reference(t, test_right, left)) {
			return none
		}
	}
	// Only a comparator that returns a positive and a negative number is a subtraction.
	signs := tree.leaves().map(unpssc_leaf_sign(t, it))
	sign := tree.true_sign(t)
	if signs.all(it <= 0) || signs.all(it >= 0) || sign == 0 {
		return none
	}
	left_is_minuend := unpssc_is_greater_than(t, tree.test) == (sign > 0)
	minuend := if left_is_minuend { left } else { right }
	subtrahend := if left_is_minuend { right } else { left }
	if !c.unpssc_signs_match(t, tree, minuend, subtrahend)
		|| c.un_should_skip_known_non_array_receiver(mut ctx, unarrays1_object(t, call)) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, comparator)
		message_id: 'prefer-simple-sort-comparator/error'
	}
	if !c.unpssc_can_subtract(mut ctx, call, minuend, subtrahend) {
		return finding
	}
	replacement := '(${first}, ${second}) => ${c.un_text(t, minuend)} - ${c.un_text(t, subtrahend)}'
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'prefer-simple-sort-comparator/suggestion'
				data:       {
					'replacement': replacement
				}
				fix:        fix_replace_range(t.nodes[comparator].start, t.nodes[comparator].end, replacement)
			},
		]
	}
}
