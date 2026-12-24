module rules

import importx
import time

// Port of the `import-x/no-named-as-default-member` rule of eslint-plugin-import-x 4.20.4.

const ix_no_named_as_default_member_messages = {
	'member': "Caution: `{{objectName}}` also has a named export `{{propName}}`. Check if you meant to write `import {{{propName}}} from '{{sourcePath}}'` instead."
	'error':  ix_resolve_error
}

// IxDefaultImport is a module whose default export the file imports.
struct IxDefaultImport {
	info   &importx.ModuleInfo
	source string
}

// IxLookup is a property the file takes from an object.
struct IxLookup {
	node int
	name string
}

fn (mut c Checker) lint_import_x_no_named_as_default_member(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut imports := map[string]IxDefaultImport{}
	for node in ix_nodes(t, [.import_default_specifier]) {
		declaration := t.nodes[node].parent
		source := ix_source_value(t, declaration)
		info := modules.info(source) or { continue }
		if finding := c.ix_module_error(t, info, declaration) {
			findings << finding
			continue
		}
		imports[prm_name(t, prm_child(t, node, .local))] = IxDefaultImport{info, source}
	}
	if imports.len == 0 {
		return modules.finish(findings)
	}
	// The objects in the order their first property is taken in.
	mut lookups := map[string][]IxLookup{}
	for node in ix_nodes(t, [.member_expression, .variable_declarator]) {
		if t.typ(node) == .member_expression {
			object := prm_child(t, node, .object)
			property := prm_child(t, node, .property)
			if object >= 0 && t.typ(object) == .identifier && property >= 0
				&& t.typ(property) in [.identifier, .private_identifier] {
				lookups[prm_name(t, object)] << IxLookup{node, prm_name(t, property)}
			}
			continue
		}
		id := prm_child(t, node, .id)
		init := prm_child(t, node, .init)
		if id < 0 || init < 0 || t.typ(id) != .object_pattern || t.typ(init) != .identifier {
			continue
		}
		for property in t.list(id, .properties) or { []int{} } {
			key := prm_child(t, property, .key)
			if key >= 0 && t.typ(key) == .identifier {
				lookups[prm_name(t, init)] << IxLookup{key, prm_name(t, key)}
			}
		}
	}
	for object, uses in lookups {
		imported := imports[object] or { continue }
		mut info := imported.info
		for use in uses {
			stats.checked++
			if use.name == 'default' || !info.has_explicit_export(use.name) {
				continue
			}
			kind := info.export_kind(use.name, false)
			if kind.answer == .found && kind.kind == .type {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, use.node)
				message_id: 'member'
				data:       {
					'objectName': object
					'propName':   use.name
					'sourcePath': imported.source
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
