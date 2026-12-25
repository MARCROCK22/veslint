module rules

import estree
import time

// Port of the `unicorn/no-duplicate-set-values` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const undupset_messages = {
	'no-duplicate-set-values': 'Remove duplicate value `{{value}}` from the Set.'
}

fn (mut c Checker) lint_unicorn_no_duplicate_set_values(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if !un_is_new(t, node, names: ['Set'], arguments_length: 1) {
			continue
		}
		stats.checked++
		iterable := un_argument_at(t, node, 0)
		array := unb_unwrap_ts(t, iterable)
		if t.typ(array) != .array_expression {
			continue
		}
		for element in c.undupset_duplicates(root, t, t.list(array, .elements) or { []int{} }) {
			findings << Finding{
				stmt:       c.es_tree_position(t, if element < 0 { iterable } else { element })
				message_id: 'no-duplicate-set-values'
				data:       {
					'value': if element < 0 { 'undefined' } else { c.un_text(t, element) }
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// undupset_duplicates ports getDuplicateArrayElements: the elements that repeat a constant or a
// reference of an earlier one (-1 for a hole, which is undefined).
fn (mut c Checker) undupset_duplicates(root C.vt_node, t &estree.EsTree, elements []int) []int {
	mut values := []JsAny{}
	mut known := []int{}
	mut unknown := []int{}
	mut duplicates := []int{}
	for element in elements {
		if un_is_type(t, element, .spread_element) {
			continue
		}
		mut is_duplicate := false
		mut has_value := element < 0
		mut value := JsAny{}
		if element >= 0 {
			if result := c.unb_static_value_if_no_side_effects(root, t, element) {
				has_value = unc_is_comparable_static_value(result.value)
				value = result.value
			}
		}
		if has_value {
			is_duplicate = values.any(stv_same_value_zero(it, value))
			if !is_duplicate {
				values << value
			}
		}
		// A known value is only compared as a reference with the unknown ones.
		if element >= 0 && t.typ(element) != .literal {
			mut earlier := unknown.clone()
			if !has_value {
				earlier << known
			}
			for previous in earlier {
				if is_duplicate {
					break
				}
				is_duplicate = c.unb_is_same_reference(t, previous, element)
			}
			if has_value {
				known << element
			} else {
				unknown << element
			}
		}
		if is_duplicate {
			duplicates << element
		}
	}
	return duplicates
}
