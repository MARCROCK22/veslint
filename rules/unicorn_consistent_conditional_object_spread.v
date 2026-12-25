module rules

import estree
import time
import x.json2

// Port of the `unicorn/consistent-conditional-object-spread` rule of eslint-plugin-unicorn 81.0.2, with
// its option (`logical` or `ternary`) and its fixes.

const unccos_messages = {
	'consistent-conditional-object-spread': 'Prefer {{expectedStyle}} conditional object spreads.'
	'unnecessary-boolean-cast':             'Unnecessary boolean cast. A falsy value spreads nothing.'
}

fn unccos_options(options []json2.Any) !string {
	if options.len == 0 {
		return 'logical'
	}
	value := options[0]
	if value is string && value in ['logical', 'ternary'] {
		return value
	}
	return error('the option of `${unicorn_consistent_conditional_object_spread}` must be one of: logical, ternary')
}

// unccos_is_empty_branch ports isEmptySpreadBranch: `{}`, `undefined` and `null` spread nothing.
fn (mut c Checker) unccos_is_empty_branch(root C.vt_node, t &estree.EsTree, node int) bool {
	return un_is_empty_object(t, node)
		|| (un_is_undefined(t, node) && c.unb_is_global_identifier(root, t, node))
		|| c.unb_is_null_literal(t, node)
}

// unccos_is_object_spread_argument ports isObjectSpreadArgument.
fn unccos_is_object_spread_argument(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .spread_element)
		&& un_is_type(t, t.nodes[parent].parent, .object_expression)
}

// unccos_negated_argument is `x` of `!x`, -1 for anything else.
fn unccos_negated_argument(t &estree.EsTree, node int) int {
	return if un_is_type(t, node, .unary_expression) && (t.string_of(node, .operator) or { '' }) == '!' {
		t.node(node, .argument) or { -1 }
	} else {
		-1
	}
}

// unccos_with_fix is the finding with the replacement of the node, unless it would lose a comment that
// is not in the nodes it keeps.
fn (c &Checker) unccos_with_fix(t &estree.EsTree, tokens &SourceTokens, finding Finding, node int, kept []int, text string) Finding {
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), kept.map(c.unb_parenthesized_range(t,
		tokens, it)), false) {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     unarrays2_replace(t, node, text)
	}
}

// unccos_conditional_problem ports getConditionalExpressionProblem.
fn (mut c Checker) unccos_conditional_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	test := t.node(node, .test)?
	consequent := t.node(node, .consequent)?
	alternate := t.node(node, .alternate)?
	is_alternate_empty := c.unccos_is_empty_branch(root, t, alternate)
	if is_alternate_empty == c.unccos_is_empty_branch(root, t, consequent) {
		return none
	}
	kept := if is_alternate_empty { consequent } else { alternate }
	negated := unccos_negated_argument(t, test)
	// `{...(foo ? foo : {})}` is `{...foo}`.
	if is_alternate_empty {
		if c.unb_is_same_node(t, test, kept) {
			return none
		}
	} else if negated >= 0 && c.unb_is_same_node(t, negated, kept) {
		return none
	}
	if nullish_test := c.unb_nullish_test(t, test) {
		if nullish_test.is_true_when_nullish != is_alternate_empty
			&& c.unb_is_same_node(t, nullish_test.reference, kept) {
			return none
		}
	}
	test_text := if is_alternate_empty {
		c.unb_logical_child_text(t, tokens, test, '&&')
	} else if negated >= 0 {
		c.unb_logical_child_text(t, tokens, negated, '&&')
	} else {
		c.unb_negated_expression_text(t, tokens, test)
	}
	preserved_test := if !is_alternate_empty && negated >= 0 { negated } else { test }
	return c.unccos_with_fix(t, tokens, Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'consistent-conditional-object-spread'
		data:       {
			'expectedStyle': 'logical'
		}
	}, node, [preserved_test, kept], '${test_text} && ${c.unb_logical_child_text(t, tokens, kept, '&&')}')
}

// unccos_logical_problem ports getLogicalExpressionProblem.
fn (mut c Checker) unccos_logical_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	if t.string_of(node, .operator)? != '&&' || c.unccos_is_empty_branch(root, t, right)
		|| c.unb_is_same_node(t, left, right) {
		return none
	}
	if nullish_test := c.unb_nullish_test(t, left) {
		if !nullish_test.is_true_when_nullish
			&& c.unb_is_same_node(t, nullish_test.reference, right) {
			return none
		}
	}
	return c.unccos_with_fix(t, tokens, Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'consistent-conditional-object-spread'
		data:       {
			'expectedStyle': 'ternary'
		}
	}, node, [left, right], '${c.unb_conditional_child_text(t, tokens, left)} ? ${c.unb_conditional_child_text(t, tokens, right)} : {}')
}

// unccos_cast_problem ports getBooleanCastProblem: `!!foo` or `Boolean(foo)` as an operand.
fn (mut c Checker) unccos_cast_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, cast int) ?Finding {
	mut argument := unccos_negated_argument(t, unccos_negated_argument(t, cast))
	if argument < 0 {
		if !c.unb_is_global_boolean_call(root, t, cast) {
			return none
		}
		argument = un_argument_at(t, cast, 0)
	}
	return c.unccos_with_fix(t, tokens, Finding{
		stmt:       c.es_tree_position(t, cast)
		message_id: 'unnecessary-boolean-cast'
	}, cast, [argument], c.unb_logical_child_text(t, tokens, argument, '&&'))
}

fn (mut c Checker) lint_unicorn_consistent_conditional_object_spread(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	is_ternary := unccos_options(c.rule_options(unicorn_consistent_conditional_object_spread))! == 'ternary'
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.conditional_expression, .logical_expression]
			|| !unccos_is_object_spread_argument(t, node) {
			continue
		}
		stats.checked++
		if is_ternary {
			if typ == .logical_expression {
				if finding := c.unccos_logical_problem(root, t, tokens, node) {
					findings << finding
				}
			}
			continue
		}
		if typ == .conditional_expression {
			if finding := c.unccos_conditional_problem(root, t, tokens, node) {
				findings << finding
			}
			continue
		}
		// getBooleanCastProblems: every operand but the last one only gives a falsy value.
		if (t.string_of(node, .operator) or { '' }) != '&&' {
			continue
		}
		mut left := t.node(node, .left) or { continue }
		for left >= 0 {
			is_and := t.typ(left) == .logical_expression
				&& (t.string_of(left, .operator) or { '' }) == '&&'
			operand := if is_and { t.node(left, .right) or { -1 } } else { left }
			if finding := c.unccos_cast_problem(root, t, tokens, operand) {
				findings << finding
			}
			left = if is_and { t.node(left, .left) or { -1 } } else { -1 }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
