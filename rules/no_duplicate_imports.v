module rules

import estree
import json2
import time

// Port of the `no-duplicate-imports` rule of ESLint 10.17.0.

const ndimp_messages = {
	'import':   "'{{module}}' import is duplicated."
	'importAs': "'{{module}}' import is duplicated as export."
	'export':   "'{{module}}' export is duplicated."
	'exportAs': "'{{module}}' export is duplicated as import."
}

struct NdimpOptions {
	include_exports             bool
	allow_separate_type_imports bool
}

fn ndimp_options(options []json2.Any) !NdimpOptions {
	o := option_object(no_duplicate_imports, options, ['includeExports', 'allowSeparateTypeImports'])!
	return NdimpOptions{
		include_exports:             o.bool_value('includeExports')!
		allow_separate_type_imports: o.bool_value('allowSeparateTypeImports')!
	}
}

// NdimpKind is what getImportExportType tells apart.
enum NdimpKind {
	side_effect // or an `export {} from`
	default_
	named
	namespace
	export_all
}

// NdimpDeclaration is an import or an export with a source.
struct NdimpDeclaration {
	is_export bool
	is_type   bool // `importKind` or `exportKind` is "type"
	kind      NdimpKind
}

fn ndimp_declaration(t &estree.EsTree, node int) NdimpDeclaration {
	is_export := t.typ(node) != .import_declaration
	mut kind := NdimpKind.side_effect
	if t.typ(node) == .export_all_declaration {
		kind = if cna_child(t, node, .exported) >= 0 { .namespace } else { .export_all }
	} else {
		for specifier in t.list(node, .specifiers) or { []int{} } {
			// The first one that is not the default, or the default.
			match t.typ(specifier) {
				.import_namespace_specifier {
					kind = .namespace
				}
				.import_default_specifier {
					kind = .default_
					continue
				}
				else {
					kind = .named
				}
			}
			break
		}
	}
	declared := t.string_of(node, if is_export {
		estree.Key.export_kind
	} else {
		estree.Key.import_kind
	}) or {
		''
	}
	return NdimpDeclaration{
		is_export: is_export
		is_type:   declared == 'type'
		kind:      kind
	}
}

// can_merge ports isImportExportCanBeMerged.
fn (a &NdimpDeclaration) can_merge(b &NdimpDeclaration) bool {
	if a.is_type && b.is_type && ((a.kind == .default_ && b.kind == .named)
		|| (b.kind == .default_ && a.kind == .named)) {
		return false
	}
	if (a.kind == .export_all && b.kind !in [.export_all, .side_effect])
		|| (b.kind == .export_all && a.kind !in [.export_all, .side_effect]) {
		return false
	}
	return !((a.kind == .namespace && b.kind == .named)
		|| (b.kind == .namespace && a.kind == .named))
}

// repeats ports shouldReportImportExport: it can be merged with one of the earlier declarations that are
// imports, or exports.
fn (d &NdimpDeclaration) repeats(earlier []NdimpDeclaration, exports bool, o &NdimpOptions) bool {
	for other in earlier {
		if other.is_export == exports
			&& (!o.allow_separate_type_imports || d.is_type == other.is_type)
			&& d.can_merge(other) {
			return true
		}
	}
	return false
}

fn (mut c Checker) lint_no_duplicate_imports(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := ndimp_options(c.rule_options(no_duplicate_imports))!
	file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	mut modules := map[string][]NdimpDeclaration{}
	for step in file.steps {
		node := step.node
		if step.leave || !(t.typ(node) == .import_declaration || (o.include_exports
			&& t.typ(node) in [.export_named_declaration, .export_all_declaration])) {
			continue
		}
		source := js_trim(t.string_of(cna_child(t, node, .source), .value) or { '' })
		if source == '' {
			continue
		}
		stats.checked++
		declaration := ndimp_declaration(t, node)
		earlier := modules[source] or { []NdimpDeclaration{} }
		mut found := []string{}
		if declaration.repeats(earlier, declaration.is_export, o) {
			found << if declaration.is_export { 'export' } else { 'import' }
		}
		if o.include_exports && declaration.repeats(earlier, !declaration.is_export, o) {
			found << if declaration.is_export { 'exportAs' } else { 'importAs' }
		}
		for message_id in found {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: message_id
				data:       {
					'module': source
				}
			}
		}
		modules[source] << declaration
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
