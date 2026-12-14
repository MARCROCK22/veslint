module rules

import time

// Port of the `import-x/default` rule of eslint-plugin-import-x 4.20.1.

const ix_default_messages = {
	'noDefaultExport': 'No default export found in imported module "{{module}}".'
	'error':           ix_resolve_error
}

fn (mut c Checker) lint_import_x_default(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	for node in ix_nodes(t, [.import_default_specifier]) {
		stats.checked++
		declaration := t.nodes[node].parent
		name := ix_source_value(t, declaration)
		mut info := modules.info(name) or { continue }
		if finding := c.ix_module_error(t, info, declaration) {
			findings << finding
			continue
		}
		if (info.facts.format == .ambiguous && info.may_be_commonjs())
			|| info.get_export('default').answer != .missing {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noDefaultExport'
			data:       {
				'module': name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
