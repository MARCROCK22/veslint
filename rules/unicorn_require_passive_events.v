module rules

import estree
import time

// Port of the `unicorn/require-passive-events` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unevrpe_messages = {
	'require-passive-events': 'Use `{passive: true}` for this high-frequency event listener.'
}

const unevrpe_events = ['touchstart', 'touchmove', 'touchenter', 'touchend', 'touchleave', 'wheel',
	'mousewheel']

fn (mut c Checker) lint_unicorn_require_passive_events(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:           ['addEventListener']
			minimum_arguments: 2
			maximum_arguments: 3
			optional_call:     false
			optional_member:   false
		) {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		event := arguments[0]
		listener := arguments[1]
		if (un_static_string_value(t, event) or { '' }) !in unevrpe_events
			|| t.typ(listener) !in [.arrow_function_expression, .function_expression]
			|| !c.unevrpe_is_event_parameter_safe(root, t, listener) {
			continue
		}
		mut reported, mut has_fix, mut fix := true, true, Fix{}
		if arguments.len > 2 {
			reported, has_fix, fix = c.unevrpe_options_problem(t, tokens, arguments[2])
		} else {
			// Insert after any parentheses around the listener so the option isn't swallowed into a
			// sequence expression, e.g. `((() => {}, {passive: true}))`.
			_, end := c.un_parenthesized_range(t, tokens, listener)
			fix = fix_insert_at(end, ', {passive: true}')
		}
		if !reported {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, event)
			message_id: 'require-passive-events'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevrpe_options_problem ports getOptionsProblem for the options given: whether they are a problem,
// and its fix if it has one.
fn (mut c Checker) unevrpe_options_problem(t &estree.EsTree, tokens &SourceTokens, options int) (bool, bool, Fix) {
	start, end := t.nodes[options].start, t.nodes[options].end
	if capture := unc_boolean_literal(t, options) {
		return true, true, fix_replace_range(start, end, if capture {
			'{capture: true, passive: true}'
		} else {
			'{passive: true}'
		})
	}
	// `undefined`/`null` is the same as omitting the argument, so no passive listener is installed.
	if un_is_undefined(t, options) || c.unb_is_null_literal(t, options) {
		return true, false, Fix{}
	}
	if t.typ(options) != .object_expression {
		return false, false, Fix{}
	}
	properties := t.list(options, .properties) or { []int{} }
	if properties.any(t.typ(it) == .spread_element || (t.flag(it, .computed) or { false })) {
		return false, false, Fix{}
	}
	for i := properties.len - 1; i >= 0; i-- {
		if t.typ(properties[i]) != .property
			|| (c.unevents_static_property_name(t, properties[i]) or { '' }) != 'passive' {
			continue
		}
		value := t.node(properties[i], .value) or { break }
		if !unc_is_boolean_literal(t, value, false) {
			return false, false, Fix{}
		}
		return true, true, fix_replace_range(t.nodes[value].start, t.nodes[value].end, 'true')
	}
	// `passive` is inserted after the last property, and an empty object is rebuilt, so a comment
	// there would be moved or lost.
	last_end := if properties.len > 0 { t.nodes[properties.last()].end } else { start + 1 }
	if tokens.comments_exist_between(last_end, end - 1) {
		return true, false, Fix{}
	}
	if properties.len == 0 {
		return true, true, fix_replace_range(start, end, '{passive: true}')
	}
	if un_same_line(t, start, end) {
		return true, true, fix_insert_at(last_end, ', passive: true')
	}
	indent := c.un_indent_string(t, properties.last())
	linebreak := un_linebreak(c.src)
	if after := tokens.after(last_end, false) {
		if c.token_is(after, ',') {
			return true, true, fix_insert_at(after.end, '${linebreak}${indent}passive: true,')
		}
	}
	return true, true, fix_insert_at(last_end, ',${linebreak}${indent}passive: true')
}

// unevrpe_is_event_parameter_safe ports isEventParameterSafe: the listener cannot call
// `preventDefault()` of its event.
fn (mut c Checker) unevrpe_is_event_parameter_safe(root C.vt_node, t &estree.EsTree, listener int) bool {
	if c.unevrpe_uses_arguments(root, t, listener) {
		return false
	}
	mut params := t.list(listener, .params) or { []int{} }
	// Skip the TypeScript `this` parameter.
	if params.len > 0 && (t.string_of(params[0], .name) or { '' }) == 'this' {
		params = params[1..].clone()
	}
	if params.len == 0 {
		return true
	}
	if t.typ(params[0]) != .identifier {
		return false
	}
	v := c.unb_find_variable(root, t, params[0])
	if v < 0 {
		return false
	}
	tree := c.scope_tree(root)
	for reference in tree.variables[v].references {
		identifier := c.un_reference_node(t, tree.references[reference].identifier) or { return false }
		if !c.unevrpe_is_safe_event_property_reference(t, identifier) {
			return false
		}
	}
	return true
}

// unevrpe_uses_arguments ports usesArguments: the listener reads its `arguments`, also in an arrow
// function inside it.
fn (mut c Checker) unevrpe_uses_arguments(root C.vt_node, t &estree.EsTree, listener int) bool {
	if t.typ(listener) != .function_expression {
		return false
	}
	tree := c.scope_tree(root)
	for scope in un_scopes(tree, c.unb_scope_of(root, t, listener)) {
		if tree.scopes[scope].references.any(tree.references[it].name == 'arguments')
			&& c.unevrpe_is_listener_arguments_scope(t, tree.scopes[scope].block, listener) {
			return true
		}
	}
	return false
}

// unevrpe_is_listener_arguments_scope ports isListenerArgumentsScope: no other function with its own
// `arguments` is between the block of the scope and the listener.
fn (mut c Checker) unevrpe_is_listener_arguments_scope(t &estree.EsTree, block C.vt_node, listener int) bool {
	mut node := c.es_index_of(t, block) or { return false }
	// A method is a function whose tree-sitter node is the one of its definition too.
	if t.typ(node) in [.method_definition, .property] {
		node = t.node(node, .value) or { return false }
	}
	for node >= 0 && node != listener {
		if unc_is_non_arrow_function(t, node) {
			return false
		}
		node = t.nodes[node].parent
	}
	return node == listener
}

// unevrpe_is_member_object ports isMemberExpressionObject.
fn unevrpe_is_member_object(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .member_expression) && t.node(parent, .object) or { -1 } == node
}

// unevrpe_is_safe_event_property_reference ports isSafeEventPropertyReference: every link of the
// access chain is checked, because `event.nativeEvent.preventDefault()` calls a method of a nested
// object. TypeScript wrappers and optional chains do not end the chain.
fn (mut c Checker) unevrpe_is_safe_event_property_reference(t &estree.EsTree, identifier int) bool {
	mut node := un_outermost_chain_and_ts_expression(t, identifier)
	if !unevrpe_is_member_object(t, node) {
		return false
	}
	mut has_dynamic_property := false
	for unevrpe_is_member_object(t, node) {
		member := t.nodes[node].parent
		if name := c.unevents_static_property_name(t, member) {
			if name == 'preventDefault' {
				return false
			}
		} else {
			has_dynamic_property = true
		}
		node = un_outermost_chain_and_ts_expression(t, member)
	}
	// A dynamic property could be `preventDefault`, also when called through `.call()` or `.apply()`.
	parent := t.nodes[node].parent
	is_dynamic_method_call := has_dynamic_property && un_is_type(t, parent, .call_expression)
		&& t.node(parent, .callee) or { -1 } == node
	return !is_dynamic_method_call && !un_is_left_hand_side(t, node)
}
