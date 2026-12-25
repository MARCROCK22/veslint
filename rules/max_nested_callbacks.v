module rules

import json2
import time

// Port of the `max-nested-callbacks` rule of ESLint 10.17.0.

const mxnc_messages = {
	'exceed': 'Too many nested callbacks ({{num}}). Maximum allowed is {{max}}.'
}

struct MxncOptions {
	limit        CliLimit
	constructors bool // checkConstructorCallCallbacks
}

fn mxnc_options(options []json2.Any) !MxncOptions {
	limit, o := cli_limit(max_nested_callbacks, options, ['maximum', 'max',
		'checkConstructorCallCallbacks'], 10)!
	return MxncOptions{
		limit:        limit
		constructors: o.bool_value('checkConstructorCallCallbacks')!
	}
}

fn (mut c Checker) lint_max_nested_callbacks(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := mxnc_options(c.rule_options(max_nested_callbacks))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut callbacks := []int{}
	for step in t.steps() {
		node := step.node
		if t.typ(node) !in [.arrow_function_expression, .function_expression] {
			continue
		}
		if step.leave {
			if callbacks.len > 0 && callbacks.last() == node {
				callbacks.pop()
			}
			continue
		}
		parent := t.nodes[node].parent
		if !un_is_type(t, parent, .call_expression)
			&& !(opts.constructors && un_is_type(t, parent, .new_expression)) {
			continue
		}
		if (t.node(parent, .callee) or { -1 }) == node {
			continue
		}
		stats.checked++
		callbacks << node
		if opts.limit.exceeded_by(callbacks.len) {
			findings << Finding{
				stmt:       c.es_tree_function_head(t, node)
				message_id: 'exceed'
				data:       {
					'num': callbacks.len.str()
					'max': opts.limit.text()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
