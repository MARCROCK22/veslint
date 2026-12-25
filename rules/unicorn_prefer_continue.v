module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-continue` rule of eslint-plugin-unicorn 81.0.2, with its options, its fix
// and its suggestion.

const upcon_messages = {
	'prefer-continue/short-body':          'Prefer conditional wrapping over an early continue for a short body.'
	'prefer-continue':                     'Prefer an early continue over wrapping the remainder of the loop body in an `if` statement.'
	'prefer-continue/opposite-comparison': 'Rewrite to an early continue using the opposite comparison (changes behavior for NaN and values coerced to NaN).'
}

fn upcon_options(options []json2.Any) !UnexitsEarlyExitOptions {
	return unexits_early_exit_options(unicorn_prefer_continue, options)
}

fn (mut c Checker) lint_unicorn_prefer_continue(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := upcon_options(c.rule_options(unicorn_prefer_continue))!
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut x := c.unexits_context(root, t, tokens, abs_path)
	for loop in 0 .. t.nodes.len {
		if !unc_is_loop(t, loop) {
			continue
		}
		stats.checked++
		block := t.node(loop, .body) or { continue }
		if t.typ(block) != .block_statement {
			continue
		}
		statement := unexits_long_wrapper(t, block, options)
		if statement < 0 || upcon_consequent_exits_loop(t, statement) {
			if finding := c.unexits_short_body_problem(x, block, options, .continue_statement, 'prefer-continue/short-body') {
				findings << finding
			}
			continue
		}
		if !c.unexits_can_rewrite_to_early_exit(mut x, statement)
			|| tokens.comments_after(t.nodes[statement].end).len > 0 {
			findings << Finding{
				stmt:       c.es_tree_position(t, statement)
				message_id: 'prefer-continue'
			}
			continue
		}
		mut suggestions := []Suggestion{}
		if fix := c.unexits_opposite_comparison_fix(x, statement, 'continue') {
			suggestions << Suggestion{
				message_id: 'prefer-continue/opposite-comparison'
				fix:        fix
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, statement)
			message_id:  'prefer-continue'
			has_fix:     true
			fix:         c.unexits_early_exit_fix(x, statement, 'continue')
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upcon_consequent_exits_loop ports consequentExitsLoop: the body of the `if` ends the iteration by
// itself, so there is no rest of the loop body to flatten.
fn upcon_consequent_exits_loop(t &estree.EsTree, statement int) bool {
	consequent := t.node(statement, .consequent) or { return false }
	mut last := consequent
	if t.typ(consequent) == .block_statement {
		statements := unexits_body(t, consequent).filter(t.typ(it) != .empty_statement)
		if statements.len == 0 {
			return false
		}
		last = statements.last()
	}
	return t.typ(last) in [.return_statement, .break_statement, .continue_statement, .throw_statement]
}
