module rules

import estree
import time

// Port of the `unicorn/no-chained-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its suggestion.

const unncc_messages = {
	'no-chained-comparison/error':      'Comparison operators cannot be chained. The inner comparison evaluates to a boolean, which is then compared instead of the operands.'
	'no-chained-comparison/suggestion': 'Replace with `{{replacement}}`.'
}

const unncc_ordering_operators = ['<', '>', '<=', '>=']

fn unncc_is_comparison(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .binary_expression)
		&& (unconditions_operator(t, node) in unncc_ordering_operators
			|| unconditions_is_equality(t, node))
}

// unncc_is_safe ports isSafeForLogicalReplacement: an `&&` in the place of the node is not split by
// the operator around it.
fn (c &Checker) unncc_is_safe(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 || c.un_is_parenthesized(t, tokens, node) {
		return true
	}
	return t.typ(parent) !in [.binary_expression, .ts_as_expression, .ts_satisfies_expression]
		&& !(t.typ(parent) == .logical_expression && unconditions_operator(t, parent) == '??')
}

fn (mut c Checker) lint_unicorn_no_chained_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !unncc_is_comparison(t, node) {
			continue
		}
		stats.checked++
		left, right := unconditions_left(t, node), unconditions_right(t, node)
		is_left := unncc_is_comparison(t, left)
		if !is_left && !unncc_is_comparison(t, right) {
			continue
		}
		nested := if is_left { left } else { right }
		is_equality := unconditions_is_equality(t, node)
		// Comparing the result of a comparison with a boolean is intentional.
		if is_equality && c.unb_is_boolean(t, if is_left { right } else { left }, mut ctx.types)! {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-chained-comparison/error'
		}
		nested_left, nested_right := unconditions_left(t, nested), unconditions_right(t, nested)
		if !is_left || unconditions_is_equality(t, nested) != is_equality
			|| unc_boolean_literal(t, right) != none || unncc_is_comparison(t, right)
			|| unncc_is_comparison(t, nested_left) || !c.unncc_is_safe(t, tokens, node)
			|| un_has_side_effect(t, nested_right)
			|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
				c.unb_parenthesized_range(t, tokens, nested_left),
				c.unb_parenthesized_range(t, tokens, right),
			], false) {
			findings << finding
			continue
		}
		mut replacement := '${c.un_text(t, left)} && ${c.un_parenthesized_text(t, tokens, nested_right)} ${unconditions_operator(t, node)} ${c.un_parenthesized_text(t, tokens, right)}'
		if c.unb_should_add_parens_to_expression_start(t, tokens, left, node) {
			replacement = '(${replacement})'
		}
		findings << c.unarrays2_with_suggestion(finding, 'no-chained-comparison/suggestion', {
			'replacement': replacement
		}, [
			fix_replace_range(t.nodes[node].start, t.nodes[node].end, replacement),
		])
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
