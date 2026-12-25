module rules

import time

// Port of the `import-x/no-named-default` rule of eslint-plugin-import-x 4.20.4, which has no options.

const ix_no_named_default_messages = {
	'default': "Use default import syntax to import '{{importName}}'."
}

fn (mut c Checker) lint_import_x_no_named_default(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .import_specifier || !t.visits(node) {
			continue
		}
		stats.checked++
		if t.string_of(node, .import_kind) or { '' } == 'type'
			|| ix_value(t, prm_child(t, node, .imported)) != 'default' {
			continue
		}
		local := prm_child(t, node, .local)
		findings << Finding{
			stmt:       c.es_tree_position(t, local)
			message_id: 'default'
			data:       {
				'importName': prm_name(t, local)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
