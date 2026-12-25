module svelte_compiler

import acorn { Key }

// remove_typescript_nodes.js: the TypeScript of a component taken out of the tree, and the errors of
// the features the compiler does not take.

const type_keys = [Key.type_annotation, .type_parameters, .type_arguments,
	.super_type_parameters, .return_type, .accessibility, .readonly, .definite, .override]

fn (mut b Builder) ts_fail(feature string, node int) {
	if b.ts_err == none {
		b.ts_err = CompileError{
			diag:  e_typescript_invalid_feature(feature)
			start: b.c.t.nodes[node].start
			end:   b.c.t.nodes[node].end
		}
	}
}

// empty is b.empty.
fn (mut b Builder) empty() int {
	return b.c.t.new_node('EmptyStatement', no_pos, no_pos)
}

fn (b &Builder) is_empty(node int) bool {
	return b.c.t.typ(node) == 'EmptyStatement' && b.c.t.nodes[node].start == no_pos
}

// remove_typescript is the node that goes in the place of `node`.
fn (mut b Builder) remove_typescript(node int) int {
	if node < 0 {
		return node
	}
	t := &b.c.t
	match t.typ(node) {
		'TSAsExpression', 'TSSatisfiesExpression', 'TSNonNullExpression', 'TSTypeAssertion',
		'TSInstantiationExpression' {
			return b.visit(node, t.get(node, .expression))
		}
		'TSInterfaceDeclaration', 'TSTypeAliasDeclaration', 'TSDeclareFunction' {
			return b.empty()
		}
		'TSEnumDeclaration' {
			b.ts_fail('enums', node)
			return node
		}
		'Decorator' {
			b.ts_fail('decorators (related TSC proposal is not stage 4 yet)', node)
			return node
		}
		'TSParameterProperty' {
			if (t.flag(node, .readonly) || t.text(node, .accessibility) != '') && b.path.len > 1
				&& t.text(b.path[b.path.len - 2], .kind) == 'constructor' {
				b.ts_fail('accessibility modifiers on constructor parameters', node)
			}
			return b.visit(node, t.get(node, .parameter))
		}
		'TSModuleDeclaration' {
			body := t.get(node, .body)
			for entry in t.list(body, .body) {
				if !b.is_empty(b.visit(node, entry)) {
					b.ts_fail('namespaces with non-type nodes', node)
				}
			}
			return b.empty()
		}
		'ImportDeclaration' {
			if t.text(node, .import_kind) == 'type' {
				return b.empty()
			}
			specifiers := t.list(node, .specifiers)
			if specifiers.len > 0 {
				kept := specifiers.filter(t.text(it, .import_kind) != 'type')
				if kept.len == 0 {
					return b.empty()
				}
				b.c.t.set_list(node, .specifiers, kept)
			}
			return node
		}
		'ExportNamedDeclaration' {
			if t.text(node, .export_kind) == 'type' {
				return b.empty()
			}
			if t.get(node, .declaration) < 0 {
				kept := t.list(node, .specifiers).filter(t.text(it, .export_kind) != 'type')
				if kept.len == 0 {
					return b.empty()
				}
				b.c.t.set_list(node, .specifiers, kept)
				return node
			}
			b.visit_children(node)
			if b.c.t.typ(b.c.t.get(node, .declaration)) == 'EmptyStatement' {
				return b.empty()
			}
			return node
		}
		'ExportDefaultDeclaration', 'ExportAllDeclaration' {
			return if t.text(node, .export_kind) == 'type' { b.empty() } else { node }
		}
		'PropertyDefinition' {
			if t.flag(node, .accessor) {
				b.ts_fail('accessor fields (related TSC proposal is not stage 4 yet)', node)
			}
		}
		'FunctionExpression', 'FunctionDeclaration' {
			params := t.list(node, .params)
			if params.len > 0 && t.typ(params[0]) == 'Identifier' && t.name(params[0]) == 'this' {
				b.c.t.set_list(node, .params, params[1..].clone())
			}
		}
		'ClassBody' {
			mut body := []int{}
			for member in t.list(node, .body) {
				child := b.visit(node, member)
				typ := b.c.t.typ(child)
				if typ == 'TSIndexSignature' || (typ == 'PropertyDefinition'
					&& (b.c.t.flag(child, .declare) || b.c.t.flag(child, .abstract_)))
					|| (typ == 'MethodDefinition'
						&& b.c.t.typ(b.c.t.get(child, .value)) == 'TSDeclareMethod') {
					continue
				}
				body << child
			}
			b.c.t.set_list(node, .body, body)
			return node
		}
		'ClassDeclaration', 'VariableDeclaration' {
			if t.flag(node, .declare) {
				return b.empty()
			}
		}
		else {}
	}
	b.visit_children(node)
	return node
}

fn (mut b Builder) visit(parent int, node int) int {
	b.path << parent
	result := b.remove_typescript(node)
	b.path.pop()
	return result
}

// visit_children visits the children of a node, in the order of its keys. The types go away.
fn (mut b Builder) visit_children(node int) {
	typ := b.c.t.typ(node)
	mut k := 0
	for k < b.c.t.nodes[node].props.len {
		q := b.c.t.nodes[node].props[k]
		if q.key in type_keys || q.key == .implements
			|| (q.key == .optional && typ !in ['MemberExpression', 'CallExpression']) {
			b.c.t.nodes[node].props.delete(k)
			continue
		}
		if q.kind == .node {
			child := b.visit(node, q.idx)
			b.c.t.nodes[node].props[k].idx = child
		} else if q.kind == .list {
			mut list := []int{cap: q.list.len}
			for item in q.list {
				list << if item < 0 { item } else { b.visit(node, item) }
			}
			b.c.t.nodes[node].props[k].list = list
		}
		k++
	}
}
