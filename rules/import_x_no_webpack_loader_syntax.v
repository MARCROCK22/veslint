module rules

import time

// Port of the `import-x/no-webpack-loader-syntax` rule of eslint-plugin-import-x 4.20.1, which has no
// options.

const ix_no_webpack_loader_syntax_messages = {
	'unexpected': "Unexpected '!' in '{{name}}'. Do not use import syntax to configure webpack loaders."
}

fn (mut c Checker) lint_import_x_no_webpack_loader_syntax(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for source in c.ix_sources(t, commonjs: true) {
		stats.checked++
		if source.value.contains('!') {
			findings << Finding{
				stmt:       c.es_tree_position(t, source.importer)
				message_id: 'unexpected'
				data:       {
					'name': source.value
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
