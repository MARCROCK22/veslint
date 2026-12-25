module rules

import estree
import time

// Port of the `unicorn/prefer-array-slice` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions. It reads types through the type checkers of
// utils/type-helpers.js (isKnownNonArray, with the options of the rule).

const uaslice_messages = {
	'prefer-array-slice/error':      'Prefer `Array#slice()` over `Array#splice()` when reading from the returned array.'
	'prefer-array-slice/suggestion': 'Use `Array#slice()`.'
}

// uaslice_is_read is `node[index]` or `node.at(index)`, not written.
fn uaslice_is_read(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .member_expression) || (t.node(parent, .object) or { -1 }) != node {
		return false
	}
	return (un_is_member(t, parent, computed: true, optional: false)
		&& !un_is_left_hand_side(t, parent)) || (un_is_member(t, parent,
		properties: ['at']
		optional:   false
	) && un_is_method_call(t, t.nodes[parent].parent,
		methods:          ['at']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	))
}

fn (mut c Checker) lint_unicorn_prefer_array_slice(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	receiver_options := UnbTypeOptions{
		...unb_array_options()
		check_class_heritage:            true
		check_class_syntax:              true
		treat_mixed_union_as_non_target: true
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:          ['splice']
			arguments_length: 1
			optional_call:    false
			optional_member:  false
			computed:         false
		) || !uaslice_is_read(t, node)
			|| c.unb_is_known_non_target(t, unarrays2_object(t, node), receiver_options, mut ctx.types) {
			continue
		}
		property := unarrays2_property(t, node)
		findings << c.unarrays2_with_suggestion(Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'prefer-array-slice/error'
		}, 'prefer-array-slice/suggestion', map[string]string{}, [
			unarrays2_replace(t, property, 'slice'),
		])
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
