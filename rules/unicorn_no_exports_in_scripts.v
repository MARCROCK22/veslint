module rules

import time

// Port of the `unicorn/no-exports-in-scripts` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const uneis_messages = {
	'no-exports-in-scripts': 'Do not use exports in scripts.'
}

fn (mut c Checker) lint_unicorn_no_exports_in_scripts(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	if !c.file_text().starts_with('#!') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.export_named_declaration, .export_default_declaration,
			.export_all_declaration, .ts_export_assignment] {
			continue
		}
		stats.checked++
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-exports-in-scripts'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
