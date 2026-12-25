module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-combined-guards` rule of eslint-plugin-unicorn 81.0.2, with its options
// and its fix.

const upcog_messages = {
	'prefer-combined-guards': 'Combine this guard with the previous one using `||`.'
}

struct UpcogOptions {
	check_compound_conditions    bool
	check_multi_statement_bodies bool
}

fn upcog_options(options []json2.Any) !UpcogOptions {
	o := option_object(unicorn_prefer_combined_guards, options, [
		'checkCompoundConditions',
		'checkMultiStatementBodies',
	])!
	return UpcogOptions{
		check_compound_conditions:    o.bool_value('checkCompoundConditions')!
		check_multi_statement_bodies: o.bool_value('checkMultiStatementBodies')!
	}
}

fn (mut c Checker) lint_unicorn_prefer_combined_guards(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := upcog_options(c.rule_options(unicorn_prefer_combined_guards))!
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		previous := unc_previous_node(t, node)
		if !un_is_type(t, previous, .if_statement) {
			continue
		}
		statements := c.upcog_guard_statements(root, t, node, options)
		if statements.len == 0 {
			continue
		}
		previous_statements := c.upcog_guard_statements(root, t, previous, options)
		if previous_statements.len == 0 {
			continue
		}
		exit_statement := statements.last()
		previous_exit := previous_statements.last()
		test := unexits_test(t, node)
		previous_test := unexits_test(t, previous)
		if t.typ(previous_exit) != t.typ(exit_statement)
			|| c.upcog_exit_text(t, previous_exit) != c.upcog_exit_text(t, exit_statement)
			|| c.upcog_is_exit_unsafe_to_combine(t, exit_statement)
			|| !c.upcog_can_combine_bodies(t, previous_statements, statements)
			|| (!options.check_compound_conditions && (!upcog_is_simple_condition(t, previous_test, true)
				|| !upcog_is_simple_condition(t, test, true)))
			|| !c.upcog_is_narrowing_preserved(t, previous_statements, statements, abs_path, mut stats) {
			continue
		}
		start, end := t.nodes[previous].start, t.nodes[node].end
		// No fix for comments that describe distinct exit reasons.
		leading := tokens.comments_before(start)
		comments_start := if leading.len > 0 { leading[0].start } else { start }
		has_fix := !un_has_comment_in_range(tokens, comments_start, end)
		mut fix := Fix{}
		if has_fix {
			consequent := t.node(node, .consequent) or { continue }
			closing := tokens.before(t.nodes[consequent].start, false) or { continue }
			left := c.upcog_condition_text(t, tokens, previous_test)
			right := c.upcog_condition_text(t, tokens, test)
			fix = fix_replace_range(start, end, 'if (${left} || ${right})' + c.src[closing.end..end])
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-combined-guards'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upcog_is_simple_condition ports isSimpleCondition.
fn upcog_is_simple_condition(t &estree.EsTree, from int, allow_logical_or bool) bool {
	node := un_unwrap_ts_expression(t, from)
	return match t.typ(node) {
		.logical_expression {
			allow_logical_or && (t.string_of(node, .operator) or { '' }) == '||'
				&& upcog_is_simple_condition(t, t.node(node, .left) or { return false }, true)
				&& upcog_is_simple_condition(t, t.node(node, .right) or { return false }, true)
		}
		.unary_expression, .await_expression {
			upcog_is_simple_condition(t, t.node(node, .argument) or { return false }, false)
		}
		.conditional_expression, .assignment_expression, .sequence_expression,
		.arrow_function_expression, .yield_expression {
			false
		}
		else {
			true
		}
	}
}

// upcog_guard_statements ports getGuardStatements: the statements of an `if` without `else` that ends
// with an exit, none of them for any other node.
fn (mut c Checker) upcog_guard_statements(root C.vt_node, t &estree.EsTree, node int, options UpcogOptions) []int {
	if t.node(node, .alternate) != none {
		return []
	}
	statements := unexits_statements(t, t.node(node, .consequent) or { return [] })
	if statements.len == 0 || (statements.len > 1 && !options.check_multi_statement_bodies) {
		return []
	}
	last := statements.last()
	if t.typ(last) in [.return_statement, .throw_statement, .break_statement, .continue_statement] {
		return statements
	}
	if t.typ(last) == .expression_statement {
		expression := t.node(last, .expression) or { return [] }
		if t.typ(expression) == .call_expression && c.unexits_is_exit_call_shape(root, t, expression) {
			return statements
		}
	}
	return []
}

// upcog_exit_text ports getExitText.
fn (c &Checker) upcog_exit_text(t &estree.EsTree, node int) string {
	for key in [estree.Key.expression, .argument, .label] {
		if value := t.node(node, key) {
			return c.un_text(t, value)
		}
	}
	return ''
}

fn upcog_is_untyped_reference(t &estree.EsTree, node int) bool {
	return (un_is_reference_identifier(t, node)
		&& !un_is_type(t, t.nodes[node].parent, .ts_type_reference))
		|| t.typ(node) in [.this_expression, .super, .jsx_identifier, .jsx_member_expression]
}

// upcog_is_exit_unsafe_to_combine ports isExitUnsafeToCombine.
fn (c &Checker) upcog_is_exit_unsafe_to_combine(t &estree.EsTree, node int) bool {
	expressions := if t.typ(node) == .expression_statement {
		t.list(t.node(node, .expression) or { return false }, .arguments) or { []int{} }
	} else if argument := t.node(node, .argument) {
		[argument]
	} else {
		[]int{}
	}
	for expression in expressions {
		if unb_contains_type(t, expression, [.tagged_template_expression])
			|| (!c.scope_setup.type_information
				&& unc_contains_node(t, expression, upcog_is_untyped_reference)) {
			return true
		}
	}
	return false
}

// upcog_can_combine_bodies ports canCombineBodies.
fn (c &Checker) upcog_can_combine_bodies(t &estree.EsTree, previous []int, statements []int) bool {
	if previous.len != statements.len {
		return false
	}
	for i, statement in statements[..statements.len - 1] {
		if c.un_text(t, statement) != c.un_text(t, previous[i])
			|| unb_contains_type(t, statement, [.tagged_template_expression]) {
			return false
		}
	}
	return true
}

// upcog_typed_references are the nodes TypeScript can narrow and the ones at their place in the
// previous body (the two have the same text), in the order of hasSameReferenceTypes.
fn upcog_typed_references(t &estree.EsTree, previous int, node int, mut pairs [][]int) {
	if un_is_reference_identifier(t, node)
		|| t.typ(node) in [.member_expression, .this_expression, .jsx_member_expression]
		|| (t.typ(node) == .jsx_identifier
			&& !un_is_type(t, t.nodes[node].parent, .jsx_attribute)) {
		pairs << [previous, node]
	}
	previous_children := t.children(previous)
	for i, child in t.children(node) {
		if i < previous_children.len {
			upcog_typed_references(t, previous_children[i], child, mut pairs)
		}
	}
}

// upcog_is_narrowing_preserved ports isNarrowingPreserved: with types, every reference has the same
// type in both bodies; without them, only bodies of one statement.
fn (mut c Checker) upcog_is_narrowing_preserved(t &estree.EsTree, previous []int, statements []int, abs_path string, mut stats Stats) bool {
	if !c.scope_setup.type_information {
		return statements.len == 1
	}
	mut pairs := [][]int{}
	for i, statement in statements {
		upcog_typed_references(t, previous[i], statement, mut pairs)
	}
	mut nodes := []C.vt_node{}
	for pair in pairs {
		for node in pair {
			nodes << t.ts_node(node) or { continue }
		}
	}
	if nodes.len == 0 {
		return true
	}
	c.resolve_node_types(nodes, abs_path, mut stats) or { return true }
	for pair in pairs {
		left := c.node_type(t.ts_node(pair[0]) or { continue }) or { continue }
		right := c.node_type(t.ts_node(pair[1]) or { continue }) or { continue }
		if left.id != right.id {
			return false
		}
	}
	return true
}

// upcog_condition_text ports getConditionText.
fn (c &Checker) upcog_condition_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	if un_is_ts_expression_wrapper(t, node) && !c.un_is_parenthesized(t, tokens, node) {
		return '(' + c.un_text(t, node) + ')'
	}
	return c.unb_logical_child_text(t, tokens, node, '||')
}
