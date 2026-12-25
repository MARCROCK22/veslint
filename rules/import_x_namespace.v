module rules

import estree
import importx
import json2
import os
import offsets
import time
import treesitter { Ident }
import tsparse

// Port of the `import-x/namespace` rule of eslint-plugin-import-x 4.20.4, with its option.

const ix_namespace_messages = {
	'noNamesFound':            "No exported names found in module '{{module}}'."
	'computedReference':       "Unable to validate computed reference to imported namespace '{{namespace}}'."
	'namespaceMember':         "Assignment to member of namespace '{{namespace}}'."
	'topLevelNames':           'Only destructure top-level names.'
	'notFoundInNamespace':     "'{{name}}' not found in imported namespace '{{namepath}}'."
	'notFoundInNamespaceDeep': "'{{name}}' not found in deeply imported namespace '{{namepath}}'."
	'error':                   ix_resolve_error
}

fn ix_namespace_options(options []json2.Any) !bool {
	return option_object(import_x_namespace, options, ['allowComputed'])!.bool_value('allowComputed')!
}

// ix_module_references are the identifiers that name a variable of the module scope with one of the
// names (declaredScope of the plugin is `module`), by their node.
fn (mut c Checker) ix_module_references(root C.vt_node, t &estree.EsTree, names []string) map[int]bool {
	mut out := map[int]bool{}
	tree := c.scope_tree(root)
	for scope in tree.scopes {
		if scope.kind != .esmodule {
			continue
		}
		for name in names {
			variable := scope.own[name] or { continue }
			for reference in tree.variables[variable].references {
				if node := c.es_index_of(t, tree.references[reference].identifier) {
					out[node] = true
				}
			}
		}
	}
	return out
}

// ix_has_value_export ports hasValueExport: a name exported only as a type is not in the namespace.
fn ix_has_value_export(mut info importx.ModuleInfo, name string) bool {
	return info.has_export(name) && info.may_expose_value(name)
}

// ix_may_have_type ports the part of the rule for a type of a module that is not TypeScript: one its
// comments declare, or any when its types may come from somewhere else.
fn (mut c Checker) ix_may_have_type(mut info importx.ModuleInfo, name string) bool {
	extension := importx.extname(info.path)
	if extension in ['.ts', '.tsx', '.mts', '.cts', '.mtsx', '.ctsx'] {
		return false
	}
	if info.has_stars() || info.path.replace('\\', '/').contains('/node_modules/') {
		return true
	}
	mut store := c.ix_module_store()
	types := store.typedefs[info.path] or {
		read := ix_jsdoc_types(info.path)
		store.typedefs[info.path] = read
		read
	}
	return types.unknown || name in types.names
}

// ix_jsdoc_types ports readJsdocTypeNames: the names of the `@typedef` and `@callback` of a file.
fn ix_jsdoc_types(path string) importx.TypeNames {
	unknown := importx.TypeNames{
		unknown: true
	}
	raw := os.read_file(path) or { return unknown }
	decoded, _ := offsets.decode_utf8(raw)
	text, _ := offsets.strip_bom(decoded)
	src := ix_hashbang_comment(text)
	parser := treesitter.new_tsx_parser() or { return unknown }
	defer {
		parser.close()
	}
	parsed := tsparse.parse(parser.ts_parser(), src, path) or { return unknown }
	defer {
		treesitter.rows_free(parsed.rows)
	}
	if parsed.rejected {
		return unknown
	}
	mut found := []string{}
	for node in treesitter.nodes_of_kind(treesitter.root_node(parsed.rows), c'comment') {
		comment := src[treesitter.node_start(node)..treesitter.node_end(node)]
		if comment.starts_with('/**') && comment.len > 4 {
			for tag in importx.doc_tags(comment[2..comment.len - 2]) {
				if tag.tag in ['typedef', 'callback'] {
					found << tag.name
				}
			}
		}
	}
	return importx.TypeNames{
		names: found
	}
}

// ix_in_type_position ports inTypePosition: `class X implements ns.I`, `interface X extends ns.I`.
fn ix_in_type_position(t &estree.EsTree, node int) bool {
	mut current := node
	for {
		parent := t.nodes[current].parent
		if parent < 0 || t.typ(parent) != .member_expression
			|| prm_child(t, parent, .object) != current {
			return parent >= 0 && t.typ(parent) in [.ts_class_implements, .ts_interface_heritage]
		}
		current = parent
	}
	return false
}

// IxNamespaces is the rule at work on a file.
struct IxNamespaces {
	t              &estree.EsTree
	allow_computed bool
mut:
	// The modules whose namespace each name is.
	known    map[string]&importx.ModuleInfo
	findings []Finding
}

fn (mut n IxNamespaces) missing(stmt Ident, name string, path []string) {
	n.findings << Finding{
		stmt:       stmt
		message_id: if path.len > 1 { 'notFoundInNamespaceDeep' } else { 'notFoundInNamespace' }
		data:       {
			'name':     name
			'namepath': path.join('.')
		}
	}
}

fn (mut c Checker) lint_import_x_namespace(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow_computed := ix_namespace_options(c.rule_options(import_x_namespace))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut n := IxNamespaces{
		t:              t
		allow_computed: allow_computed
	}
	for node in c.ix_program_body(t) {
		if t.typ(node) == .import_declaration {
			stats.checked++
			c.ix_add_namespaces(mut n, mut modules, node)
		}
	}
	if n.known.len == 0 {
		stats.eval_ms += ms(sw.elapsed())
		return modules.finish(n.findings)
	}
	references := c.ix_module_references(root, t, n.known.keys())
	for node in ix_nodes(t, [.member_expression, .variable_declarator, .jsx_member_expression]) {
		match t.typ(node) {
			.member_expression {
				object := prm_child(t, node, .object)
				if object >= 0 && t.typ(object) == .identifier && object in references {
					c.ix_check_dereference(mut n, node, object)
				}
			}
			.variable_declarator {
				init := prm_child(t, node, .init)
				if init >= 0 && t.typ(init) == .identifier && init in references {
					name := prm_name(t, init)
					mut info := n.known[name] or { continue }
					mut path := [name]
					c.ix_check_pattern(mut n, prm_child(t, node, .id), mut info, mut path)
				}
			}
			else {
				object := prm_child(t, node, .object)
				property := prm_child(t, node, .property)
				if object < 0 || t.typ(object) != .jsx_identifier {
					continue
				}
				name := prm_name(t, object)
				mut info := n.known[name] or { continue }
				if !ix_has_value_export(mut info, prm_name(t, property)) {
					n.missing(c.es_tree_position(t, property), prm_name(t, property), [
						name,
					])
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(n.findings)
}

// ix_add_namespaces ports processBodyStatement: the namespaces a declaration imports.
fn (mut c Checker) ix_add_namespaces(mut n IxNamespaces, mut modules IxModules, node int) {
	t := n.t
	specifiers := ix_specifiers(t, node)
	if specifiers.len == 0 {
		return
	}
	source := ix_source_value(t, node)
	mut info := modules.info(source) or { return }
	if finding := c.ix_module_error(t, info, node) {
		n.findings << finding
		return
	}
	for specifier in specifiers {
		local := prm_name(t, prm_child(t, specifier, .local))
		if t.typ(specifier) == .import_namespace_specifier {
			if !info.exports_anything() {
				n.findings << Finding{
					stmt:       c.es_tree_position(t, specifier)
					message_id: 'noNamesFound'
					data:       {
						'module': source
					}
				}
			}
			n.known[local] = info
			continue
		}
		imported := if t.typ(specifier) == .import_specifier {
			ix_value(t, prm_child(t, specifier, .imported))
		} else {
			'default'
		}
		exported := info.get_export(imported)
		if namespace := exported.namespace() {
			n.known[local] = namespace
		}
	}
}

// ix_check_dereference ports the rule on `ns.a.b`.
fn (mut c Checker) ix_check_dereference(mut n IxNamespaces, dereference int, object int) {
	t := n.t
	name := prm_name(t, object)
	mut namespace := n.known[name] or { return }
	parent := t.nodes[dereference].parent
	if parent >= 0 && t.typ(parent) == .assignment_expression
		&& prm_child(t, parent, .left) == dereference {
		n.findings << Finding{
			stmt:       c.es_tree_position(t, parent)
			message_id: 'namespaceMember'
			data:       {
				'namespace': name
			}
		}
	}
	mut path := [name]
	type_position := ix_in_type_position(t, dereference)
	mut node := dereference
	for node >= 0 && t.typ(node) == .member_expression {
		property := prm_child(t, node, .property)
		if t.flag(node, .computed) or { false } {
			if !n.allow_computed {
				n.findings << Finding{
					stmt:       c.es_tree_position(t, property)
					message_id: 'computedReference'
					data:       {
						'namespace': path.join('.')
					}
				}
			}
			return
		}
		member := prm_name(t, property)
		exists := if type_position {
			namespace.has_export(member) || c.ix_may_have_type(mut namespace, member)
		} else {
			ix_has_value_export(mut namespace, member)
		}
		if !exists {
			n.missing(c.es_tree_position(t, property), member, path)
			return
		}
		exported := namespace.get_export(member)
		path << member
		namespace = exported.namespace() or { return }
		node = t.nodes[node].parent
	}
}

// ix_check_pattern ports testKey: `const { a: { b } } = ns`.
fn (mut c Checker) ix_check_pattern(mut n IxNamespaces, given int, mut namespace importx.ModuleInfo, mut path []string) {
	t := n.t
	// `const { a: { b } = {} } = ns`: a default wraps the pattern.
	pattern := if given >= 0 && t.typ(given) == .assignment_pattern {
		prm_child(t, given, .left)
	} else {
		given
	}
	if pattern < 0 || t.typ(pattern) != .object_pattern {
		return
	}
	for property in t.list(pattern, .properties) or { []int{} } {
		key := prm_child(t, property, .key)
		if t.typ(property) == .rest_element || key < 0 {
			continue
		}
		if t.flag(property, .computed) or { false } {
			// `const { [key]: value } = ns` reads the member the value of `key` names.
			if !n.allow_computed {
				n.findings << Finding{
					stmt:       c.es_tree_position(t, key)
					message_id: 'computedReference'
					data:       {
						'namespace': path.join('.')
					}
				}
			}
			continue
		}
		if t.typ(key) != .identifier {
			n.findings << Finding{
				stmt:       c.es_tree_position(t, property)
				message_id: 'topLevelNames'
			}
			continue
		}
		name := prm_name(t, key)
		if !ix_has_value_export(mut namespace, name) {
			n.missing(c.es_tree_position(t, property), name, path)
			continue
		}
		exported := namespace.get_export(name)
		mut inner := exported.namespace() or { continue }
		path << name
		c.ix_check_pattern(mut n, prm_child(t, property, .value), mut inner, mut path)
		path.delete_last()
	}
}
