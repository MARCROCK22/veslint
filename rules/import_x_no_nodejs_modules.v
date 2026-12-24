module rules

import json2
import time

// Port of the `import-x/no-nodejs-modules` rule of eslint-plugin-import-x 4.20.4, with its option.

const ix_no_nodejs_modules_messages = {
	'builtin': 'Do not import Node.js builtin module "{{moduleName}}"'
	'error':   ix_resolve_error
}

fn ix_no_nodejs_modules_options(options []json2.Any) ![]string {
	return option_object(import_x_no_nodejs_modules, options, ['allow'])!.string_list('allow')!
}

fn (mut c Checker) lint_import_x_no_nodejs_modules(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allowed := ix_no_nodejs_modules_options(c.rule_options(import_x_no_nodejs_modules))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		if source.value !in allowed && modules.kind(source.value) == .builtin {
			findings << Finding{
				stmt:       c.es_tree_position(t, source.importer)
				message_id: 'builtin'
				data:       {
					'moduleName': source.value
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
