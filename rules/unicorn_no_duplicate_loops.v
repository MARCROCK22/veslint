module rules

import time

// Port of the `unicorn/no-duplicate-loops` rule of eslint-plugin-unicorn 81.0.2 (it has no options). It
// reads types through the type checkers of utils/type-helpers.js, for the receiver of the call.

const undl_messages = {
	'no-duplicate-loops': 'Do not use `.{{method}}()` directly in a `{{loopKind}}` loop header. It creates an intermediate array before the loop.'
}

fn (mut c Checker) lint_unicorn_no_duplicate_loops(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .for_of_statement {
			continue
		}
		stats.checked++
		right := unuita_unwrap(t, t.node(node, .right) or { continue })
		if !c.unarrays2_is_array_iteration_call(mut ctx, right) {
			continue
		}
		property := unarrays2_property(t, right)
		findings << Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'no-duplicate-loops'
			data:       {
				'loopKind': if t.flag(node, .await_) or { false } {
					'for await…of'
				} else {
					'for…of'
				}
				'method':   upsp_name(t, property)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
