module rules

import json2
import time

// Port of the `unicorn/prefer-early-return` rule of eslint-plugin-unicorn 81.0.2, with its options, its
// fix and its suggestions.

const upear_messages = {
	'prefer-early-return/short-body':          'Prefer conditional wrapping over an early return for a short body.'
	'prefer-early-return':                     'Prefer an early return over wrapping the remainder of the function body in an `if` statement.'
	'prefer-early-return/suggestion':          'Rewrite to an early return.'
	'prefer-early-return/opposite-comparison': 'Rewrite to an early return using the opposite comparison (changes behavior for NaN and values coerced to NaN).'
}

fn upear_options(options []json2.Any) !UnexitsEarlyExitOptions {
	return unexits_early_exit_options(unicorn_prefer_early_return, options)
}

fn (mut c Checker) lint_unicorn_prefer_early_return(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := upear_options(c.rule_options(unicorn_prefer_early_return))!
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut x := c.unexits_context(root, t, tokens, abs_path)
	for function in 0 .. t.nodes.len {
		if !unb_is_function(t, function) || c.svelte_wrapper_function(t, function) {
			continue
		}
		stats.checked++
		block := t.node(function, .body) or { continue }
		if t.typ(block) != .block_statement {
			continue
		}
		statement := unexits_long_wrapper(t, block, options)
		if statement < 0 {
			if finding := c.unexits_short_body_problem(x, block, options, .return_statement, 'prefer-early-return/short-body') {
				findings << finding
			}
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, statement)
			message_id: 'prefer-early-return'
		}
		if c.unexits_can_rewrite_to_early_exit(mut x, statement) {
			fix := c.unexits_early_exit_fix(x, statement, 'return')
			if tokens.comments_after(t.nodes[statement].end).len > 0 {
				finding = Finding{
					...finding
					suggestions: [
						Suggestion{
							message_id: 'prefer-early-return/suggestion'
							fix:        fix
						},
					]
				}
			} else {
				mut suggestions := []Suggestion{}
				if opposite := c.unexits_opposite_comparison_fix(x, statement, 'return') {
					suggestions << Suggestion{
						message_id: 'prefer-early-return/opposite-comparison'
						fix:        opposite
					}
				}
				finding = Finding{
					...finding
					has_fix:     true
					fix:         fix
					suggestions: suggestions
				}
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
