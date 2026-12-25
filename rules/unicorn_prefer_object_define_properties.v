module rules

import estree
import time

// Port of the `unicorn/prefer-object-define-properties` rule of eslint-plugin-unicorn 81.0.2:
// consecutive Object.defineProperty() calls on the same object.

const unpodp_messages = {
	'prefer-object-define-properties': 'Prefer `Object.defineProperties()` over multiple `Object.defineProperty()` calls.'
}

fn (mut c Checker) lint_unicorn_prefer_object_define_properties(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for statement in 0 .. t.nodes.len {
		if t.typ(statement) != .expression_statement {
			continue
		}
		stats.checked++
		first_call := c.unpodp_call(t, statement)
		if first_call < 0 {
			continue
		}
		first_target := unclasses_list(t, first_call, .arguments)[0]
		previous_call := c.unpodp_call(t, c.unclasses_sibling(t, statement, -1))
		if previous_call >= 0
			&& c.unb_is_same_reference(t, unclasses_list(t, previous_call, .arguments)[0], first_target) {
			continue
		}
		mut calls := [first_call]
		mut last := statement
		for {
			next := c.unclasses_sibling(t, last, 1)
			call := c.unpodp_call(t, next)
			if call < 0
				|| !c.unb_is_same_reference(t, first_target, unclasses_list(t, call, .arguments)[0]) {
				break
			}
			calls << call
			last = next
		}
		if calls.len < 2 {
			continue
		}
		start, end := t.nodes[statement].start, t.nodes[last].end
		mut fix := Fix{}
		has_fix := !un_has_comment_in_range(tokens, start, end)
			&& c.unpodp_is_fixable(root, t, tokens, calls)
		if has_fix {
			fix = fix_replace_range(start, end, c.unpodp_text(t, tokens, statement, calls))
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, unclasses_child(t, unclasses_child(t, first_call,
				.callee), .property))
			message_id: 'prefer-object-define-properties'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpodp_call ports getDefinePropertyCall: the `Object.defineProperty(a, b, c)` of a statement, -1 for
// another statement. The statements the lint code of a .svelte file writes around the template's
// expressions are none.
fn (c &Checker) unpodp_call(t &estree.EsTree, statement int) int {
	if !un_is_type(t, statement, .expression_statement)
		|| c.svelte_wrapper_es_statement(t, statement) {
		return -1
	}
	expression := unclasses_child(t, statement, .expression)
	return if un_is_method_call(t, expression,
		objects:          ['Object']
		methods:          ['defineProperty']
		arguments_length: 3
		optional_call:    false
		optional_member:  false
		computed:         false
	) {
		expression
	} else {
		-1
	}
}

// unpodp_is_fixable are the conditions of the fix, but the comments.
fn (mut c Checker) unpodp_is_fixable(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, calls []int) bool {
	mut keys := []string{cap: calls.len}
	for call in calls {
		arguments := unclasses_list(t, call, .arguments)
		if !unpodp_has_stable_target(t, call) {
			return false
		}
		// An object that is a key can run code when it is converted to a primitive.
		static_value := c.unb_static_value_for_control_flow(root, t, arguments[1]) or {
			return false
		}
		if !undesc_is_primitive(static_value.value) {
			return false
		}
		key := undesc_value_key(static_value.value) or { return false }
		if key in keys {
			return false
		}
		keys << key
	}
	if unpodp_has_reordered_keys(keys) {
		return false
	}
	target := unclasses_list(t, calls[0], .arguments)[0]
	for i, call in calls {
		descriptor := unclasses_list(t, call, .arguments)[2]
		if un_has_multiline_token(t, tokens, descriptor)
			|| !c.unpodp_has_valid_descriptor(root, t, descriptor)
			|| !c.unpodp_can_evaluate_before_writes(root, t, descriptor)
			|| (i > 0 && c.unpodp_may_observe_target(t, descriptor, target)) {
			return false
		}
	}
	return true
}

// unpodp_may_observe_target ports mayObserveTarget: evaluating the node can see the target.
fn (mut c Checker) unpodp_may_observe_target(t &estree.EsTree, node int, target int) bool {
	if unb_is_function(t, node) {
		return false
	}
	if t.typ(node) in [.call_expression, .new_expression, .tagged_template_expression,
		.await_expression, .yield_expression] {
		return true
	}
	if (t.typ(node) != .identifier || unb_is_reference_identifier(t, node))
		&& c.unb_is_same_reference(t, node, target) {
		return true
	}
	for child in t.children(node) {
		if c.unpodp_may_observe_target(t, child, target) {
			return true
		}
	}
	return false
}

// unpodp_can_evaluate_before_writes ports canEvaluateBeforeWrites.
fn (mut c Checker) unpodp_can_evaluate_before_writes(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	match t.typ(node) {
		.identifier {
			return !c.unc_is_unresolved_variable(root, t, node)
		}
		.object_expression {
			for property in unclasses_list(t, node, .properties) {
				if t.typ(property) != .property || unclasses_flag(t, property, .computed)
					|| unclasses_text(t, property, .kind) != 'init'
					|| !c.unpodp_can_evaluate_before_writes(root, t, unclasses_child(t, property, .value)) {
					return false
				}
			}
			return true
		}
		.sequence_expression {
			for expression in unclasses_list(t, node, .expressions) {
				if !c.unpodp_can_evaluate_before_writes(root, t, expression) {
					return false
				}
			}
			return true
		}
		else {
			return unb_is_function(t, node)
				|| c.unb_static_value_for_control_flow(root, t, node) != none
		}
	}
}

// unpodp_has_stable_target ports hasStableTarget: no write can change what the first argument is.
fn unpodp_has_stable_target(t &estree.EsTree, call int) bool {
	target := un_unwrap_ts_expression(t, unclasses_list(t, call, .arguments)[0])
	if unclasses_type_in(t, target, [.identifier, .this_expression]) {
		return true
	}
	return un_is_type(t, t.nodes[t.nodes[call].parent].parent, .static_block)
		&& un_is_member(t, target, properties: ['prototype'], computed: false)
		&& un_is_type(t, unclasses_child(t, target, .object), .this_expression)
}

// unpodp_array_index is the array index a key is, none for another key.
fn unpodp_array_index(key string) ?u64 {
	if !key.starts_with('s:') {
		return none
	}
	text := key[2..]
	if text == '' || text.len > 10 || (text[0] == `0` && text.len > 1)
		|| text.bytes().any(it < `0` || it > `9`) {
		return none
	}
	index := text.u64()
	return if index < 4294967295 { index } else { none }
}

// unpodp_has_reordered_keys ports hasReorderedKeys: an object literal would iterate the keys (the
// indexes, then the other strings, then the symbols) in another order.
fn unpodp_has_reordered_keys(keys []string) bool {
	mut previous_group := 0
	mut previous_index := i64(-1)
	for key in keys {
		if !key.starts_with('s:') {
			previous_group = 2
			continue
		}
		index := unpodp_array_index(key) or {
			if previous_group > 1 {
				return true
			}
			previous_group = 1
			continue
		}
		if previous_group > 0 || i64(index) < previous_index {
			return true
		}
		previous_index = i64(index)
	}
	return false
}

// unpodp_has_valid_descriptor ports hasValidDescriptor: Object.defineProperty() accepts the
// descriptor.
fn (mut c Checker) unpodp_has_valid_descriptor(root C.vt_node, t &estree.EsTree, node int) bool {
	argument := un_unwrap_ts_expression(t, node)
	mut value := argument
	if t.typ(argument) == .sequence_expression {
		value = unclasses_list(t, argument, .expressions).last()
	}
	descriptor := c.undesc_object_expression(root, t, value, false)
	if descriptor < 0 {
		return false
	}
	properties := c.undesc_effective_properties(root, t, descriptor, false) or { return false }
	if undesc_has_incompatible_fields(properties) {
		return false
	}
	for name in ['get', 'set'] {
		property := properties[undesc_string_key(name)] or { continue }
		if unclasses_text(t, property, .kind) != 'init' {
			return false
		}
		accessor := un_unwrap_ts_expression(t, unclasses_child(t, property, .value))
		if unb_is_function(t, accessor) || c.unc_function_from_identifier(root, t, accessor) >= 0 {
			continue
		}
		result := c.unb_static_value_for_control_flow(root, t, accessor) or { return false }
		if result.value.kind != .undefined_ {
			return false
		}
	}
	return true
}

// unpodp_key_text ports getPropertyKeyText.
fn (c &Checker) unpodp_key_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	text := c.un_text(t, node)
	if t.typ(node) == .literal {
		value := t.get(node, .value)
		if value is string {
			if value == '__proto__' {
				return '[${text}]'
			}
			return if un_is_identifier_name(value) { value } else { text }
		}
		if value is f64 {
			return text
		}
	}
	return '[${c.un_parenthesized_text(t, tokens, node)}]'
}

// unpodp_text is the text of the fix (getDefinePropertiesFix).
fn (c &Checker) unpodp_text(t &estree.EsTree, tokens &SourceTokens, statement int, calls []int) string {
	indent := c.un_indent_string(t, statement)
	indent_unit := c.un_indent_unit(t, tokens)
	linebreak := c.unb_linebreak()
	mut lines := []string{cap: calls.len}
	for call in calls {
		arguments := unclasses_list(t, call, .arguments)
		descriptor := un_reindent_text(c.un_parenthesized_text(t, tokens, arguments[2]), '',
			indent_unit)
		lines << '${indent}${indent_unit}${c.unpodp_key_text(t, tokens, arguments[1])}: ${descriptor},'
	}
	target := c.un_text(t, unclasses_list(t, calls[0], .arguments)[0])
	return 'Object.defineProperties(${target}, {${linebreak}${lines.join(linebreak)}${linebreak}${indent}});'
}
