module rules

import time

// Port of the `unicorn/no-global-object-property-assignment` rule of eslint-plugin-unicorn 81.0.2:
// `globalThis.foo = …`.

const ungop_messages = {
	'no-global-object-property-assignment': 'Do not assign properties on the global object.'
}

fn (mut c Checker) lint_unicorn_no_global_object_property_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .member_expression {
			continue
		}
		stats.checked++
		object := un_unwrap_ts_expression(t, unclasses_child(t, node, .object))
		if !un_is_type(t, object, .identifier)
			|| unclasses_text(t, object, .name) !in ['global', 'globalThis', 'self', 'window'] {
			continue
		}
		target := unb_outermost_chain_and_ts(t, node)
		parent := t.nodes[target].parent
		if !unb_is_left_hand_side(t, target) || (un_is_type(t, parent, .unary_expression)
			&& unclasses_text(t, parent, .operator) == 'delete')
			|| !c.unb_is_global_identifier(root, t, object) || c.un_property_name_in(t, node) == none {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-global-object-property-assignment'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
