module rules

import estree
import importx
import json2
import time

// Port of the `import-x/avoid-importing-barrel-files` rule of eslint-plugin-import-x 4.20.4, with its
// options.

const ix_avoid_importing_barrel_files_messages = {
	'avoidImport': 'The imported module "{{specifier}}" is a barrel file, which leads to importing a module graph of at least {{amount}} modules, which exceeds the maximum allowed size of {{maxModuleGraphSizeAllowed}} modules'
	'error':       ix_resolve_error
}

struct IxAvoidImportingBarrelFiles {
	allowed   []string
	max_graph f64
	amount    f64
}

fn ix_avoid_importing_barrel_files_options(options []json2.Any) !IxAvoidImportingBarrelFiles {
	o := option_object(import_x_avoid_importing_barrel_files, options, ['allowList',
		'maxModuleGraphSizeAllowed', 'amountOfExportsToConsiderModuleAsBarrel'])!
	return IxAvoidImportingBarrelFiles{
		allowed:   o.string_list('allowList')!
		max_graph: ix_number(o, 'maxModuleGraphSizeAllowed', 20)!
		amount:    ix_number(o, 'amountOfExportsToConsiderModuleAsBarrel', 3)!
	}
}

// ix_is_erased ports isTypeOnly: the statement that names the module is erased.
fn ix_is_erased(t &estree.EsTree, importer int) bool {
	match t.typ(importer) {
		.import_declaration {
			specifiers := ix_specifiers(t, importer)
			return t.string_of(importer, .import_kind) or { '' } == 'type'
				|| (specifiers.len > 0 && specifiers.all(t.typ(it) == .import_specifier
					&& t.string_of(it, .import_kind) or { '' } == 'type'))
		}
		.export_named_declaration {
			specifiers := ix_specifiers(t, importer)
			return t.string_of(importer, .export_kind) or { '' } == 'type'
				|| (specifiers.len > 0
					&& specifiers.all(t.string_of(it, .export_kind) or { '' } == 'type'))
		}
		.export_all_declaration {
			return t.string_of(importer, .export_kind) or { '' } == 'type'
		}
		.ts_import_equals_declaration {
			return t.string_of(importer, .import_kind) or { '' } == 'type'
		}
		else {
			return false
		}
	}
}

// ix_module_graph_size ports countModuleGraphSize: the modules that loading one loads, up to a limit.
fn ix_module_graph_size(entry &importx.ModuleInfo, limit f64) int {
	mut visited := map[string]bool{}
	mut queue := [entry]
	for queue.len > 0 && f64(visited.len) <= limit {
		mut info := queue.pop()
		if info.path in visited {
			continue
		}
		visited[info.path] = true
		for edge in info.imports() {
			if edge.declarations.all(it.types_only) || edge.path in visited {
				continue
			}
			queue << info.imported_module(edge) or { continue }
		}
	}
	return visited.len
}

fn (mut c Checker) lint_import_x_avoid_importing_barrel_files(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_avoid_importing_barrel_files_options(c.rule_options(import_x_avoid_importing_barrel_files))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	for source in c.ix_sources(t, IxVisitorOptions{ commonjs: true }) {
		stats.checked++
		if ix_is_erased(t, source.importer) || source.value in o.allowed {
			continue
		}
		mut info := modules.info(source.value) or { continue }
		count := info.facts.export_count
		if count >= 0 && f64(count) <= o.amount && !info.has_source_default() {
			continue
		}
		surface := info.surface() or { continue }
		if surface.exports <= surface.declarations || f64(surface.exports) <= o.amount {
			continue
		}
		size := ix_module_graph_size(info, o.max_graph)
		if f64(size) > o.max_graph {
			findings << Finding{
				stmt:       c.es_tree_position(t, source.source)
				message_id: 'avoidImport'
				data:       {
					'specifier':                 source.value
					'amount':                    size.str()
					'maxModuleGraphSizeAllowed': js_number_to_string(o.max_graph)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
