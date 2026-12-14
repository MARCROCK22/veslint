module rules

import estree
import time
import treesitter { Ident }

// Port of the `import-x/no-mutable-exports` rule of eslint-plugin-import-x 4.20.1, which has no options.

const ix_no_mutable_exports_messages = {
	'noMutable': "Exporting mutable '{{kind}}' binding, use 'const' instead."
}

// ix_mutable_declarations ports checkDeclarationsInScope: the `var` and `let` declarations of a name in
// the scope of the export.
fn (mut c Checker) ix_mutable_declarations(t &estree.EsTree, root C.vt_node, node int, name string) []Finding {
	mut findings := []Finding{}
	ts_node := t.ts_node(node) or { return findings }
	tree := c.scope_tree(root)
	variable := tree.set_get(tree.get_scope(ts_node), name) or { return findings }
	for def in tree.variables[variable].defs {
		if def.kind != .variable || def.parent_kind !in ['var', 'let'] {
			continue
		}
		parent := es_def_parent(def) or { continue }
		mut declaration := c.es_index_of(t, parent) or { continue }
		if t.typ(declaration) in [.for_in_statement, .for_of_statement] {
			declaration = prm_child(t, declaration, .left)
		}
		findings << ix_mutable_export(c.es_tree_position(t, declaration), def.parent_kind)
	}
	return findings
}

fn ix_mutable_export(place Ident, kind string) Finding {
	return Finding{
		stmt:       place
		message_id: 'noMutable'
		data:       {
			'kind': kind
		}
	}
}

fn (mut c Checker) lint_import_x_no_mutable_exports(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.export_default_declaration, .export_named_declaration] || !t.visits(node) {
			continue
		}
		stats.checked++
		declaration := prm_child(t, node, .declaration)
		if typ == .export_default_declaration {
			if name := t.string_of(declaration, .name) {
				findings << c.ix_mutable_declarations(t, root, node, name)
			}
			continue
		}
		if declaration >= 0 {
			kind := t.string_of(declaration, .kind) or { '' }
			if kind in ['var', 'let'] {
				findings << ix_mutable_export(c.es_tree_position(t, declaration), kind)
			}
		} else if prm_child(t, node, .source) < 0 {
			for specifier in t.list(node, .specifiers) or { []int{} } {
				findings << c.ix_mutable_declarations(t, root, node, prm_name(t, prm_child(t, specifier,
					.local)))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
