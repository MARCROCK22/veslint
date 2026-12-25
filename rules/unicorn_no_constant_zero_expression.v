module rules

import time

// Port of the `unicorn/no-constant-zero-expression` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unncze_messages = {
	'no-constant-zero-expression/error':      'This operation always evaluates to `0` (or `-0`/`NaN`), which is likely a mistake.'
	'no-constant-zero-expression/suggestion': 'Replace this expression with `0`.'
}

fn (mut c Checker) lint_unicorn_no_constant_zero_expression(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		operator := unconditions_operator(t, node)
		if operator !in ['*', '&', '/'] {
			continue
		}
		stats.checked++
		// `x / 0` is not zero.
		if !unb_is_number_literal_of(t, unconditions_left(t, node), 0) && (operator == '/'
			|| !unb_is_number_literal_of(t, unconditions_right(t, node), 0)) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-constant-zero-expression/error'
		}
		start, end := t.nodes[node].start, t.nodes[node].end
		value := c.un_static_value_for_control_flow(mut ctx, node) or {
			findings << finding
			continue
		}
		if value.value.kind != .number_ || !un_js_object_is(value.value.number, 0)
			|| tokens.comments_inside(start, end).len > 0 {
			findings << finding
			continue
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		fixes << fix_replace_range(start, end, '0')
		findings << c.unarrays2_with_suggestion(finding, 'no-constant-zero-expression/suggestion', map[string]string{},
			fixes)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
