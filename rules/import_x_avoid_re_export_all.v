module rules

import time

// Port of the `import-x/avoid-re-export-all` rule of eslint-plugin-import-x 4.20.1, which has no options.

const ix_avoid_re_export_all_messages = {
	'avoidReExport': 'Avoid re-exporting * from a module, it leads to unused imports and prevents treeshaking.'
}

fn (mut c Checker) lint_import_x_avoid_re_export_all(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .export_all_declaration || !t.visits(node) {
			continue
		}
		stats.checked++
		if t.string_of(node, .export_kind) or { '' } != 'type' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'avoidReExport'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
