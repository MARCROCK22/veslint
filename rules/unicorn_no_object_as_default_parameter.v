module rules

import time

// Port of the `unicorn/no-object-as-default-parameter` rule of eslint-plugin-unicorn 81.0.2.

const unoadp_messages = {
	'identifier':     'Do not use an object literal as default for parameter `{{parameter}}`.'
	'non-identifier': 'Do not use an object literal as default.'
}

fn (mut c Checker) lint_unicorn_no_object_as_default_parameter(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .assignment_pattern {
			continue
		}
		stats.checked++
		right := un_unwrap_ts_expression(t, t.node(node, .right) or { continue })
		if t.typ(right) != .object_expression
			|| (t.list(right, .properties) or { []int{} }).len == 0 {
			continue
		}
		// A TypeScript parameter property (`constructor(public x = {…})`) wraps the parameter.
		wrapper := unfunctions_parent(t, node, .ts_parameter_property)
		parameter := if wrapper >= 0 { wrapper } else { node }
		function := t.nodes[parameter].parent
		if !unb_is_function(t, function) || c.svelte_wrapper_function(t, function)
			|| parameter !in t.list(function, .params) or { []int{} } {
			continue
		}
		left := t.node(node, .left) or { continue }
		findings << if t.typ(left) == .identifier {
			Finding{
				stmt:       c.es_tree_position(t, left)
				message_id: 'identifier'
				data:       {
					'parameter': t.string_of(left, .name) or { '' }
				}
			}
		} else {
			Finding{
				stmt:       c.es_tree_position(t, right)
				message_id: 'non-identifier'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
