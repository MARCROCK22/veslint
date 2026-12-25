module rules

import time

// Port of the `unicorn/prefer-add-event-listener-options` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fix.

const unevaelo_messages = {
	'prefer-add-event-listener-options': 'Prefer `{{replacement}}` over `{{value}}`.'
}

fn (mut c Checker) lint_unicorn_prefer_add_event_listener_options(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:          ['addEventListener']
			arguments_length: 3
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		options := (t.list(node, .arguments) or { continue })[2]
		value := unc_boolean_literal(t, options) or { continue }
		replacement := '{capture: ${value}}'
		findings << Finding{
			stmt:       c.es_tree_position(t, options)
			message_id: 'prefer-add-event-listener-options'
			data:       {
				'value':       value.str()
				'replacement': replacement
			}
			has_fix:    true
			fix:        fix_replace_range(t.nodes[options].start, t.nodes[options].end, replacement)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
