module rules

import estree
import importx
import json2
import jsregexp
import os

// The modules a file names for the rules of eslint-plugin-import-x 4.20.4 (the importx module).

// ix_categories are the ranges of node-exports-info 1.6.2 with their categories, from the most
// restrictive one on (selectMostRestrictive of `resolve`), which does not know the one of 16.9.
const ix_categories = [
	['< 12.17', 'pre-exports'],
	['13.0 - 13.2', 'broken'],
	['13.3 - 13.6', 'experimental'],
	['13.7 - 13.12', 'conditions'],
	['12.17 - 12.19 || ^13.13 || 14.0 - 14.12', 'broken-dir-slash-conditions'],
	['^12.20 || 14.13 - 14.18 || 15.x || 16.0 - 16.8', 'patterns'],
	['^14.19 || 16.10 - 16.13', 'pattern-trailers'],
	['^16.14', 'pattern-trailers+json-imports'],
	['17.0', 'pattern-trailers-no-dir-slash'],
	['17.1 - 19 || 20 - 20.18 || ^21 || 22 - 22.11', 'pattern-trailers-no-dir-slash+json-imports'],
	['23 - 23.5 || 22.12 - 22.17 || ^20.19', 'require-esm'],
	['23.6 - 24.13 || 25 - 25.3 || ^22.18', 'strips-types'],
	['^24.14 || >= 25.4', 'subpath-imports-slash'],
]

// ix_semver6_range is a range as the semver 6 of node-exports-info reads it: `12.x` ends at `<13.0.0`,
// which is `<13.0.0-0` for semver 7.
fn ix_semver6_range(re &VsemRe, text string) !VsemRange {
	mut set := []VsemSimple{}
	for simple in re.range(text)!.set {
		mut comps := []VsemComp{}
		for comp in simple.comps {
			comps << if comp.operator == '<' && comp.value.ends_with('-0') {
				re.comparator(comp.value#[..-2])!
			} else {
				comp
			}
		}
		set << VsemSimple{
			comps: comps
		}
	}
	return VsemRange{
		set: set
	}
}

// ix_exports_category ports getCategoriesForRange and selectMostRestrictive.
fn ix_exports_category(range string) !string {
	re := vsem_re()!
	given := ix_semver6_range(re, range)!
	for pair in ix_categories {
		if re.intersects(given, ix_semver6_range(re, pair[0])!) {
			return pair[1]
		}
	}
	return ''
}

// new_modules is what the `import-x/*` rules of one thread know of the modules of a run, with the facts
// the threads share.
pub fn new_modules(facts &importx.FactsStore) &importx.Modules {
	mut modules := importx.new_modules(ix_exports_category)
	modules.facts = facts
	return modules
}

// new_module_facts is where the threads of a run keep what the text of each module says.
pub fn new_module_facts() &importx.FactsStore {
	return importx.new_facts_store(ix_parse_module)
}

// share_modules makes the Checker use `modules`, for the checkers of a thread not to read the same files
// again. A Checker without them has its own.
pub fn (mut c Checker) share_modules(modules &importx.Modules) {
	c.ix_modules = modules
}

// import_x_module_rules are the rules that tell nothing with a resolver veslint does not run.
const import_x_module_rules = [import_x_avoid_importing_barrel_files, import_x_default,
	import_x_export, import_x_extensions, import_x_named, import_x_namespace, import_x_no_cycle,
	import_x_no_deprecated, import_x_no_named_as_default, import_x_no_named_as_default_member,
	import_x_no_rename_default, import_x_no_unused_modules, import_x_no_duplicates,
	import_x_no_extraneous_dependencies, import_x_no_internal_modules, import_x_no_nodejs_modules,
	import_x_no_relative_packages, import_x_no_relative_parent_imports, import_x_no_restricted_paths,
	import_x_no_self_import, import_x_no_self_package_import, import_x_no_unresolved,
	import_x_no_useless_path_segments, import_x_order]

// unsupported_resolver is the name of a resolver of the settings that veslint does not run, when one of
// the rules that are on needs it for the file; '' without one.
pub fn unsupported_resolver(mut modules importx.Modules, active []string, settings map[string]json2.Any, file string) string {
	if settings.len == 0 || !active.any(it in import_x_module_rules) {
		return ''
	}
	mut resolver := modules.resolver(settings, os.getwd())
	return resolver.unsupported(file)
}

// IxModules is what a rule asks about the modules of the file being linted: as ESLint, it reports the
// first error of the resolution once for each rule.
struct IxModules {
	file     string
	settings map[string]json2.Any
	given    importx.GraphSettings
mut:
	resolver &importx.Resolver
	// What other modules export, asked through modules_graph.
	graph &importx.ModuleGraph = unsafe { nil }
	store &importx.Modules     = unsafe { nil }
	error string
}

fn (mut c Checker) ix_module_store() &importx.Modules {
	if c.ix_modules == unsafe { nil } {
		c.ix_modules = new_modules(new_module_facts())
	}
	return c.ix_modules
}

// ix_modules_of gives a rule the modules of a file; none when the settings have a resolver veslint does
// not run, with which the rule tells nothing (unsupported_resolver names it for the warning).
fn (mut c Checker) ix_modules_of(abs_path string) ?IxModules {
	mut resolver := c.ix_module_store().resolver(c.settings, os.getwd())
	if resolver.unsupported(abs_path) != '' {
		return none
	}
	return IxModules{
		file:     abs_path
		resolver: resolver
		store:    c.ix_module_store()
		settings: c.settings
		given:    importx.GraphSettings{
			parser:    if c.is_vue() && c.language.import_x_parser == '' {
				importx.ParserKind.vue
			} else if c.is_svelte() && c.language.import_x_parser == '' {
				importx.ParserKind.svelte
			} else if c.language.import_x_parser == '' {
				importx.ParserKind.typescript
			} else {
				importx.parser_kind(c.language.import_x_parser)
			}
			no_parse:  c.language.import_x_no_parse
			jsx:       c.language.jsx
			tsconfigs: c.language.import_x_tsconfigs.map(if it == '' { abs_path } else { it })
		}
	}
}

// modules_graph is what the modules of the run export.
fn (mut m IxModules) modules_graph() &importx.ModuleGraph {
	if m.graph == unsafe { nil } {
		m.graph = m.store.graph(m.settings, os.getwd(), m.given, m.file)
	}
	return m.graph
}

// info ports ModuleInfo.get: the module a name is, none when it is not found or is not one.
fn (mut m IxModules) info(name string) ?&importx.ModuleInfo {
	path := m.path(name)
	mut graph := m.modules_graph()
	return graph.get(path)
}

// ix_module_error ports reportModuleParseErrors: the report of a module that does not parse on the
// source of the declaration that names it.
fn (c &Checker) ix_module_error(t &estree.EsTree, info &importx.ModuleInfo, declaration int) ?Finding {
	problem := info.facts.error?
	source := prm_child(t, declaration, .source)
	return if source < 0 { none } else { c.ix_source_error(t, problem, source) }
}

fn (c &Checker) ix_source_error(t &estree.EsTree, problem importx.ModuleError, source int) Finding {
	place := if problem.line < 0 {
		'undefined:undefined'
	} else {
		'${problem.line}:${problem.column}'
	}
	return Finding{
		stmt:       c.es_tree_position(t, source)
		message_id: 'error'
		data:       {
			'error': "Parse errors in imported module '${ix_value(t, source)}': ${problem.message} (${place})"
		}
	}
}

// resolve ports resolve(name, context): none for a module that is not found, '' for one of node.
fn (mut m IxModules) resolve(name string) ?string {
	found := m.resolver.resolve(name, m.file, m.file) or {
		if m.error == '' {
			m.error = err.msg()
		}
		return none
	}
	return if found.found { found.path } else { none }
}

// path is the file of a module, '' without one.
fn (mut m IxModules) path(name string) string {
	return m.resolve(name) or { '' }
}

// kind ports importType.
fn (mut m IxModules) kind(name string) importx.ImportKind {
	return m.resolver.kind(name, m.file, m.path(name))
}

// kind_at ports typeTest with the path of the module.
fn (mut m IxModules) kind_at(name string, path string) importx.ImportKind {
	return m.resolver.kind(name, m.file, path)
}

// finish gives the findings of the rule with the error of the resolution, if there was one.
fn (m &IxModules) finish(findings []Finding) []Finding {
	if m.error == '' {
		return findings
	}
	mut out := [
		Finding{
			message_id:   'error'
			data:         {
				'error': 'Resolve error: ${m.error}'
			}
			fixed_line:   1
			fixed_column: 1
			no_end:       true
		},
	]
	out << findings
	return out
}

// ix_resolve_error is the message of the resolution's error, which the plugin reports without an id.
const ix_resolve_error = '{{error}}'

// ix_visitor_options reads the options of moduleVisitor over the ones a rule starts with.
fn ix_visitor_options(o OptionObject, base IxVisitorOptions) !IxVisitorOptions {
	mut ignore := []jsregexp.JsRegex{}
	if list := o.values['ignore'] {
		if list !is []json2.Any {
			return error('option `ignore` of `${o.rule}` must be a list')
		}
		for item in list.as_array() {
			ignore << importx.regexp_of(item) or {
				return error('option `ignore` of `${o.rule}` must be a list of regular expressions')
			}
		}
	}
	return IxVisitorOptions{
		esmodule: if 'esmodule' in o.values { o.bool_value('esmodule')! } else { base.esmodule }
		commonjs: if 'commonjs' in o.values { o.bool_value('commonjs')! } else { base.commonjs }
		amd:      if 'amd' in o.values { o.bool_value('amd')! } else { base.amd }
		ignore:   ignore
	}
}

// ix_texts_among are the texts of an option that is a list of anything.
fn ix_texts_among(o OptionObject, key string) []string {
	return (o.values[key] or { return [] }).as_array().filter(it is string).map(it.str())
}

// ix_source_finding is a report on the text that names a module.
fn (c &Checker) ix_source_finding(t &estree.EsTree, source int, message_id string, data map[string]string) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, source)
		message_id: message_id
		data:       data
	}
}

// ix_is_type_only ports isTypeOnlyImportOrExport.
fn ix_is_type_only(t &estree.EsTree, node int) bool {
	if t.string_of(node, .import_kind) or { '' } == 'type'
		|| t.string_of(node, .export_kind) or { '' } == 'type' {
		return true
	}
	specifiers := t.list(node, .specifiers) or { return false }
	return specifiers.len > 0
		&& specifiers.all(t.string_of(it, .import_kind) or { '' } == 'type' || t.string_of(it, .export_kind) or { '' } == 'type')
}

// ix_with_text gives a finding the fix that puts `text` in the place of the text that names a module.
fn (mut c Checker) ix_with_text(t &estree.EsTree, finding Finding, source int, text string) !Finding {
	return c.with_fixes(finding, [
		fix_replace_range(t.nodes[source].start, t.nodes[source].end, text),
	])!
}
