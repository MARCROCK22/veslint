module rules

import estree
import time

// Port of the `unicorn/no-double-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its suggestion.

const unndc_messages = {
	'no-double-comparison':            'These comparisons can be simplified to `{{replacement}}`.'
	'no-double-comparison/suggestion': 'Replace with `{{replacement}}`.'
}

// unndc_reduction is the operator of two comparisons of the same operands joined by `&&` or `||`, ''
// for none.
fn unndc_reduction(logical string, left string, right string) string {
	first, second := if left < right { left, right } else { right, left }
	return match '${logical} ${first} ${second}' {
		'|| < ===' { '<=' }
		'|| === >' { '>=' }
		'|| < >' { '!==' }
		'&& <= >=' { '===' }
		'&& !== <=' { '<' }
		'&& !== >=' { '>' }
		else { '' }
	}
}

// unndc_is_comparison ports isComparison.
fn unndc_is_comparison(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .binary_expression)
		&& unconditions_operator(t, node) in ['<', '<=', '>', '>=', '===', '!==']
		&& !unuu_contains_optional_chain(t, node)
}

// unndc_is_regexp ports isRegExpValue: `<=` compares the primitive value of an object, `===` does not.
fn (mut c Checker) unndc_is_regexp(mut ctx UnCtx, node int) bool {
	value := c.un_static_value_for_control_flow(mut ctx, node) or { return false }
	return value.value.kind == .regexp_
}

fn (mut c Checker) lint_unicorn_no_double_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !un_is_logical(t, node) {
			continue
		}
		stats.checked++
		left := un_unwrap_ts_expression(t, unconditions_left(t, node))
		right := un_unwrap_ts_expression(t, unconditions_right(t, node))
		if !unndc_is_comparison(t, left) || !unndc_is_comparison(t, right) {
			continue
		}
		left_left, left_right := unconditions_left(t, left), unconditions_right(t, left)
		right_left, right_right := unconditions_left(t, right), unconditions_right(t, right)
		mut right_operator := unconditions_operator(t, right)
		if !c.ups_is_same(t, left_left, right_left) || !c.ups_is_same(t, left_right, right_right) {
			if !c.ups_is_same(t, left_left, right_right) || !c.ups_is_same(t, left_right, right_left) {
				continue
			}
			right_operator = unconditions_flip(right_operator)
		}
		operator := unndc_reduction(unconditions_operator(t, node), unconditions_operator(t, left),
			right_operator)
		if operator == '' || c.unndc_is_regexp(mut ctx, left_left)
			|| c.unndc_is_regexp(mut ctx, left_right) {
			continue
		}
		replacement := '${c.un_parenthesized_text(t, tokens, left_left)} ${operator} ${c.unc_comparison_operand_text(t, tokens, left_right, operator)}'
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-double-comparison'
			data:       {
				'replacement': replacement
			}
		}
		range := unb_node_range(t, node)
		if c.unb_would_remove_comments(tokens, range, [
			c.unb_parenthesized_range(t, tokens, left_left),
			c.unb_parenthesized_range(t, tokens, left_right),
		], false) {
			findings << finding
			continue
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		semicolon := if c.unb_needs_semicolon(t, tokens, tokens.before(range.start, false), replacement) {
			';'
		} else {
			''
		}
		fixes << fix_replace_range(range.start, range.end, semicolon + replacement)
		findings << c.unarrays2_with_suggestion(finding, 'no-double-comparison/suggestion',
			finding.data, fixes)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
