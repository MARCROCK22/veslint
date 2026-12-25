module rules

import estree
import importx
import time

// Port of the `import-x/export` rule of eslint-plugin-import-x 4.20.4.

const ix_export_messages = {
	'noNamed':      "No named exports found in module '{{module}}'."
	'multiDefault': 'Multiple default exports.'
	'multiNamed':   "Multiple exports of name '{{name}}'."
	'error':        ix_resolve_error
}

// IxStarExport is an `export *` that may bring a name in.
struct IxStarExport {
	node int
mut:
	remote &importx.ModuleInfo
}

// IxNamedExports are the exports of a name in a scope, by the space of declarations each one takes.
struct IxNamedExports {
mut:
	value []int
	types []int
	stars []IxStarExport
	// Namespaces that only declare types. They merge with a value, but not with the alias of a namespace
	// (`export * as X`), which is an import.
	type_only_namespaces []int
}

fn ix_add_node(mut nodes []int, node int) {
	if node !in nodes {
		nodes << node
	}
}

// IxExports has the exports of a file, by the scope and the name.
struct IxExports {
	t &estree.EsTree
mut:
	scopes map[string]map[string]int
	all    []IxNamedExports
}

fn (mut e IxExports) named(name string, scope string) &IxNamedExports {
	if scope !in e.scopes {
		e.scopes[scope] = map[string]int{}
	}
	at := e.scopes[scope][name] or {
		e.scopes[scope][name] = e.all.len
		e.all << IxNamedExports{}
		e.all.len - 1
	}
	return unsafe { &e.all[at] }
}

fn (mut e IxExports) add(name string, node int, scope string, is_type bool) {
	mut exports := e.named(name, scope)
	if is_type {
		ix_add_node(mut exports.types, node)
	} else {
		ix_add_node(mut exports.value, node)
	}
}

// parent_type is the type of the parent of a node.
fn (e &IxExports) parent_type(node int) estree.NodeType {
	return e.t.typ(e.t.nodes[node].parent)
}

// declaration_type ports declarationType.
fn (e &IxExports) declaration_type(node int) estree.NodeType {
	return if e.t.typ(node) == .export_default_declaration {
		e.t.typ(prm_child(e.t, node, .declaration))
	} else {
		e.parent_type(node)
	}
}

// merge_declarations ports removeTypescriptFunctionOverloads and removeMergedInterfaces.
fn (e &IxExports) merge_declarations(nodes []int) []int {
	implemented := nodes.any(e.declaration_type(it) == .function_declaration)
	mut overloads, mut interfaces := 0, 0
	mut out := []int{cap: nodes.len}
	for node in nodes {
		typ := e.declaration_type(node)
		if typ == .ts_declare_function {
			overloads++
			if implemented || overloads > 1 {
				continue
			}
		} else if typ == .ts_interface_declaration {
			interfaces++
			if interfaces > 1 {
				continue
			}
		}
		out << node
	}
	return out
}

// is_namespace_merging ports isTypescriptNamespaceMerging.
fn (e &IxExports) is_namespace_merging(nodes []int) bool {
	mut types := []estree.NodeType{}
	mut others, mut implementations := 0, 0
	for node in nodes {
		typ := e.parent_type(node)
		if typ !in types {
			types << typ
		}
		if typ != .ts_module_declaration {
			others++
		}
		if typ == .function_declaration {
			implementations++
		}
	}
	if estree.NodeType.ts_module_declaration !in types {
		return false
	}
	function_merges := implementations <= 1
		&& ((types.len == 2 && (estree.NodeType.function_declaration in types || estree.NodeType.ts_declare_function in types))
			|| (types.len == 3 && estree.NodeType.function_declaration in types && estree.NodeType.ts_declare_function in types))
	return types.len == 1 || function_merges
		|| (types.len == 2 && (estree.NodeType.class_declaration in types || estree.NodeType.ts_enum_declaration in types)
			&& others == 1)
}

// skips_namespace ports shouldSkipTypescriptNamespace, for names whose declarations do not merge.
fn (e &IxExports) skips_namespace(node int, nodes []int) bool {
	return e.parent_type(node) == .ts_module_declaration
		&& nodes.any(e.parent_type(it) in [.ts_enum_declaration, .class_declaration,
			.function_declaration, .ts_declare_function])
}

// ix_is_type_only_namespace ports isTypeOnlyNamespace: a namespace that only declares types.
fn ix_is_type_only_namespace(t &estree.EsTree, node int) bool {
	block := prm_child(t, node, .body)
	if block < 0 {
		return false
	}
	for statement in ix_body(t, block) {
		exported := t.typ(statement) == .export_named_declaration
		declaration := if exported { prm_child(t, statement, .declaration) } else { statement }
		if declaration < 0 {
			return false
		}
		only_types := match t.typ(declaration) {
			.ts_interface_declaration, .ts_type_alias_declaration {
				true
			}
			.ts_module_declaration {
				ix_is_type_only_namespace(t, declaration)
			}
			.ts_import_equals_declaration {
				!exported && t.typ(prm_child(t, declaration, .module_reference)) != .ts_external_module_reference
			}
			else {
				false
			}
		}
		if !only_types {
			return false
		}
	}
	return true
}

fn ix_namespace_name(t &estree.EsTree, id int) string {
	return match t.typ(id) {
		.identifier {
			prm_name(t, id)
		}
		.literal {
			js_json_quote(ix_value(t, id))
		}
		.ts_qualified_name {
			'${ix_namespace_name(t, prm_child(t, id, .left))}/${prm_name(t, prm_child(t, id, .right))}'
		}
		else {
			'this'
		}
	}
}

// ix_namespace_key ports namespaceKey: declarations of a namespace in a scope share their members.
fn ix_namespace_key(t &estree.EsTree, node int) string {
	if t.string_of(node, .kind) or { '' } == 'global' {
		return 'declare global'
	}
	mut container := t.nodes[node].parent
	mut exported := false
	if t.typ(container) == .export_named_declaration {
		container = t.nodes[container].parent
		exported = true
	}
	mut scope := 'root'
	if t.typ(container) == .ts_module_block {
		scope = ix_namespace_key(t, t.nodes[container].parent)
		if !exported {
			scope += '#${t.nodes[container].start}'
		}
	}
	return '${scope}/${ix_namespace_name(t, prm_child(t, node, .id))}'
}

// ix_export_scope ports getParent.
fn ix_export_scope(t &estree.EsTree, node int) string {
	parent := t.nodes[node].parent
	return if parent >= 0 && t.typ(parent) == .ts_module_block {
		ix_namespace_key(t, t.nodes[parent].parent)
	} else {
		'root'
	}
}

fn (mut c Checker) lint_import_x_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut e := IxExports{
		t: t
	}
	for node in ix_nodes(t, [.export_default_declaration, .export_specifier, .export_named_declaration,
		.export_all_declaration]) {
		stats.checked++
		match t.typ(node) {
			.export_default_declaration {
				e.add('default', node, ix_export_scope(t, node), false)
			}
			.export_specifier {
				parent := t.nodes[node].parent
				exported := prm_child(t, node, .exported)
				e.add(ix_value(t, exported), exported, ix_export_scope(t, parent),
					t.string_of(node, .export_kind) or { '' } == 'type'
						|| t.string_of(parent, .export_kind) or { '' } == 'type')
			}
			.export_named_declaration {
				declaration := prm_child(t, node, .declaration)
				if declaration < 0 {
					continue
				}
				scope := ix_export_scope(t, node)
				if t.typ(declaration) == .ts_module_declaration
					&& ix_is_type_only_namespace(t, declaration) {
					id := prm_child(t, declaration, .id)
					name := ix_namespace_name(t, id)
					mut exports := e.named(if t.typ(id) == .ts_qualified_name {
						name.all_before('/')
					} else {
						name
					}, scope)
					ix_add_node(mut exports.type_only_namespaces, id)
					continue
				}
				if t.typ(declaration) == .variable_declaration {
					for declarator in t.list(declaration, .declarations) or { []int{} } {
						for id in ix_pattern_names(t, prm_child(t, declarator, .id)) {
							e.add(prm_name(t, id), id, scope, false)
						}
					}
					continue
				}
				id := prm_child(t, declaration, .id)
				if id >= 0 {
					name := ix_namespace_name(t, id)
					e.add(if t.typ(id) == .ts_qualified_name { name.all_before('/') } else { name },
						id, scope, ix_declaration_kind(t, declaration) == .type)
				}
			}
			else {
				exported := prm_child(t, node, .exported)
				if exported >= 0 {
					// Even with `export type`, the name is the alias of a namespace: it is a value.
					e.add(ix_value(t, exported), exported, ix_export_scope(t, node), false)
					continue
				}
				source := ix_source_value(t, node)
				mut info := modules.info(source) or { continue }
				if finding := c.ix_module_error(t, info, node) {
					findings << finding
					continue
				}
				scope := ix_export_scope(t, node)
				mut any := false
				for name in info.export_names() {
					if name != 'default' {
						any = true
						mut exports := e.named(name, scope)
						exports.stars << IxStarExport{node, info}
					}
				}
				if !any {
					findings << Finding{
						stmt:       c.es_tree_position(t, prm_child(t, node, .source))
						message_id: 'noNamed'
						data:       {
							'module': source
						}
					}
				}
			}
		}
	}
	for _, exports in e.scopes {
		for name, at in exports {
			for node in e.repeated(mut e.all[at], name) {
				findings << if name == 'default' {
					Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'multiDefault'
					}
				} else {
					Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'multiNamed'
						data:       {
							'name': name
						}
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}

// repeated are the exports of a name to report (Program:exit).
fn (e &IxExports) repeated(mut exports IxNamedExports, name string) []int {
	t := e.t
	mut out := []int{}
	if exports.stars.len + exports.value.len + exports.types.len +
		exports.type_only_namespaces.len <= 1 {
		return out
	}
	for mut star in exports.stars {
		kind := star.remote.export_kind(name, t.string_of(star.node, .export_kind) or { '' } == 'type')
		if kind.answer == .missing {
			continue
		}
		// One that cannot be read counts as a value.
		if kind.answer == .unread || kind.kind != .type {
			ix_add_node(mut exports.value, star.node)
		}
		if kind.answer == .found && kind.kind != .value {
			ix_add_node(mut exports.types, star.node)
		}
	}
	if exports.value.any(t.typ(it) != .export_all_declaration
		&& e.parent_type(it) == .export_all_declaration) {
		for node in exports.type_only_namespaces {
			ix_add_node(mut exports.value, node)
		}
	}
	// A class or an enum of the file is also a type, which collides with one an `export *` brings in.
	if exports.types.any(t.typ(it) == .export_all_declaration) {
		for node in exports.value {
			if ix_declaration_kind(t, t.nodes[node].parent) == .both {
				ix_add_node(mut exports.types, node)
			}
		}
	}
	// A specifier that is only a type is an alias, which also collides with a value.
	if exports.value.any(t.typ(it) != .export_all_declaration
		&& e.declaration_type(it) != .ts_declare_function) {
		for node in exports.types {
			if e.parent_type(node) == .export_specifier {
				ix_add_node(mut exports.value, node)
			}
		}
	}
	for declared in [exports.value, exports.types] {
		nodes := e.merge_declarations(declared)
		if nodes.len <= 1 || e.is_namespace_merging(nodes) {
			continue
		}
		for node in nodes {
			if node !in out && !e.skips_namespace(node, nodes) {
				out << node
			}
		}
	}
	return out
}
