module rules

import time

// Port of the `import-x/no-named-export` rule of eslint-plugin-import-x 4.20.1, which has no options.

const ix_no_named_export_messages = {
	'noAllowed': 'Named exports are not allowed.'
}

fn (mut c Checker) lint_import_x_no_named_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	if c.ix_source_type() != 'module' {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.export_all_declaration, .export_named_declaration] || !t.visits(node) {
			continue
		}
		stats.checked++
		if typ == .export_all_declaration {
			if ix_value(t, prm_child(t, node, .exported)) == 'default' {
				continue
			}
		} else {
			specifiers := t.list(node, .specifiers) or { []int{} }
			if specifiers.len > 0
				&& specifiers.all(ix_value(t, prm_child(t, it, .exported)) == 'default') {
				continue
			}
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noAllowed'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
