module rules

import time

// Port of the `unicorn/no-invalid-remove-event-listener` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options).

const unevirel_messages = {
	'no-invalid-remove-event-listener': 'The listener argument should be a function reference.'
}

fn (mut c Checker) lint_unicorn_no_invalid_remove_event_listener(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:           ['removeEventListener']
			minimum_arguments: 2
			optional_call:     false
		) {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		if t.typ(arguments[0]) == .spread_element {
			continue
		}
		listener := arguments[1]
		if t.typ(listener) in [.arrow_function_expression, .function_expression] {
			findings << Finding{
				stmt:       c.un_function_head_location(t, listener)
				message_id: 'no-invalid-remove-event-listener'
			}
			continue
		}
		// `this.handler['bind'](this)` is the same call as `this.handler.bind(this)`.
		if t.typ(listener) != .call_expression || (t.flag(listener, .optional) or { false }) {
			continue
		}
		callee := t.node(listener, .callee) or { continue }
		if t.typ(callee) != .member_expression || (t.flag(callee, .optional) or { false })
			|| (c.unevents_property_name(t, callee) or { '' }) != 'bind' {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, t.node(callee, .property) or { continue })
			message_id: 'no-invalid-remove-event-listener'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
