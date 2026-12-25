module rules

import json2
import time

// Port of the `import-x/avoid-namespace-import` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_avoid_namespace_import_messages = {
	'avoidNamespace': 'Avoid namespace imports, it leads to unused imports and prevents treeshaking.'
}

fn ix_avoid_namespace_import_options(options []json2.Any) ![]string {
	return option_object(import_x_avoid_namespace_import, options, ['allowList'])!.string_list('allowList')!
}

fn (mut c Checker) lint_import_x_avoid_namespace_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allowed := ix_avoid_namespace_import_options(c.rule_options(import_x_avoid_namespace_import))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .import_namespace_specifier || !t.visits(node) {
			continue
		}
		stats.checked++
		declaration := t.nodes[node].parent
		if t.string_of(declaration, .import_kind) or { '' } != 'type'
			&& ix_source_value(t, declaration) !in allowed {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'avoidNamespace'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
