module rules

import time

// Port of the `import-x/no-self-import` rule of eslint-plugin-import-x 4.20.1.

const ix_no_self_import_messages = {
	'self':  'Module imports itself.'
	'error': ix_resolve_error
}

fn (mut c Checker) lint_import_x_no_self_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		if modules.path(source.value) == abs_path {
			findings << Finding{
				stmt:       c.es_tree_position(t, source.importer)
				message_id: 'self'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
