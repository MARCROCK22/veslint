module rules

import time

// Port of the `unicorn/no-confusing-array-with` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const uncaw_messages = {
	'negative-index': 'Avoid using a negative index with `Array#with()`.'
	'length-index':   'Avoid using `.length` as the index in `Array#with()`.'
}

fn (mut c Checker) lint_unicorn_no_confusing_array_with(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			methods:           ['with']
			minimum_arguments: 1
			optional_call:     false
			optional_member:   false
		) {
			continue
		}
		object := unarrays1_object(t, node)
		index := unarrays1_arguments(t, node)[0]
		// getMessageId
		message_id := if uncas_is_negative_index(t, index) {
			'negative-index'
		} else if c.un_is_length_of(t, index, object) {
			'length-index'
		} else {
			continue
		}
		if c.un_should_skip_known_non_array_receiver(mut ctx, object) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, unarrays1_property(t, node))
			message_id: message_id
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
