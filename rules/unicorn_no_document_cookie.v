module rules

import time

// Port of the `unicorn/no-document-cookie` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unevdc_messages = {
	'no-document-cookie': 'Do not use `document.cookie` directly.'
}

fn (mut c Checker) lint_unicorn_no_document_cookie(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for traced in c.es_global_references(root, un_trace_map(['document.cookie'], 'read')) {
		stats.checked++
		node := c.es_index_of(t, traced.node) or { continue }
		parent := t.nodes[node].parent
		if un_is_type(t, parent, .assignment_expression)
			&& t.node(parent, .left) or { -1 } == node {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'no-document-cookie'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
