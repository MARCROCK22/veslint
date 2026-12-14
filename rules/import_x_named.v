module rules

import estree
import importx
import json2
import time

// Port of the `import-x/named` rule of eslint-plugin-import-x 4.20.1, with its option.

const ix_named_messages = {
	'notFound':     "{{name}} not found in '{{path}}'"
	'notFoundDeep': '{{name}} not found via {{deepPath}}'
	'error':        ix_resolve_error
}

fn ix_named_options(options []json2.Any) !bool {
	return option_object(import_x_named, options, ['commonjs'])!.bool_value('commonjs')!
}

// ix_named_finding is the report of a name the module does not export, none when it does.
fn (c &Checker) ix_named_finding(t &estree.EsTree, mut info importx.ModuleInfo, node int, name string, source string, abs_path string) ?Finding {
	deep := info.deep_export(name)
	if deep.found {
		return none
	}
	if deep.path.len > 1 {
		dir := importx.dirname(abs_path)
		return Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'notFoundDeep'
			data:       {
				'name':     name
				'deepPath': deep.path.map(importx.relative(dir, it)).join(' -> ')
			}
		}
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'notFound'
		data:       {
			'name': name
			'path': source
		}
	}
}

fn (mut c Checker) lint_import_x_named(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	commonjs := ix_named_options(c.rule_options(import_x_named))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut types := [estree.NodeType.import_declaration, .export_named_declaration]
	if commonjs {
		types << .variable_declarator
	}
	for node in ix_nodes(t, types) {
		if t.typ(node) == .variable_declarator {
			findings << c.ix_required_names(t, mut modules, node)
			continue
		}
		source := ix_source_value(t, node)
		imports := t.typ(node) == .import_declaration
		if prm_child(t, node, .source) < 0
			|| t.string_of(node, if imports {
				estree.Key.import_kind
			} else {
				estree.Key.export_kind
			}) or {
				''
			} == 'type' {
			continue
		}
		wanted := if imports {
			estree.NodeType.import_specifier
		} else {
			estree.NodeType.export_specifier
		}
		specifiers := ix_specifiers(t, node).filter(t.typ(it) == wanted)
		if specifiers.len == 0 {
			continue
		}
		stats.checked++
		mut info := modules.info(source) or { continue }
		if info.facts.format == .ambiguous {
			continue
		}
		if finding := c.ix_module_error(t, info, node) {
			findings << finding
			continue
		}
		for specifier in specifiers {
			if t.string_of(specifier, .import_kind) or { '' } == 'type' {
				continue
			}
			name := prm_child(t, specifier, if imports {
				estree.Key.imported
			} else {
				estree.Key.local
			})
			if finding := c.ix_named_finding(t, mut info, name, ix_value(t, name), source, abs_path) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}

// ix_required_names checks `const { a, b } = require('x')`, with the `commonjs` option.
fn (mut c Checker) ix_required_names(t &estree.EsTree, mut modules IxModules, node int) []Finding {
	mut findings := []Finding{}
	id := prm_child(t, node, .id)
	call := prm_child(t, node, .init)
	if id < 0 || t.typ(id) != .object_pattern || call < 0 || t.typ(call) != .call_expression {
		return findings
	}
	properties := t.list(id, .properties) or { return findings }
	args := t.list(call, .arguments) or { return findings }
	if properties.len == 0 || args.len == 0 {
		return findings
	}
	// The module is looked for before the callee is, so that an error of the resolution is told.
	source := ix_string(t, args[0]) or { return findings }
	mut info := modules.info(source) or { return findings }
	if !ix_is_static_require(t, call) || info.facts.format == .ambiguous || info.facts.error != none {
		return findings
	}
	for property in properties {
		key := prm_child(t, property, .key)
		if t.typ(property) != .property || key < 0 || t.typ(key) != .identifier {
			continue
		}
		if finding := c.ix_named_finding(t, mut info, key, prm_name(t, key), source, modules.file) {
			findings << finding
		}
	}
	return findings
}
