module rules

import estree
import time

// Port of the `unicorn/no-array-from-fill` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unaff_messages = {
	'no-array-from-fill': 'Use the `Array.from(…, mapFunction)` argument instead of chaining `.fill()`.'
}

fn (mut c Checker) lint_unicorn_no_array_from_fill(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		// isArrayFromFillCall
		if !un_is_method_call(t, node,
			methods:           ['fill']
			maximum_arguments: 1
			optional_call:     false
			optional_member:   false
		) || !c.unaff_is_array_from_length(root, t, unarrays1_object(t, node)) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, unarrays1_property(t, node))
			message_id: 'no-array-from-fill'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unaff_is_array_from_length ports isArrayFromLengthCall: `Array.from({length: …})`.
fn (mut c Checker) unaff_is_array_from_length(root C.vt_node, t &estree.EsTree, node int) bool {
	if !un_is_method_call(t, node,
		objects:          ['Array']
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || !c.es_is_global_reference(root, t.ts_node(unarrays1_object(t, node)) or { return false }) {
		return false
	}
	argument := unarrays1_arguments(t, node)[0]
	if t.typ(argument) != .object_expression {
		return false
	}
	properties := t.list(argument, .properties) or { return false }
	return properties.len == 1 && unaff_is_length_property(t, properties[0])
}

// unaff_is_length_property ports isLengthProperty: `length: …` or `'length': …`.
fn unaff_is_length_property(t &estree.EsTree, property int) bool {
	if t.typ(property) != .property || unarrays1_flag(t, property, .computed)
		|| unarrays1_flag(t, property, .method) || (t.string_of(property, .kind) or { '' }) != 'init' {
		return false
	}
	key := t.node(property, .key) or { return false }
	return unarrays1_name(t, key) == 'length' || un_is_literal_string(t, key, 'length')
}
