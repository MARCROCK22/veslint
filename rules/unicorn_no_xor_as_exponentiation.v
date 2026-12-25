module rules

import estree
import time

// Port of the `unicorn/no-xor-as-exponentiation` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const unxae_messages = {
	'no-xor-as-exponentiation/error':      'Unexpected bitwise XOR operator `^`. Did you mean the exponentiation operator `**`?'
	'no-xor-as-exponentiation/suggestion': 'Replace `^` with `**`.'
}

// unxae_is_decimal_integer ports isDecimalIntegerNode.
fn unxae_is_decimal_integer(t &estree.EsTree, node int) bool {
	return unc_is_numeric_literal(t, node) && un_is_decimal_integer(un_raw(t, node))
}

fn (mut c Checker) lint_unicorn_no_xor_as_exponentiation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		stats.checked++
		if unternary_operator(t, node) != '^'
			|| !unxae_is_decimal_integer(t, unternary_node(t, node, .left))
			|| !unxae_is_decimal_integer(t, unternary_node(t, node, .right)) {
			continue
		}
		token := c.unternary_operator_token(t, tokens, node, '^') or { continue }
		findings << Finding{
			stmt:        c.position_range(token.start, token.end)
			message_id:  'no-xor-as-exponentiation/error'
			suggestions: [
				Suggestion{
					message_id: 'no-xor-as-exponentiation/suggestion'
					fix:        fix_replace_range(token.start, token.end, '**')
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
