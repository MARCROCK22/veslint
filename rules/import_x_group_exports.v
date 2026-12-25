module rules

import estree
import time

// Port of the `import-x/group-exports` rule of eslint-plugin-import-x 4.20.4, which has no options.

const ix_group_exports_messages = {
	'ExportNamedDeclaration': 'Multiple named export declarations; consolidate all named exports into a single export declaration'
	'AssignmentExpression':   'Multiple CommonJS exports; consolidate all exports into a single assignment to `module.exports`'
}

// ix_accessor_chain ports accessorChain: the names of `module.exports.a`, from the left. What is
// neither a name nor a literal has no place in it.
fn ix_accessor_chain(t &estree.EsTree, node int) []string {
	mut chain := []string{}
	mut n := node
	for n >= 0 && t.typ(n) == .member_expression {
		property := prm_child(t, n, .property)
		if name := t.string_of(property, .name) {
			chain << name
		} else if property >= 0 && t.typ(property) == .literal {
			// Any other value is not `exports`.
			chain << ix_string(t, property) or { '' }
		}
		object := prm_child(t, n, .object)
		if object >= 0 && t.typ(object) == .identifier {
			chain << prm_name(t, object)
			break
		}
		n = object
	}
	return chain.reverse()
}

// IxExportGroup are the export declarations of a kind: those without a source, and those of each one.
struct IxExportGroup {
mut:
	plain   []int
	sources map[string][]int
}

// repeated are the declarations that could be one.
fn (g &IxExportGroup) repeated() []int {
	mut out := []int{}
	if g.plain.len > 1 {
		out << g.plain
	}
	for source, nodes in g.sources {
		// A property `__proto__` of an object is not one of its values.
		if nodes.len > 1 && source != '__proto__' {
			out << nodes
		}
	}
	return out
}

fn (mut c Checker) lint_import_x_group_exports(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut modules := IxExportGroup{}
	mut types := IxExportGroup{}
	mut commonjs := []int{}
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.export_named_declaration, .assignment_expression] || !t.visits(node) {
			continue
		}
		stats.checked++
		if typ == .assignment_expression {
			left := prm_child(t, node, .left)
			if t.typ(left) != .member_expression {
				continue
			}
			chain := ix_accessor_chain(t, left)
			if (chain.len in [2, 3] && chain[0] == 'module' && chain[1] == 'exports')
				|| (chain.len == 2 && chain[0] == 'exports') {
				commonjs << node
			}
			continue
		}
		type_only := t.string_of(node, .export_kind) or { '' } == 'type'
		if source := ix_string(t, prm_child(t, node, .source)) {
			if type_only {
				types.sources[source] << node
			} else {
				modules.sources[source] << node
			}
		} else if type_only {
			types.plain << node
		} else {
			modules.plain << node
		}
	}
	mut nodes := modules.repeated()
	nodes << types.repeated()
	if commonjs.len > 1 {
		nodes << commonjs
	}
	for node in nodes {
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if t.typ(node) == .assignment_expression {
				'AssignmentExpression'
			} else {
				'ExportNamedDeclaration'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
