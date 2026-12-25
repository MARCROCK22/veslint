module rules

import estree
import math
import time

// Port of the `unicorn/no-subtraction-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const unnsc_messages = {
	'no-subtraction-comparison/error':      'Prefer comparing the values directly over comparing the difference with `0`.'
	'no-subtraction-comparison/suggestion': 'Replace with `{{replacement}}`.'
}

fn unnsc_is_subtraction(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .binary_expression) && unconditions_operator(t, node) == '-'
}

// unnsc_is_finite ports isFiniteStaticNumber.
fn (mut c Checker) unnsc_is_finite(mut ctx UnCtx, node int) bool {
	value := c.un_static_value_for_control_flow(mut ctx, node) or { return false }
	return value.value.kind == .number_ && !math.is_nan(value.value.number)
		&& !math.is_inf(value.value.number, 0)
}

fn (mut c Checker) lint_unicorn_no_subtraction_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		mut operator := unconditions_operator(t, node)
		if operator !in ['>', '>=', '<', '<=', '===', '!==', '==', '!='] {
			continue
		}
		stats.checked++
		mut subtraction := unconditions_left(t, node)
		if !unb_is_number_literal_of(t, unconditions_right(t, node), 0)
			|| !unnsc_is_subtraction(t, subtraction) {
			subtraction = unconditions_right(t, node)
			if !unb_is_number_literal_of(t, unconditions_left(t, node), 0)
				|| !unnsc_is_subtraction(t, subtraction) {
				continue
			}
			operator = unconditions_flip(operator)
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-subtraction-comparison/error'
		}
		left, right := unconditions_left(t, subtraction), unconditions_right(t, subtraction)
		range := unb_node_range(t, node)
		if c.unb_would_remove_comments(tokens, range, [
			c.unb_parenthesized_range(t, tokens, left),
			c.unb_parenthesized_range(t, tokens, right),
		], false) {
			findings << finding
			continue
		}
		mut replacement := '${c.un_parenthesized_text(t, tokens, left)} ${operator} ${c.un_parenthesized_text(t, tokens, right)}'
		if !c.un_is_parenthesized(t, tokens, left)
			&& c.unb_should_add_parens_to_expression_start(t, tokens, left, node) {
			replacement = '(${replacement})'
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		semicolon := if c.unb_needs_semicolon(t, tokens, tokens.before(range.start, false), replacement) {
			';'
		} else {
			''
		}
		fixes << fix_replace_range(range.start, range.end, semicolon + replacement)
		can_autofix := if operator in ['>', '<'] {
			c.un_is_number(mut ctx, left) && c.un_is_number(mut ctx, right)
		} else {
			c.unnsc_is_finite(mut ctx, left) && c.unnsc_is_finite(mut ctx, right)
		}
		findings << if can_autofix {
			c.unarrays2_with_fixes(finding, fixes)
		} else {
			c.unarrays2_with_suggestion(finding, 'no-subtraction-comparison/suggestion', {
				'replacement': replacement
			}, fixes)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
