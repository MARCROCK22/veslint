module rules

import importx
import json2
import time

// Port of the `import-x/no-absolute-path` rule of eslint-plugin-import-x 4.20.1, with its options and
// its fix.

const ix_no_absolute_path_messages = {
	'absolute': 'Do not import modules using an absolute path'
}

fn ix_no_absolute_path_options(options []json2.Any) !IxVisitorOptions {
	o := option_object(import_x_no_absolute_path, options, ['commonjs', 'amd', 'esmodule', 'ignore'])!
	return ix_visitor_options(o, IxVisitorOptions{
		commonjs: true
	})!
}

fn (mut c Checker) lint_import_x_no_absolute_path(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_absolute_path_options(c.rule_options(import_x_no_absolute_path))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for source in c.ix_sources(t, o) {
		stats.checked++
		if !importx.is_absolute(source.value) {
			continue
		}
		mut path := importx.posix_relative(importx.dirname(abs_path), source.value)
		// `.config/x` would be the name of a package.
		if path != '..' && !path.starts_with('../') {
			path = './' + path
		}
		finding := c.ix_source_finding(t, source.source, 'absolute', {})
		findings << c.ix_with_text(t, finding, source.source, js_json_stringify(json2.Any(path)))!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
