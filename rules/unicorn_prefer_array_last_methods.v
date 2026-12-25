module rules

import time

// Port of the `unicorn/prefer-array-last-methods` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions. It reads types through the type checkers of
// utils/type-helpers.js (isKnownNonIndexedCollection).

const ualast_messages = {
	'prefer-array-last-methods': 'Prefer `Array#{{replacement}}()` over `Array#{{reversingMethod}}().{{method}}()`.'
	'replace':                   'Replace `.{{reversingMethod}}().{{method}}()` with `.{{replacement}}()`.'
}

const ualast_replacements = {
	'find':      'findLast'
	'findIndex': 'findLastIndex'
	'indexOf':   'lastIndexOf'
	'reduce':    'reduceRight'
}

fn (mut c Checker) lint_unicorn_prefer_array_last_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		reversing := unarrays2_object(t, node)
		if !un_is_method_call(t, node,
			methods:         ualast_replacements.keys()
			optional_call:   false
			optional_member: false
		) || !un_is_method_call(t, reversing,
			methods:          ['reverse', 'toReversed']
			arguments_length: 0
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		array := unarrays2_object(t, reversing)
		if c.un_is_known_non_indexed_collection(mut ctx, array) {
			continue
		}
		property := unarrays2_property(t, node)
		method := upsp_name(t, property)
		replacement := ualast_replacements[method] or { continue }
		data := {
			'method':          method
			'replacement':     replacement
			'reversingMethod': upsp_name(t, unarrays2_property(t, reversing))
		}
		mut fixes := []Fix{}
		// The indexes of the reversed array are not those of the array: that is left to the caller.
		if method !in ['findIndex', 'indexOf']
			&& !c.unb_would_remove_comments(tokens, unb_node_range(t, reversing), [
				c.unb_parenthesized_range(t, tokens, array),
			], false) {
			fixes << unarrays2_replace(t, property, replacement)
			fixes << c.un_remove_method_call(t, tokens, reversing)
		}
		findings << c.unarrays2_with_suggestion(Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'prefer-array-last-methods'
			data:       data
		}, 'replace', data, fixes)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
