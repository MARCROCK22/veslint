module rules

import estree
import math
import time

// Port of the `unicorn/no-impossible-length-comparison` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unnilc_messages = {
	'no-impossible-length-comparison': 'This comparison is always {{result}} because `.{{property}}` is always a non-negative integer.'
}

// unnilc_result ports getConstantResult: what the comparison of a length with the number always gives,
// none when it depends on the length.
fn unnilc_result(operator string, value f64) ?bool {
	if math.is_nan(value) || math.is_inf(value, 0) {
		return none
	}
	can_equal := value >= 0 && value == math.floor(value)
	if (operator == '<' && value <= 0) || (operator == '<=' && value < 0)
		|| (operator in ['===', '=='] && !can_equal) {
		return false
	}
	if (operator == '>' && value < 0) || (operator == '>=' && value <= 0)
		|| (operator in ['!==', '!='] && !can_equal) {
		return true
	}
	return none
}

fn (mut c Checker) lint_unicorn_no_impossible_length_comparison(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .binary_expression {
			continue
		}
		mut operator := unconditions_operator(t, node)
		if operator !in ['<', '<=', '>', '>=', '===', '!==', '==', '!='] {
			continue
		}
		stats.checked++
		mut member := un_unwrap_ts_expression(t, unconditions_left(t, node))
		mut other := un_unwrap_ts_expression(t, unconditions_right(t, node))
		if !un_is_length_or_size_member(t, member) {
			if !un_is_length_or_size_member(t, other) {
				continue
			}
			member, other = other, member
			operator = unconditions_flip(operator)
		}
		value := c.un_static_value_for_control_flow(mut ctx, other) or { continue }
		if value.value.kind != .number_ {
			continue
		}
		result := unnilc_result(operator, value.value.number) or { continue }
		object := t.node(member, .object) or { continue }
		if t.typ(un_unwrap_ts_expression(t, object)) in [.this_expression, .super]
			|| un_has_optional_chain_element(t, object)
			|| c.un_is_known_non_collection_length_or_size(mut ctx, member)
			|| c.un_has_same_object_shape_property_check(t, node, member) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-impossible-length-comparison'
			data:       {
				'property': t.string_of(t.node(member, .property) or { continue }, .name) or { '' }
				'result':   result.str()
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
