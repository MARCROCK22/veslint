module rules

import estree
import time

// Port of the `unicorn/no-prevent-default-in-passive-listener` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options), with its suggestion.

const unevpdpl_messages = {
	'no-prevent-default-in-passive-listener/error':      '`preventDefault()` has no effect in a passive event listener.'
	'no-prevent-default-in-passive-listener/suggestion': 'Change `passive` to `false` to allow event cancellation.'
}

fn (mut c Checker) lint_unicorn_no_prevent_default_in_passive_listener(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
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
		callee := un_unwrap_ts_expression(t, t.node(node, .callee) or { continue })
		if t.typ(callee) != .member_expression
			|| (c.unevents_property_name(t, callee) or { '' }) != 'preventDefault' {
			continue
		}
		event := un_unwrap_ts_expression(t, t.node(callee, .object) or { continue })
		if t.typ(event) != .identifier {
			continue
		}
		listener := unc_enclosing_function(t, node)
		if listener < 0 || (t.flag(listener, .generator) or { false }) {
			continue
		}
		params := t.list(listener, .params) or { continue }
		if params.len == 0 || !un_is_type(t, params[0], .identifier) {
			continue
		}
		passive := c.unevpdpl_passive_literal(t, listener) or { continue }
		if !c.unevpdpl_is_event_parameter(root, t, event, params[0], listener)
			|| suspension.has_suspended(t, node, listener) {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'no-prevent-default-in-passive-listener/error'
			suggestions: [
				Suggestion{
					message_id: 'no-prevent-default-in-passive-listener/suggestion'
					fix:        fix_replace_range(t.nodes[passive].start, t.nodes[passive].end,
						'false')
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevpdpl_is_event_parameter: the variable of the identifier is the first parameter of the listener,
// never written.
fn (mut c Checker) unevpdpl_is_event_parameter(root C.vt_node, t &estree.EsTree, event int, parameter int, listener int) bool {
	v := c.unb_find_variable(root, t, event)
	if v < 0 {
		return false
	}
	tree := c.scope_tree(root)
	mut found := false
	for def in tree.variables[v].defs {
		if def.kind == .parameter && c.un_reference_node(t, def.name) or { -1 } == parameter
			&& c.unevents_function_of(t, def) == listener {
			found = true
			break
		}
	}
	return found && tree.variables[v].references.all(!tree.references[it].write)
}

// unevpdpl_passive_literal ports getPassiveLiteral: the `true` of `passive: true` in the call of
// `addEventListener` the listener is given to.
fn (mut c Checker) unevpdpl_passive_literal(t &estree.EsTree, listener int) ?int {
	expression := un_outermost_ts_expression(t, listener)
	registration := t.nodes[expression].parent
	if !un_is_call(t, registration, arguments_length: 3) {
		return none
	}
	arguments := t.list(registration, .arguments)?
	if arguments[1] != expression {
		return none
	}
	callee := un_unwrap_ts_expression(t, t.node(registration, .callee)?)
	is_add_event_listener := (t.typ(callee) == .identifier
		&& (t.string_of(callee, .name) or { '' }) == 'addEventListener')
		|| (t.typ(callee) == .member_expression
			&& (c.unevents_property_name(t, callee) or { '' }) == 'addEventListener')
	if !is_add_event_listener {
		return none
	}
	options := un_unwrap_ts_expression(t, arguments[2])
	if t.typ(options) != .object_expression {
		return none
	}
	properties := t.list(options, .properties)?
	if properties.any(t.typ(it) != .property || (t.flag(it, .computed) or { false })) {
		return none
	}
	for i := properties.len - 1; i >= 0; i-- {
		if (c.unevents_property_name(t, properties[i]) or { '' }) != 'passive' {
			continue
		}
		value := un_unwrap_ts_expression(t, t.node(properties[i], .value)?)
		return if unc_is_boolean_literal(t, value, true) { value } else { none }
	}
	return none
}
