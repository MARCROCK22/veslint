module rules

import estree
import time

// Port of the `unicorn/no-unnecessary-boolean-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fix.

const unnubc_messages = {
	'no-unnecessary-boolean-comparison': 'Do not compare a boolean expression against a boolean literal.'
}

// unnubc_comparison ports getBooleanComparison and shouldNegateExpression: the side of the `===` or
// `!==` that is not the boolean literal, and whether the comparison is its negation.
fn unnubc_comparison(t &estree.EsTree, node int) ?(int, bool) {
	operator := unconditions_operator(t, node)
	if operator !in ['===', '!=='] {
		return none
	}
	left, right := t.node(node, .left)?, t.node(node, .right)?
	if value := unc_boolean_literal(t, left) {
		if unc_boolean_literal(t, right) != none {
			return none
		}
		return right, (operator == '===') != value
	}
	value := unc_boolean_literal(t, right)?
	return left, (operator == '===') != value
}

fn unnubc_is_yield(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .yield_expression)
}

fn (mut c Checker) lint_unicorn_no_unnecessary_boolean_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		expression, negate := unnubc_comparison(t, node) or { continue }
		stats.checked++
		if unc_contains_node_outside(t, expression, unnubc_is_yield, unb_is_function)
			|| !c.unb_is_boolean(t, expression, mut ctx.types)! {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-unnecessary-boolean-comparison'
		}
		if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, tokens, expression),
		], false) {
			findings << finding
			continue
		}
		fix := if negate {
			fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.unb_negated_expression_text(t,
				tokens, expression))
		} else {
			c.unc_replace_node_with_expression(t, tokens, node, expression) or {
				findings << finding
				continue
			}
		}
		findings << Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
