module rules

import time

// Port of the `unicorn/prefer-dom-node-append` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const updna_messages = {
	'prefer-dom-node-append': 'Prefer `Element#append()` over `Node#appendChild()`.'
}

fn (mut c Checker) lint_unicorn_prefer_dom_node_append(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['appendChild']
			arguments_length: 1
			optional_call:    false
		) {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		arguments := t.list(node, .arguments) or { continue }
		if unc_is_node_value_not_dom_node(t, t.node(callee, .object) or { continue })
			|| unc_is_node_value_not_dom_node(t, arguments[0]) {
			continue
		}
		property := t.node(callee, .property) or { continue }
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-dom-node-append'
			has_fix:    unc_is_value_not_usable(t, node)
			fix:        fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'append')
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
