module rules

import estree
import json2
import math
import time

// Port of the `unicorn/max-nested-calls` rule of eslint-plugin-unicorn 81.0.2, with its option (`max`).

const unmnc_messages = {
	'max-nested-calls': 'Call is nested too deeply. Maximum allowed is {{max}}.'
}

// The nodes inside which the calls are counted again.
const unmnc_boundary_types = [estree.NodeType.function_declaration, .function_expression,
	.arrow_function_expression, .class_declaration, .class_expression, .jsx_element, .jsx_fragment,
	.static_block]

fn unmnc_options(options []json2.Any) !int {
	o := option_object(unicorn_max_nested_calls, options, ['max'])!
	value := o.values['max'] or { return 3 }
	if json_kind(value) == .number && value.f64() >= 1 && value.f64() == math.floor(value.f64()) {
		return sty_option_count(value)
	}
	return error('option `max` of `${unicorn_max_nested_calls}` must be an integer from 1 on')
}

// unmnc_depth ports getNestedCallDepth.
fn unmnc_depth(t &estree.EsTree, node int) int {
	mut depth := 1
	mut child := node
	mut ancestor := t.nodes[node].parent
	for ancestor >= 0 {
		if t.typ(ancestor) in unmnc_boundary_types {
			return depth
		}
		if t.typ(ancestor) in [.call_expression, .new_expression]
			&& child in (t.list(ancestor, .arguments) or { []int{} }) {
			depth++
		}
		child = ancestor
		ancestor = t.nodes[ancestor].parent
	}
	return depth
}

fn (mut c Checker) lint_unicorn_max_nested_calls(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	max := unmnc_options(c.rule_options(unicorn_max_nested_calls))!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.call_expression, .new_expression] {
			continue
		}
		stats.checked++
		if unmnc_depth(t, node) > max {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'max-nested-calls'
				data:       {
					'max': max.str()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return outer_first(findings)
}
