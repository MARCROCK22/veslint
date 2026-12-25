module rules

import time

// Port of the `unicorn/no-array-front-mutation` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unafm_messages = {
	'no-array-front-mutation': 'Avoid front-of-array mutation with `Array#{{method}}()`.'
}

const unafm_ignored_unshift_callees = ['stream.unshift', 'this.unshift', 'this.stream.unshift',
	'process.stdin.unshift', 'process.stdout.unshift', 'process.stderr.unshift']

fn (mut c Checker) lint_unicorn_no_array_front_mutation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:       ['shift', 'unshift']
			optional_call: false
			computed:      false
		) {
			continue
		}
		property := unarrays1_property(t, node)
		method := unarrays1_name(t, property)
		if (method == 'unshift' && un_is_node_matches(t, t.node(node, .callee) or { continue },
			unafm_ignored_unshift_callees))
			|| c.un_should_skip_known_non_array_receiver(mut ctx, unarrays1_object(t, node)) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'no-array-front-mutation'
			data:       {
				'method': method
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
