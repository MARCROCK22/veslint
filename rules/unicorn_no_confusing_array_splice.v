module rules

import estree
import math
import time

// Port of the `unicorn/no-confusing-array-splice` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const uncas_messages = {
	'replace-one-element':               'Prefer a direct element replacement instead of `{{method}}()`.'
	'insert-at-negative-one':            'Avoid using `{{method}}()` to insert at `-1`.'
	'suggestion-replace-one-element':    'Use direct element replacement.'
	'suggestion-insert-at-negative-one': 'Resolve the insertion index explicitly.'
}

fn (mut c Checker) lint_unicorn_no_confusing_array_splice(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if !un_is_method_call(t, node,
			methods:          ['splice', 'toSpliced']
			arguments_length: 3
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		message_id := uncas_message_id(t, unarrays1_arguments(t, node))
		if message_id == ''
			|| c.un_should_skip_known_non_array_receiver(mut ctx, unarrays1_object(t, node)) {
			continue
		}
		property := unarrays1_property(t, node)
		mut suggestions := []Suggestion{}
		if fix := c.uncas_fix(t, tokens, node, message_id) {
			suggestions << Suggestion{
				message_id: 'suggestion-${message_id}'
				fix:        fix
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, property)
			message_id:  message_id
			data:        {
				'method': unarrays1_name(t, property)
			}
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncas_is_negative_index ports isNegativeStaticIndex.
fn uncas_is_negative_index(t &estree.EsTree, node int) bool {
	return math.trunc(un_static_number_value(t, node) or { return false }) < 0
}

// uncas_is_replaceable_index ports isReplaceableIndex: `splice()` converts its index to an integer
// and a bracket assignment does not, so both replace the same element only for a whole number that
// is not negative.
fn uncas_is_replaceable_index(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if value := un_static_number_value(t, node) {
		return value >= 0 && value <= 9007199254740991 && math.trunc(value) == value
	}
	if t.typ(node) == .identifier {
		// `array[undefined]` is the property of that name, not the index 0.
		return unarrays1_name(t, node) !in ['NaN', 'undefined']
	}
	if value := un_static_string_value(t, node) {
		// `array[true]` is the property `true`, and `array['01']` is not the index 1.
		return unaspl_is_index(value)
	}
	return t.typ(node) != .literal
}

// uncas_message_id ports getMessageId, '' for none.
fn uncas_message_id(t &estree.EsTree, arguments []int) string {
	delete_count := math.trunc(un_static_number_value(t, arguments[1]) or { return '' })
	if delete_count == 1 {
		return 'replace-one-element'
	}
	start := math.trunc(un_static_number_value(t, arguments[0]) or { return '' })
	return if start == -1 && delete_count <= 0 { 'insert-at-negative-one' } else { '' }
}

// uncas_is_simple_receiver ports isSimpleReceiver.
fn uncas_is_simple_receiver(t &estree.EsTree, from int) bool {
	mut node := from
	for un_is_type(t, node, .member_expression) && !unarrays1_flag(t, node, .computed)
		&& !unarrays1_flag(t, node, .optional) {
		node = t.node(node, .object) or { return false }
	}
	return un_is_type(t, node, .identifier) || un_is_type(t, node, .this_expression)
}

// uncas_fix ports getSuggestion: the fix of the suggestion.
fn (mut c Checker) uncas_fix(t &estree.EsTree, tokens &SourceTokens, call int, message_id string) ?Fix {
	arguments := unarrays1_arguments(t, call)
	object := unarrays1_object(t, call)
	start := arguments[0]
	element := arguments[2]
	object_text := c.un_member_object_text(t, tokens, object, call)
	if message_id == 'insert-at-negative-one' {
		// The replacement reads the length, and an element that changes the array would run after it.
		if !uncas_is_simple_receiver(t, object)
			|| tokens.comments_inside(t.nodes[start].start, t.nodes[start].end).len > 0
			|| un_has_side_effect(t, element) {
			return none
		}
		return fix_replace_range(t.nodes[start].start, t.nodes[start].end, 'Math.max(${object_text}.length - 1, 0)')
	}
	mut preserved := []UnRange{}
	for node in [object, start, element] {
		from, to := c.un_parenthesized_range(t, tokens, node)
		preserved << UnRange{from, to}
	}
	if un_would_remove_comments(tokens, t.nodes[call].start, t.nodes[call].end, preserved) {
		return none
	}
	start_text := c.un_parenthesized_text(t, tokens, start)
	element_text := c.un_parenthesized_text(t, tokens, element)
	mut text := ''
	if unarrays1_name(t, unarrays1_property(t, call)) == 'toSpliced' {
		if uncas_is_negative_index(t, start) || c.un_is_length_of(t, start, object) {
			return none
		}
		text = '${object_text}.with(${start_text}, ${element_text})'
	} else {
		if !un_is_type(t, t.nodes[call].parent, .expression_statement)
			|| !uncas_is_simple_receiver(t, object) || !uncas_is_replaceable_index(t, start) {
			return none
		}
		text = '${object_text}[${start_text}] = ${element_text}'
	}
	mut fixes := [fix_replace_range(t.nodes[call].start, t.nodes[call].end, text)]
	fixes << c.unb_fix_space_around_keyword(t, tokens, call)
	_, fix := c.merge_fixes(fixes) or { return none }
	return fix
}
