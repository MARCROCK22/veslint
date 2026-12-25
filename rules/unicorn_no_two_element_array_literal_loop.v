module rules

import time

// Port of the `unicorn/no-two-element-array-literal-loop` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options and no fix).

const unteal_messages = {
	'no-two-element-array-literal-loop': 'Write the two operations directly.'
}

fn (mut c Checker) lint_unicorn_no_two_element_array_literal_loop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .for_of_statement {
			continue
		}
		stats.checked++
		right := t.node(node, .right) or { continue }
		if unarrays1_flag(t, node, .await_)
			|| unc_is_using_declaration(t, t.node(node, .left) or { continue }) {
			continue
		}
		iterable := unuita_unwrap(t, right)
		if !un_is_type(t, iterable, .array_expression) {
			continue
		}
		elements := t.list(iterable, .elements) or { continue }
		if elements.len != 2 || elements.any(it < 0 || t.typ(it) == .spread_element)
			|| upsp_only_expression(t, t.node(node, .body) or { continue }) < 0 {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, right)
			message_id: 'no-two-element-array-literal-loop'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
