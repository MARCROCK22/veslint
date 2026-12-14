module rules

import estree
import importx
import json2
import os
import time

// Port of the `import-x/no-unused-modules` rule of eslint-plugin-import-x 4.20.1, with its options.
//
// ESLint's plugin also changes its lists with each linted file. It matters for the files that are not in
// `src`: what they import counts for the files linted after them, which here are the ones after them in
// the list of files.

const ix_no_unused_modules_messages = {
	'notFound': 'No exports found'
	'unused':   "exported declaration '{{value}}' not used within other modules"
	'error':    ix_resolve_error
}

struct IxNoUnusedModules {
	usage           importx.UsageOptions
	missing_exports bool
	unused_exports  bool
	ignores_types   bool
}

fn ix_no_unused_modules_options(options []json2.Any) !IxNoUnusedModules {
	o := option_object(import_x_no_unused_modules, options, ['src', 'ignoreExports', 'missingExports',
		'unusedExports', 'ignoreUnusedTypeExports', 'suppressMissingFileEnumeratorAPIWarning'])!
	return IxNoUnusedModules{
		usage:           importx.UsageOptions{
			src:            if 'src' in o.values { o.string_list('src')! } else { [os.getwd()] }
			ignore_exports: o.string_list('ignoreExports')!
		}
		missing_exports: o.bool_value('missingExports')!
		unused_exports:  o.bool_value('unusedExports')!
		ignores_types:   o.bool_value('ignoreUnusedTypeExports')!
	}
}

// set_linted_files tells the facts of the modules the files of a run for which the rule looks for unused
// exports, given the configuration of each one.
pub fn set_linted_files(facts &importx.FactsStore, paths []string, configs []LintConfig) {
	mut out := []importx.LintedFile{}
	mut group := 0
	mut last := ''
	for i, path in paths {
		for rule in configs[i].rules {
			if rule.name != import_x_no_unused_modules {
				continue
			}
			o := ix_no_unused_modules_options(rule.options) or { continue }
			if !o.unused_exports {
				continue
			}
			mut src := o.usage.src.clone()
			mut ignore := o.usage.ignore_exports.clone()
			src.sort()
			ignore.sort()
			key := json2.encode([src, ignore])
			if key != last {
				last = key
				group++
			}
			out << importx.LintedFile{path, group}
		}
	}
	if out.len > 0 {
		mut store := unsafe { facts }
		store.set_linted(out)
	}
}

// ix_declared_exports ports forEachDeclarationIdentifier: the names an exported declaration has, and
// whether it is one of a type.
fn ix_declared_exports(t &estree.EsTree, declaration int) ([]string, bool) {
	if declaration < 0 {
		return []string{}, false
	}
	match t.typ(declaration) {
		.ts_interface_declaration, .ts_type_alias_declaration, .ts_enum_declaration {
			return [prm_name(t, prm_child(t, declaration, .id))], true
		}
		.function_declaration, .class_declaration {
			return [prm_name(t, prm_child(t, declaration, .id))], false
		}
		.variable_declaration {
			mut out := []string{}
			for declarator in t.list(declaration, .declarations) or { []int{} } {
				id := prm_child(t, declarator, .id)
				ids := match t.typ(id) {
					.object_pattern { ix_pattern_names(t, id) }
					.array_pattern {
						(t.list(id, .elements) or { []int{} }).filter(it >= 0 && t.typ(it) == .identifier)
					}
					else { [id] }
				}
				out << ids.map(prm_name(t, it))
			}
			return out, false
		}
		else {
			return []string{}, false
		}
	}
}

// ix_exports_nothing ports updateExportUsage for checkExportPresence.
fn (c &Checker) ix_exports_nothing(t &estree.EsTree) bool {
	for node in c.ix_program_body(t) {
		match t.typ(node) {
			.export_default_declaration, .export_all_declaration {
				return false
			}
			.export_named_declaration {
				declared, _ := ix_declared_exports(t, prm_child(t, node, .declaration))
				if declared.len > 0 || ix_specifiers(t, node).len > 0 {
					return false
				}
			}
			else {}
		}
	}
	return true
}

fn (mut c Checker) lint_import_x_no_unused_modules(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := ix_no_unused_modules_options(c.rule_options(import_x_no_unused_modules))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	stats.checked++
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut usage := &importx.ModuleUsage{}
	if o.unused_exports {
		mut graph := modules.modules_graph()
		usage = graph.usage(o.usage, os.getwd())!
	}
	if usage.is_ignored(abs_path) {
		return findings
	}
	if o.unused_exports && usage.has(abs_path) && !modules.resolver.is_package_entry(abs_path) {
		check := fn [c, t, o, usage, abs_path] (node int, name string, is_type bool) ?Finding {
			if (is_type && o.ignores_types) || usage.is_used(abs_path, name) {
				return none
			}
			return Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'unused'
				data:       {
					'value': name
				}
			}
		}
		for node in ix_nodes(t, [.export_default_declaration, .export_all_declaration,
			.export_named_declaration]) {
			match t.typ(node) {
				.export_default_declaration {
					findings << check(node, 'default', false) or { continue }
				}
				.export_all_declaration {
					exported := prm_child(t, node, .exported)
					if exported >= 0 {
						findings << check(node, ix_value(t, exported), t.string_of(node,
							.export_kind) or { '' } == 'type') or { continue }
					}
				}
				else {
					for specifier in ix_specifiers(t, node) {
						findings << check(specifier, ix_value(t, prm_child(t, specifier, .exported)),
							false) or { continue }
					}
					declared, is_type := ix_declared_exports(t, prm_child(t, node, .declaration))
					for name in declared {
						findings << check(node, name, is_type) or { continue }
					}
				}
			}
		}
	}
	if o.missing_exports && !o.ignores_types && c.ix_exports_nothing(t) {
		findings << Finding{
			stmt:       c.ix_program_start(t)
			message_id: 'notFound'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
