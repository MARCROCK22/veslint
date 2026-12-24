module rules

import estree
import time

// Port of the `import-x/exports-last` rule of eslint-plugin-import-x 4.20.4, which has no options.

const ix_exports_last_messages = {
	'end': 'Export statements should appear at the end of the file'
}

const ix_export_statements = [estree.NodeType.export_default_declaration, .export_named_declaration,
	.export_all_declaration, .ts_export_assignment, .ts_namespace_export_declaration]

fn (mut c Checker) lint_import_x_exports_last(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	body := c.ix_program_body(t)
	mut last := body.len - 1
	for last >= 0 && t.typ(body[last]) in ix_export_statements {
		last--
	}
	for i in 0 .. last {
		if t.typ(body[i]) in ix_export_statements {
			stats.checked++
			findings << Finding{
				stmt:       c.es_tree_position(t, body[i])
				message_id: 'end'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
