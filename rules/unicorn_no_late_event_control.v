module rules

import time

// Port of the `unicorn/no-late-event-control` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unevlec_messages = {
	'after-suspension':   '`{{name}}.{{method}}()` has no effect after the handler suspends. Call it before `await` or `yield` while the event is still being dispatched.'
	'in-generator':       '`{{name}}.{{method}}()` is not called during event dispatch inside a generator function. Use a normal function handler instead.'
	'in-nested-function': '`{{name}}.{{method}}()` may run after synchronous event dispatch has finished. Call it in the outer handler before deferring work.'
}

fn (mut c Checker) lint_unicorn_no_late_event_control(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	event_options := unevents_event_options()
	mut suspension := UneventsSuspension{}
	for step in t.steps() {
		if !step.leave {
			continue
		}
		node := step.node
		if t.typ(node) != .call_expression {
			suspension.leave(t, node)
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		if t.typ(callee) != .member_expression {
			continue
		}
		// `event['preventDefault']()` and `event[`preventDefault`]()` are the same call.
		method := c.unevents_property_name(t, callee) or { continue }
		if method !in ['preventDefault', 'stopImmediatePropagation', 'stopPropagation'] {
			continue
		}
		event := un_unwrap_ts_expression(t, t.node(callee, .object) or { continue })
		if t.typ(event) != .identifier {
			continue
		}
		definition := c.unevents_parameter_definition(root, t, event) or { continue }
		handler := c.unevents_function_of(t, definition)
		if handler < 0 {
			continue
		}
		parameter := c.unevents_definition_name(t, definition)
		if parameter < 0 {
			continue
		}
		if c.unb_is_known_non_target(t, parameter, event_options, mut types) {
			continue
		}
		if !unevents_is_event_name(t.string_of(parameter, .name) or { '' })
			&& !c.unb_is_target(t, parameter, event_options, mut types) {
			continue
		}
		is_in_nested_function := unc_enclosing_function(t, node) != handler
		is_in_generator := t.flag(handler, .generator) or { false }
		if !is_in_nested_function && !is_in_generator && !suspension.has_suspended(t, node, handler) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if is_in_nested_function {
				'in-nested-function'
			} else if is_in_generator {
				'in-generator'
			} else {
				'after-suspension'
			}
			data:       {
				'name':   t.string_of(event, .name) or { '' }
				'method': method
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
