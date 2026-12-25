module rules

import estree
import time

// Port of the `unicorn/no-unreadable-object-destructuring` rule of eslint-plugin-unicorn 81.0.2, which
// has no options and no fix.

const unuod_messages = {
	'computed-key':        'Do not use computed keys in object destructuring.'
	'nested-array':        'Do not use array destructuring inside object destructuring.'
	'deep-object':         'Do not use object destructuring deeper than two levels.'
	'property-assignment': 'Do not assign destructured values to object properties.'
}

const unuod_static_global_properties = {
	'Math':   ['E', 'LN2', 'LN10', 'LOG2E', 'LOG10E', 'PI', 'SQRT1_2', 'SQRT2']
	'String': ['raw']
}

// unuod_is_known_static_global ports isKnownStaticGlobalExpression: a constant of Math or `String.raw`.
fn (mut c Checker) unuod_is_known_static_global(root C.vt_node, t &estree.EsTree, node int) bool {
	member := if t.typ(node) == .tagged_template_expression {
		t.node(node, .tag) or { return false }
	} else {
		node
	}
	if t.typ(member) != .member_expression || (t.flag(member, .computed) or { false }) {
		return false
	}
	object := t.node(member, .object) or { return false }
	property := t.node(member, .property) or { return false }
	if t.typ(object) != .identifier || !c.unb_is_global_identifier(root, t, object)
		|| t.typ(property) != .identifier {
		return false
	}
	known := unuod_static_global_properties[t.string_of(object, .name) or { '' }] or { return false }
	return (t.string_of(property, .name) or { '' }) in known
}

// unuod_object_depth ports getObjectPatternDepth: the object patterns the node is in, itself included.
fn unuod_object_depth(t &estree.EsTree, from int) int {
	mut depth := 0
	mut node := from
	for node >= 0 {
		if t.typ(node) == .object_pattern {
			depth++
		}
		node = unb_parent_pattern(t, node)
	}
	return depth
}

// unuod_is_static_key ports isStaticComputedKey.
fn (mut c Checker) unuod_is_static_key(root C.vt_node, t &estree.EsTree, node int) bool {
	mut constants := map[int]bool{}
	if c.unb_has_side_effectful_const_initializer(root, t, node, mut constants) {
		return false
	}
	if t.typ(node) == .member_expression
		&& !c.unb_is_global_identifier(root, t, t.node(node, .object) or { -1 }) {
		mut visited := map[int]bool{}
		if c.unb_has_potentially_mutable_member_access(root, t, node, mut visited) {
			return false
		}
	}
	if _ := c.unb_static_value_if_no_side_effects(root, t, node) {
		return true
	}
	return c.unuod_is_known_static_global(root, t, node) && c.un_static_value(t, node).found
}

// unuod_message is the message id of the problem of the node, '' for none.
fn (mut c Checker) unuod_message(root C.vt_node, t &estree.EsTree, node int) string {
	match t.typ(node) {
		.property {
			parent := t.nodes[node].parent
			if t.typ(parent) != .object_pattern || !(t.flag(node, .computed) or { false }) {
				return ''
			}
			// Only a computed key can leave a dynamic property out of a rest.
			has_rest := (t.list(parent, .properties) or { []int{} }).any(t.typ(it) == .rest_element)
			return if has_rest
				&& !c.unuod_is_static_key(root, t, t.node(node, .key) or { return '' }) {
				''
			} else {
				'computed-key'
			}
		}
		.array_pattern {
			return if unuod_object_depth(t, node) == 0 { '' } else { 'nested-array' }
		}
		.object_pattern {
			return if unuod_object_depth(t, node) == 3 { 'deep-object' } else { '' }
		}
		.member_expression {
			return if un_is_type(t, unb_parent_pattern(t, node), .object_pattern) {
				'property-assignment'
			} else {
				''
			}
		}
		else {
			return ''
		}
	}
}

fn (mut c Checker) lint_unicorn_no_unreadable_object_destructuring(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.property, .array_pattern, .object_pattern, .member_expression] {
			continue
		}
		stats.checked++
		message_id := c.unuod_message(root, t, node)
		if message_id != '' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: message_id
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
