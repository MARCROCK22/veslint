module rules

import time

// Port of the `unicorn/no-misrefactored-assignment` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const unmra_messages = {
	'no-misrefactored-assignment/error':      '`{{target}}` is duplicated in the right-hand side, which is likely a refactoring mistake.'
	'no-misrefactored-assignment/suggestion': 'Remove the duplicated `{{target}}`.'
}

// With these operators the target can be either operand: `a += a + b` and `a += b + a`.
const unmra_commutative = ['+', '*', '&', '|', '^']

fn (mut c Checker) lint_unicorn_no_misrefactored_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .assignment_expression {
			continue
		}
		stats.checked++
		left := t.node(node, .left) or { continue }
		right := t.node(node, .right) or { continue }
		operator := unb_arithmetic_or_bitwise_operator(t, node)
		if operator == '' || t.typ(right) != .binary_expression
			|| unternary_operator(t, right) != operator {
			continue
		}
		right_left := unternary_node(t, right, .left)
		right_right := unternary_node(t, right, .right)
		mut kept := -1
		if c.unb_is_same_reference(t, left, right_left) {
			kept = right_right
		} else if operator in unmra_commutative && c.unb_is_same_reference(t, left, right_right) {
			kept = right_left
		} else {
			continue
		}
		data := {
			'target': c.un_text(t, left)
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-misrefactored-assignment/error'
			data:       data
		}
		// The parentheses of the kept operand stay when they are needed to keep its grouping.
		kept_range := if unb_precedence(t, kept) < unb_precedence_addition {
			c.unb_parenthesized_range(t, tokens, kept)
		} else {
			unb_node_range(t, kept)
		}
		if c.unb_would_remove_comments(tokens, unb_node_range(t, right), [kept_range], false) {
			findings << finding
			continue
		}
		findings << Finding{
			...finding
			suggestions: [
				Suggestion{
					message_id: 'no-misrefactored-assignment/suggestion'
					data:       data
					fix:        fix_replace_range(t.nodes[right].start, t.nodes[right].end,
						c.src[kept_range.start..kept_range.end])
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
