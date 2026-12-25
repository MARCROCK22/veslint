module rules

import estree
import time

// Port of the `unicorn/prefer-unary-minus` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fixes. It reads types to leave the BigInt values out.

const uprum_messages = {
	'prefer-unary-minus': 'Prefer the unary minus operator over {{operation}} by `-1`.'
}

// uprum_negated_operand ports getNegatedOperand; -1 for none.
fn uprum_negated_operand(t &estree.EsTree, node int) int {
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	is_left := unc_is_negative_one(t, left)
	is_right := unc_is_negative_one(t, right)
	if is_left == is_right {
		return -1
	}
	return match unternary_operator(t, node) {
		'*' {
			if is_right { left } else { right }
		}
		'/' {
			if is_right { left } else { -1 }
		}
		else {
			-1
		}
	}
}

fn (mut c Checker) lint_unicorn_prefer_unary_minus(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		stats.checked++
		operand := uprum_negated_operand(t, node)
		if operand < 0 || c.unb_is_bigint(t, operand, unb_bigint_options(), mut ctx.types) {
			continue
		}
		start, end := t.nodes[node].start, t.nodes[node].end
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-unary-minus'
			data:       {
				'operation': if unternary_operator(t, node) == '*' {
					'multiplying'
				} else {
					'dividing'
				}
			}
		}
		if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			unb_node_range(t, operand),
		], false) {
			findings << finding
			continue
		}
		text := c.un_text(t, operand)
		// `-(-y)`: a bare `--y` is a decrement.
		is_negative := t.typ(operand) == .unary_expression && unternary_operator(t, operand) == '-'
		mut replacement := if is_negative || unb_should_add_parens_to_unary_argument(t, operand) {
			'-(${text})'
		} else {
			'-${text}'
		}
		if c.unb_should_add_parens_to_unary_replacement(t, tokens, node) {
			replacement = '(${replacement})'
		}
		before := tokens.before(start, false)
		if c.unb_needs_semicolon(t, tokens, before, replacement) {
			replacement = ';${replacement}'
		} else if token := before {
			// `a-x*-1` must not become `a--x`.
			if token.end == start && c.token_text(token) == '-' {
				replacement = ' ${replacement}'
			}
		}
		mut fixes := [fix_replace_range(start, end, replacement)]
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
