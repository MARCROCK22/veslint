module rules

import time

// Port of the `unicorn/no-late-current-target-access` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unevlcta_messages = {
	'after-suspension':   '`{{name}}.currentTarget` is `null` after the handler suspends. It is only set during synchronous event dispatch; save it to a variable beforehand.'
	'in-nested-function': '`{{name}}.currentTarget` is `null` inside this nested function. It is only set during synchronous event dispatch; save it to a variable in the outer function.'
}

fn (mut c Checker) lint_unicorn_no_late_current_target_access(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		node := step.node
		if step.leave {
			suspension.leave(t, node)
			continue
		}
		if t.typ(node) != .member_expression {
			continue
		}
		stats.checked++
		object := un_unwrap_ts_expression(t, t.node(node, .object) or { continue })
		if t.typ(object) != .identifier || !un_is_member(t, node, properties: ['currentTarget']) {
			continue
		}
		name := t.string_of(object, .name) or { continue }
		if !unevents_is_event_name(name) {
			continue
		}
		definition := c.unevents_parameter_definition(root, t, object) or { continue }
		handler := c.unevents_function_of(t, definition)
		// A parameter that is known not to be an event, e.g. `function f(event: number)`
		if handler < 0 || c.unb_is_known_non_target(t, object, event_options, mut types) {
			continue
		}
		is_in_nested_function := unc_enclosing_function(t, node) != handler
		if !is_in_nested_function && !suspension.has_suspended(t, node, handler) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if is_in_nested_function {
				'in-nested-function'
			} else {
				'after-suspension'
			}
			data:       {
				'name': name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
