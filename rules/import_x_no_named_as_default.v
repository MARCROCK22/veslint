module rules

import time

// Port of the `import-x/no-named-as-default` rule of eslint-plugin-import-x 4.20.1.

const ix_no_named_as_default_messages = {
	'default': "Using exported name '{{name}}' as identifier for default export."
	'error':   ix_resolve_error
}

fn (mut c Checker) lint_import_x_no_named_as_default(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	for node in ix_nodes(t, [.import_default_specifier]) {
		stats.checked++
		name := prm_name(t, prm_child(t, node, .local))
		declaration := t.nodes[node].parent
		mut info := modules.info(ix_source_value(t, declaration)) or { continue }
		if finding := c.ix_module_error(t, info, declaration) {
			findings << finding
			continue
		}
		if info.get_export('default').answer != .found || !info.has_export(name)
			|| !info.has_explicit_export('default') || !info.has_explicit_export(name) {
			continue
		}
		// A default that is a value may have the name of a type the module exports.
		if t.string_of(declaration, .import_kind) or { '' } != 'type' {
			named := info.export_kind(name, false)
			default_kind := info.export_kind('default', false)
			if named.answer == .found && named.kind == .type && default_kind.answer == .found
				&& default_kind.kind == .value {
				continue
			}
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'default'
			data:       {
				'name': name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
