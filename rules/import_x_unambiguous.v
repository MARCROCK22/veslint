module rules

import time

// Port of the `import-x/unambiguous` rule of eslint-plugin-import-x 4.20.1, which has no options.

const ix_unambiguous_messages = {
	'module': 'This module could be parsed as a valid script.'
}

fn (mut c Checker) lint_import_x_unambiguous(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	if c.ix_source_type() != 'module' {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	stats.checked++
	// isUnambiguousModule of src/utils/unambiguous.ts.
	if !ix_body(t, t.root).any(t.typ(it) in [.import_declaration, .export_named_declaration,
		.export_default_declaration, .export_all_declaration, .ts_export_assignment]) {
		findings << Finding{
			stmt:       c.es_tree_position(t, t.root)
			message_id: 'module'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
