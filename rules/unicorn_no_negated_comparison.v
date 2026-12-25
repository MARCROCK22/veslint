module rules

import estree
import json2
import time

// Port of the `unicorn/no-negated-comparison` rule of eslint-plugin-unicorn 81.0.2, with its option and
// its fix.

const unnnc_messages = {
	'no-negated-comparison/error':         'Prefer the opposite comparison instead of negating the whole comparison.'
	'no-negated-comparison/logical-error': 'Prefer the opposite comparisons instead of negating the whole logical expression.'
}

// unnnc_options is the option `checkLogicalExpressions`.
fn unnnc_options(options []json2.Any) !bool {
	o := option_object(unicorn_no_negated_comparison, options, ['checkLogicalExpressions'])!
	return o.bool_value('checkLogicalExpressions')!
}

// unnnc_only_equality ports containsOnlyEqualityComparisons.
fn unnnc_only_equality(t &estree.EsTree, node int) bool {
	return unconditions_is_equality(t, node) || (un_is_logical(t, node)
		&& unnnc_only_equality(t, unconditions_left(t, node))
		&& unnnc_only_equality(t, unconditions_right(t, node)))
}

// unnnc_same_line_as_bang: what follows the `!` is on its line.
fn unnnc_same_line_as_bang(t &estree.EsTree, tokens &SourceTokens, negation int) bool {
	start := t.nodes[negation].start
	after := tokens.after(start + 1, false) or { return true }
	return un_same_line(t, start, after.start)
}

// unnnc_parent_to_parenthesize ports getParentToParenthesize: the `return` or `throw` that would end at
// its line without the `!`, -1 for none.
fn (c &Checker) unnnc_parent_to_parenthesize(t &estree.EsTree, tokens &SourceTokens, negation int) int {
	parent := c.unb_unparenthesized_keyword_argument_parent(t, tokens, negation)
	return if unc_is_return_or_throw(t, parent) && !unnnc_same_line_as_bang(t, tokens, negation) {
		parent
	} else {
		-1
	}
}

// unnnc_fixes ports fix: the comparison with the opposite operator, without the `!`.
fn (c &Checker) unnnc_fixes(t &estree.EsTree, tokens &SourceTokens, negation int, comparison int) []Fix {
	start := t.nodes[negation].start
	operator := c.unconditions_operator_token(t, tokens, comparison) or { return [] }
	to_parenthesize := c.unnnc_parent_to_parenthesize(t, tokens, negation)
	mut fixes := []Fix{}
	if to_parenthesize < 0 {
		fixes << c.unb_fix_space_around_keyword(t, tokens, negation)
	}
	fixes << fix_remove_range(start, start + 1)
	if token := tokens.after(start + 1, true) {
		if token.kind == .block_comment && token.end < c.src.len && c.src[token.end] == `(` {
			fixes << fix_insert_at(token.end, ' ')
		}
	}
	parent := t.nodes[negation].parent
	keep := (parent >= 0
		&& t.typ(parent) in [.await_expression, .binary_expression, .spread_element, .ts_as_expression,
			.ts_non_null_expression, .ts_satisfies_expression, .ts_type_assertion, .unary_expression,
			.yield_expression]
		&& !c.un_is_parenthesized(t, tokens, negation))
		|| c.unb_should_add_parens_to_expression_start(t, tokens, comparison, negation)
	if !keep {
		fixes << c.un_remove_parentheses(t, tokens, comparison)
	}
	fixes << fix_replace_range(operator.start, operator.end, unconditions_negated_equality(unconditions_operator(t,
		comparison)))
	if to_parenthesize >= 0 {
		fixes << c.un_add_parens_to_return_or_throw(t, tokens, to_parenthesize)
		return fixes
	}
	// The expression starts with the parenthesis when it stays.
	mut first := '('
	if !keep {
		token := un_first_token(t, tokens, comparison, 0) or { return fixes }
		first = c.token_text(token)
	}
	if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), first) {
		fixes << fix_insert_at(start, ';')
	}
	return fixes
}

// unnnc_logical_text ports getFixedLogicalExpressionText.
fn (c &Checker) unnnc_logical_text(t &estree.EsTree, tokens &SourceTokens, node int, parent_operator string) string {
	if unconditions_is_equality(t, node) {
		return c.unconditions_with_operator(t, tokens, node, unconditions_negated_equality(unconditions_operator(t,
			node)))
	}
	operator := unconditions_negated_logical(unconditions_operator(t, node))
	left := c.unnnc_logical_text(t, tokens, unconditions_left(t, node), operator)
	right := c.unnnc_logical_text(t, tokens, unconditions_right(t, node), operator)
	text := '${left} ${operator} ${right}'
	needs_parens := parent_operator != '' && operator != parent_operator
		&& (operator == '||' || c.un_is_parenthesized(t, tokens, node))
	return if needs_parens { '(${text})' } else { text }
}

// unnnc_logical_fixes ports fixLogical.
fn (c &Checker) unnnc_logical_fixes(t &estree.EsTree, tokens &SourceTokens, negation int, logical int) []Fix {
	start := t.nodes[negation].start
	after := tokens.after(start + 1, false) or { return [] }
	to_parenthesize := c.unnnc_parent_to_parenthesize(t, tokens, negation)
	mut fixes := []Fix{}
	if to_parenthesize < 0 {
		fixes << c.unb_fix_space_around_keyword(t, tokens, negation)
	}
	fixes << fix_remove_range(start, start + 1)
	fixes << fix_replace_range(t.nodes[logical].start, t.nodes[logical].end, c.unnnc_logical_text(t,
		tokens, logical, ''))
	if to_parenthesize >= 0 {
		fixes << c.un_add_parens_to_return_or_throw(t, tokens, to_parenthesize)
	} else if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), c.token_text(after)) {
		fixes << fix_insert_at(start, ';')
	}
	return fixes
}

fn (mut c Checker) lint_unicorn_no_negated_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	check_logical := unnnc_options(c.rule_options(unicorn_no_negated_comparison))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !un_is_logic_not(t, node) || un_is_logic_not(t, t.nodes[node].parent) {
			continue
		}
		stats.checked++
		argument := t.node(node, .argument) or { continue }
		is_comparison := unconditions_is_equality(t, argument)
		if !is_comparison && (!check_logical || t.typ(argument) != .logical_expression
			|| !unnnc_only_equality(t, argument)) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if is_comparison {
				'no-negated-comparison/error'
			} else {
				'no-negated-comparison/logical-error'
			}
		}
		// Without the `!`, a `yield` would end at its line.
		can_remove := !un_is_type(t, c.unb_unparenthesized_keyword_argument_parent(t, tokens, node),
			.yield_expression) || unnnc_same_line_as_bang(t, tokens, node)
		if !can_remove || (!is_comparison
			&& tokens.comments_inside(t.nodes[argument].start, t.nodes[argument].end).len > 0) {
			findings << finding
			continue
		}
		findings << c.unarrays2_with_fixes(finding, if is_comparison {
			c.unnnc_fixes(t, tokens, node, argument)
		} else {
			c.unnnc_logical_fixes(t, tokens, node, argument)
		})
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
