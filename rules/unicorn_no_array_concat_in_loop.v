module rules

import time

// Port of the `unicorn/no-array-concat-in-loop` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options). What it reports (getArrayConcatInLoop) is in unicorn_prefer_spread.v, which leaves it.

const unacil_messages = {
	'no-array-concat-in-loop': 'Do not use `Array#concat()` to accumulate an array in a loop.'
}

fn (mut c Checker) lint_unicorn_no_array_concat_in_loop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .assignment_expression {
			continue
		}
		stats.checked++
		call := un_unwrap_ts_expression(t, t.node(node, .right) or { continue })
		if !c.upsp_is_array_concat_in_loop_call(mut ctx, call) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, unarrays1_property(t, call))
			message_id: 'no-array-concat-in-loop'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
