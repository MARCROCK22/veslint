module rules

import time

// Port of the `unicorn/no-magic-array-flat-depth` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unmafd_messages = {
	'no-magic-array-flat-depth': 'Magic number as depth is not allowed.'
}

fn (mut c Checker) lint_unicorn_no_magic_array_flat_depth(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if !un_is_method_call(t, node, methods: ['flat'], arguments_length: 1, optional_call: false) {
			continue
		}
		depth := unarrays1_arguments(t, node)[0]
		if un_static_number_value(t, depth) or { continue } == 1 {
			continue
		}
		parentheses := c.un_call_tokens(t, tokens, node) or { continue }
		if c.unb_has_non_directive_comment(tokens, UnbRange{parentheses.opening.end, parentheses.closing.start},
			[]) || c.un_should_skip_known_non_array_receiver(mut ctx, unarrays1_object(t, node)) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, depth)
			message_id: 'no-magic-array-flat-depth'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
