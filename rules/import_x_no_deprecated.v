module rules

import estree
import importx
import time

// Port of the `import-x/no-deprecated` rule of eslint-plugin-import-x 4.20.4.

const ix_no_deprecated_messages = {
	'deprecatedDesc': 'Deprecated: {{description}}'
	'deprecated':     'Deprecated: consider to find an alternative.'
	'error':          ix_resolve_error
}

// ix_deprecation ports findDeprecationTag: the text of the `@deprecated` of a comment, none without one.
fn ix_deprecation(tags ?[]importx.DocTag) ?string {
	for tag in tags? {
		if tag.tag == 'deprecated' {
			return tag.description
		}
	}
	return none
}

fn (c &Checker) ix_deprecated_finding(t &estree.EsTree, node int, description string) Finding {
	if description == '' {
		return Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'deprecated'
		}
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'deprecatedDesc'
		data:       {
			'description': description
		}
	}
}

fn (mut c Checker) lint_import_x_no_deprecated(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := c.ix_modules_of(abs_path) or { return findings }
	mut deprecated := map[string]string{}
	mut namespaces := map[string]&importx.ModuleInfo{}
	for node in c.ix_program_body(t) {
		if t.typ(node) != .import_declaration {
			continue
		}
		stats.checked++
		mut info := modules.info(ix_source_value(t, node)) or { continue }
		if description := ix_deprecation(info.module_doc()) {
			findings << c.ix_deprecated_finding(t, node, description)
		}
		if finding := c.ix_module_error(t, info, node) {
			findings << finding
			continue
		}
		for specifier in ix_specifiers(t, node) {
			local := prm_name(t, prm_child(t, specifier, .local))
			if t.typ(specifier) == .import_namespace_specifier {
				if info.exports_anything() {
					namespaces[local] = info
				}
				continue
			}
			imported := if t.typ(specifier) == .import_specifier {
				ix_value(t, prm_child(t, specifier, .imported))
			} else {
				'default'
			}
			exported := info.get_export(imported)
			if exported.answer != .found {
				continue
			}
			if namespace := exported.namespace() {
				namespaces[local] = namespace
			}
			description := ix_deprecation(info.export_doc(imported)) or { continue }
			findings << c.ix_deprecated_finding(t, specifier, description)
			deprecated[local] = description
		}
	}
	if deprecated.len == 0 && namespaces.len == 0 {
		stats.eval_ms += ms(sw.elapsed())
		return modules.finish(findings)
	}
	mut watched := deprecated.keys()
	watched << namespaces.keys()
	references := c.ix_module_references(root, t, watched)
	for node in ix_nodes(t, [.identifier, .member_expression]) {
		if t.typ(node) == .identifier {
			description := deprecated[prm_name(t, node)] or { continue }
			parent := t.nodes[node].parent
			if node !in references || parent < 0 || (t.typ(parent) == .member_expression
				&& prm_child(t, parent, .property) == node) || t.typ(parent) in [
				.import_declaration,
				.import_specifier,
				.import_default_specifier,
				.import_namespace_specifier,
				.import_attribute,
				.import_expression,
			] {
				continue
			}
			findings << c.ix_deprecated_finding(t, node, description)
			continue
		}
		object := prm_child(t, node, .object)
		if object < 0 || t.typ(object) != .identifier || object !in references {
			continue
		}
		mut namespace := namespaces[prm_name(t, object)] or { continue }
		mut member := node
		for member >= 0 && t.typ(member) == .member_expression {
			if t.flag(member, .computed) or { false } {
				break
			}
			property := prm_child(t, member, .property)
			name := prm_name(t, property)
			exported := namespace.get_export(name)
			if exported.answer != .found {
				break
			}
			if description := ix_deprecation(namespace.export_doc(name)) {
				findings << c.ix_deprecated_finding(t, property, description)
			}
			namespace = exported.namespace() or { break }
			member = t.nodes[member].parent
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return modules.finish(findings)
}
