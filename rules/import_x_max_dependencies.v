module rules

import json2
import time

// Port of the `import-x/max-dependencies` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_max_dependencies_messages = {
	'max': 'Maximum number of dependencies ({{max}}) exceeded.'
}

struct IxMaxDependencies {
	max                 f64
	ignore_type_imports bool
}

fn ix_max_dependencies_options(options []json2.Any) !IxMaxDependencies {
	o := option_object(import_x_max_dependencies, options, ['max', 'ignoreTypeImports'])!
	return IxMaxDependencies{
		max:                 ix_number(o, 'max', 10)!
		ignore_type_imports: o.bool_value('ignoreTypeImports')!
	}
}

fn (mut c Checker) lint_import_x_max_dependencies(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_max_dependencies_options(c.rule_options(import_x_max_dependencies))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut dependencies := map[string]bool{}
	mut last := -1
	for source in c.ix_sources(t, commonjs: true) {
		stats.checked++
		// `'importKind' in node && node.importKind !== 'type'`: only an import has an importKind.
		kind := t.string_of(source.importer, .import_kind) or { '' }
		if !o.ignore_type_imports || (kind != '' && kind != 'type') {
			dependencies[source.value] = true
		}
		last = source.source
	}
	if last >= 0 && f64(dependencies.len) > o.max {
		findings << Finding{
			stmt:       c.es_tree_position(t, last)
			message_id: 'max'
			data:       {
				'max': js_number_to_string(o.max)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
