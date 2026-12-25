module rules

import esquery
import estree
import svelte

// The selectors of a rule's option (no-restricted-syntax) on a .svelte file. ESLint matches them on the
// AST of svelte-eslint-parser: Svelte nodes, with the script's statements and the template's expressions
// below them. Here that AST is an EsTree: the document's (doc.es), then a node for each one of
// doc.nodes, whose type and properties are in EsTree.foreign and EsTree.foreign_props.

// SvelteMatch is a node a selector matches (its index in the option), in the order ESLint reports them.
struct SvelteMatch {
	node     svelte.Ref
	selector int
}

struct SvelteSelectorTree {
	base int // the index of doc.nodes[0]
mut:
	t estree.EsTree
}

// svelte_selector_matches are the calls ESLint makes to listeners named by `sources` in a traversal of the
// document.
fn svelte_selector_matches(doc &svelte.Document, traversal []SvelteStep, sources []string) ![]SvelteMatch {
	tree := svelte_selector_tree(doc)
	mut steps := []estree.Step{cap: traversal.len}
	for step in traversal {
		steps << estree.Step{
			node:  tree.index(step.node)
			leave: step.leave
		}
	}
	mut out := []SvelteMatch{}
	for m in esquery.run_steps(&tree.t, steps, sources)! {
		out << SvelteMatch{
			node:     if m.node < tree.base {
				sv_es_ref(m.node)
			} else {
				sv_snode_ref(m.node - tree.base)
			}
			selector: m.selector
		}
	}
	return out
}

// svelte_selected are the nodes of the types a rule's selectors match in a .svelte file, once each, as
// nodes of the tree of the lint code.
fn (mut c Checker) svelte_selected(t &estree.EsTree, selectors []string, types []estree.NodeType) ![]int {
	doc := c.svelte.doc
	mut by_range := map[u64]int{}
	for i, node in t.nodes {
		if node.typ in types {
			start := doc.lint_to_file(node.start, false)
			end := doc.lint_to_file(node.end, true)
			if start >= 0 && end >= 0 {
				by_range[u64(start) << 32 | u64(end)] = i
			}
		}
	}
	mut out := []int{}
	mut seen := map[int]bool{}
	for m in svelte_selector_matches(doc, c.sv_steps(), selectors)! {
		if !m.node.es || m.node.idx in seen {
			continue
		}
		seen[m.node.idx] = true
		node := doc.es.nodes[m.node.idx]
		if node.typ in types {
			out << by_range[u64(node.start) << 32 | u64(node.end)] or { continue }
		}
	}
	return out
}

fn svelte_selector_tree(doc &svelte.Document) SvelteSelectorTree {
	base := doc.es.nodes.len
	mut tree := SvelteSelectorTree{
		base: base
		t:    estree.EsTree{
			nodes:       doc.es.nodes.clone()
			lists:       doc.es.lists.clone()
			root:        base
			src:         doc.es.src
			line_starts: doc.es.line_starts
			line_units:  doc.es.line_units
		}
	}
	for node, parent in doc.es_parent {
		tree.t.nodes[node].parent = base + parent
	}
	for node, _ in doc.reactive {
		tree.t.foreign[node] = doc.es_type_name(node)
	}
	for i, n in doc.nodes {
		tree.t.nodes << estree.EsNode{
			typ:    .ts_abstract_keyword
			start:  n.start
			end:    n.end
			parent: if n.parent < 0 { -1 } else { base + n.parent }
		}
		tree.t.foreign[base + i] = n.typ.type_name()
		tree.t.foreign_props[base + i] = tree.props(&doc.nodes[i])
		if n.function_bindings && n.expression.es {
			tree.t.foreign[n.expression.idx] = 'SvelteFunctionBindingsExpression'
		}
	}
	return tree
}

fn (tree &SvelteSelectorTree) index(r svelte.Ref) int {
	return if r.idx < 0 || r.es { r.idx } else { tree.base + r.idx }
}

fn (tree &SvelteSelectorTree) node(name string, r svelte.Ref) estree.ForeignProp {
	return estree.ForeignProp{
		name: name
		prop: estree.Prop{
			kind: if r.idx < 0 { estree.ValueKind.null } else { estree.ValueKind.node }
			idx:  tree.index(r)
		}
	}
}

fn (tree &SvelteSelectorTree) snode(name string, i int) estree.ForeignProp {
	return tree.node(name, sv_snode_ref(i))
}

fn (mut tree SvelteSelectorTree) list(name string, items []int) estree.ForeignProp {
	tree.t.lists << items
	return estree.ForeignProp{
		name: name
		prop: estree.Prop{
			kind: .list
			idx:  tree.t.lists.len - 1
		}
	}
}

fn (mut tree SvelteSelectorTree) snodes(name string, items []int) estree.ForeignProp {
	base := tree.base
	return tree.list(name, items.map(base + it))
}

fn svelte_text_prop(name string, value string) estree.ForeignProp {
	return estree.ForeignProp{
		name: name
		prop: estree.Prop{
			kind: .string
			str:  value
		}
	}
}

fn svelte_flag_prop(name string, value bool) estree.ForeignProp {
	return estree.ForeignProp{
		name: name
		prop: estree.Prop{
			kind: .bool
			b:    value
		}
	}
}

// props are the properties of a Svelte node (those svelte/json.v writes), but for the list of strings of
// a SvelteDirectiveKey (`modifiers`).
fn (mut tree SvelteSelectorTree) props(n &svelte.SNode) []estree.ForeignProp {
	mut out := []estree.ForeignProp{}
	match n.typ {
		.program {
			out << tree.snodes('body', n.children)
			out << svelte_text_prop('sourceType', 'module')
		}
		.script_element, .style_element, .element {
			if n.typ == .element {
				out << svelte_text_prop('kind', n.kind)
			}
			out << tree.node('name', n.name_ref)
			out << tree.snode('startTag', n.start_tag)
			out << if n.typ == .script_element {
				tree.list('body', n.body)
			} else {
				tree.snodes('children', n.children)
			}
			out << tree.snode('endTag', n.end_tag)
		}
		.start_tag {
			out << tree.snodes('attributes', n.attributes)
			out << svelte_flag_prop('selfClosing', n.self_closing)
		}
		.end_tag, .special_directive_key {}
		.name {
			out << svelte_text_prop('name', n.name)
		}
		.member_expression_name {
			out << tree.node('object', n.object)
			out << tree.snode('property', n.property)
		}
		.text, .literal, .html_comment {
			out << svelte_text_prop('value', n.value)
		}
		.mustache_tag {
			out << svelte_text_prop('kind', n.kind)
			out << tree.node('expression', n.expression)
		}
		.debug_tag {
			out << tree.list('identifiers', n.identifiers)
		}
		.const_tag {
			out << tree.list('declarations', n.declarations)
		}
		.declaration_tag {
			out << tree.node('declaration', n.declaration)
		}
		.render_tag, .attach_tag {
			out << tree.node('expression', n.expression)
		}
		.key_block {
			out << tree.node('expression', n.expression)
			out << tree.snodes('children', n.children)
		}
		.if_block {
			out << svelte_flag_prop('elseif', n.elseif)
			out << tree.node('expression', n.expression)
			out << tree.snodes('children', n.children)
			out << tree.snode('else', n.else_)
		}
		.else_block {
			out << svelte_flag_prop('elseif', n.elseif)
			out << tree.snodes('children', n.children)
		}
		.each_block {
			out << tree.node('expression', n.expression)
			out << tree.node('context', n.context)
			out << tree.node('index', n.index_ref)
			out << tree.node('key', n.key_expr)
			out << tree.snodes('children', n.children)
			out << tree.snode('else', n.else_)
		}
		.await_block {
			out << tree.node('expression', n.expression)
			out << svelte_text_prop('kind', n.kind)
			out << tree.snode('pending', n.pending)
			out << tree.snode('then', n.then)
			out << tree.snode('catch', n.catch_)
		}
		.await_pending_block {
			out << tree.snodes('children', n.children)
		}
		.await_then_block {
			out << svelte_flag_prop('awaitThen', n.await_then)
			out << tree.node('value', n.value_es)
			out << tree.snodes('children', n.children)
		}
		.await_catch_block {
			out << svelte_flag_prop('awaitCatch', n.await_catch)
			out << tree.node('error', n.error_es)
			out << tree.snodes('children', n.children)
		}
		.snippet_block {
			out << tree.node('id', n.id)
			out << tree.list('params', n.params)
			out << tree.snodes('children', n.children)
		}
		.attribute {
			out << svelte_flag_prop('boolean', n.boolean)
			out << tree.node('key', n.key)
			out << tree.snodes('value', n.values)
		}
		.shorthand_attribute {
			out << tree.node('key', n.key)
			out << tree.node('value', n.value_ref)
		}
		.spread_attribute {
			out << tree.node('argument', n.expression)
		}
		.directive {
			out << svelte_text_prop('kind', n.kind)
			out << tree.node('key', n.key)
			if n.kind in ['Binding', 'Class'] {
				out << svelte_flag_prop('shorthand', n.shorthand)
			}
			if n.kind == 'Transition' {
				out << svelte_flag_prop('intro', n.intro)
				out << svelte_flag_prop('outro', n.outro)
			}
			out << tree.node('expression', n.expression)
		}
		.style_directive {
			out << tree.node('key', n.key)
			out << svelte_flag_prop('shorthand', n.shorthand)
			out << tree.snodes('value', n.values)
		}
		.special_directive {
			out << svelte_text_prop('kind', n.kind)
			out << tree.node('key', n.key)
			out << tree.node('expression', n.expression)
		}
		.generics_directive {
			out << tree.node('key', n.key)
			out << tree.list('params', n.generic_params)
		}
		.directive_key {
			out << tree.node('name', n.key)
		}
	}
	return out
}
