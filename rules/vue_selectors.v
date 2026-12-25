module rules

import esquery
import estree
import time
import vue

// The selectors of a rule's option on the document of a .vue file, which vue-eslint-parser matches on its
// own nodes (VElement, VAttribute…) and on the expressions below them: vue/no-restricted-syntax and the
// `ignores` of vue/html-indent. Here that document is one EsTree: the nodes of every snippet
// (Document.snippets), then a node for each one of Document.nodes, whose type and properties are in
// EsTree.foreign and EsTree.foreign_props, then the callees of the filters. The objects a selector only
// reads (tokens, references…) are nodes of it too (EsTree.template), when a selector names them.

struct VueSelectorTree {
	base     int   // the index of doc.nodes[0]
	snippets []int // the index of the first node of each snippet
mut:
	t       estree.EsTree
	callees map[int]int // of each VFilter
	// The first object of each list of the document, -1 when no selector names them.
	tokens     int = -1
	comments   int = -1
	errors     int = -1
	error_list []vue.ParseError
	references int = -1
	variables  int = -1
}

// vue_selector_tree is the tree of the document. `script`, when it is not nil, is the tree of the script,
// which goes first, with the template in the `templateBody` of its Program. `sources` are the selectors
// that will read the tree.
fn (mut c Checker) vue_selector_tree(script &estree.EsTree, sources []string) VueSelectorTree {
	doc := c.vue.doc
	mut line_units := [0]
	line_units << doc.line_terminators
	mut t := estree.EsTree{
		src:         doc.src
		line_starts: doc.line_starts
		line_units:  line_units
		// ESLint does not visit the template, which its selectors only read.
		template:    script == unsafe { nil }
	}
	if script != unsafe { nil } {
		vue_append_tree(mut t, script)
	}
	mut snippets := []int{cap: doc.snippets.len}
	for i in 0 .. doc.snippets.len {
		snippets << t.nodes.len
		vue_append_tree(mut t, &doc.snippets[i].es)
	}
	base := t.nodes.len
	t.root = base
	mut tree := VueSelectorTree{
		base:     base
		snippets: snippets
		t:        t
	}
	for i, n in doc.nodes {
		tree.add(n.typ.type_name(), n.start, n.end, if n.parent < 0 { -1 } else { base + n.parent })
		if n.loc_start >= 0 || n.loc_end >= 0 {
			start, end := c.vue_vnode_range(i)
			tree.t.locs[base + i] = [start, end]
		}
	}
	if vue_selectors_name(sources, ['tokens', 'comments', 'errors']) {
		tree.tokens = tree.add_tokens(doc.tokens)
		tree.comments = tree.add_tokens(doc.comments)
		tree.errors = tree.t.nodes.len
		tree.error_list = c.vue_document_errors()
		for e in tree.error_list {
			i := tree.add('', -1, -1, estree.no_parent)
			tree.t.foreign_props[i] = c.vue_error_props(e)
		}
	}
	if vue_selectors_name(sources, ['references', 'variable']) {
		tree.references = tree.t.nodes.len
		for _ in doc.references {
			tree.add('', -1, -1, estree.no_parent)
		}
		tree.variables = tree.t.nodes.len
		for _ in doc.variables {
			tree.add('', -1, -1, estree.no_parent)
		}
		for i, r in doc.references {
			tree.t.foreign_props[tree.references + i] = tree.reference_props(r)
		}
		for i, v in doc.variables {
			tree.t.foreign_props[tree.variables + i] = [
				tree.expr('id', v.id),
				svelte_text_prop('kind', v.kind),
				tree.items('references', tree.references, v.references),
			]
		}
	}
	for i in 0 .. doc.nodes.len {
		tree.t.foreign_props[base + i] = tree.props(doc, i)
	}
	if script != unsafe { nil } {
		tree.t.foreign_props[script.root] = [
			tree.vnode('templateBody', doc.template_body, true),
		]
	}
	return tree
}

// vue_selectors_name: one of the words is in one of the selectors.
fn vue_selectors_name(sources []string, words []string) bool {
	for source in sources {
		if words.any(source.contains(it)) {
			return true
		}
	}
	return false
}

// vue_append_tree adds the nodes and the lists of `from` after those of `t`.
fn vue_append_tree(mut t estree.EsTree, from &estree.EsTree) {
	nodes := t.nodes.len
	lists := t.lists.len
	for list in from.lists {
		t.lists << list.map(if it < 0 { it } else { nodes + it })
	}
	for n in from.nodes {
		t.nodes << estree.EsNode{
			...n
			parent: if n.parent < 0 { n.parent } else { nodes + n.parent }
			props:  n.props.map(vue_shifted_prop(it, nodes, lists))
		}
	}
}

fn vue_shifted_prop(p estree.Prop, nodes int, lists int) estree.Prop {
	shift := match p.kind {
		.node { nodes }
		.list { lists }
		else { return p }
	}
	return estree.Prop{
		...p
		idx: p.idx + shift
	}
}

// add appends a node that is not ESTree's and gives its index.
fn (mut tree VueSelectorTree) add(typ string, start int, end int, parent int) int {
	i := tree.t.nodes.len
	tree.t.nodes << estree.EsNode{
		typ:    .ts_abstract_keyword
		start:  start
		end:    end
		parent: parent
	}
	tree.t.foreign[i] = typ
	return i
}

fn (mut tree VueSelectorTree) add_tokens(tokens []vue.Token) int {
	first := tree.t.nodes.len
	for token in tokens {
		i := tree.add(token.typ, token.start, token.end, estree.no_parent)
		tree.t.foreign_props[i] = [svelte_text_prop('value', token.value)]
	}
	return first
}

// vue_error_props are the properties of a ParseError, a SyntaxError.
fn (c &Checker) vue_error_props(e vue.ParseError) []estree.ForeignProp {
	loc := c.vue_error_loc(e)
	length := c.vue.doc.src.len
	index := if e.index <= length {
		c.vue.doc.utf16(e.index)
	} else {
		c.vue.doc.utf16(length) + e.index - length
	}
	mut out := [
		svelte_text_prop('', 'SyntaxError: ${e.message}'),
		svelte_text_prop('name', 'SyntaxError'),
		svelte_text_prop('message', e.message),
		vue_number_prop('index', index),
		vue_number_prop('lineNumber', loc.line),
		vue_number_prop('column', loc.column),
	]
	if e.code != '' {
		out << svelte_text_prop('code', e.code)
	}
	return out
}

fn vue_number_prop(name string, value int) estree.ForeignProp {
	return estree.ForeignProp{
		name: name
		prop: estree.Prop{
			kind: .number
			num:  value
		}
	}
}

fn (tree &VueSelectorTree) reference_props(r vue.Reference) []estree.ForeignProp {
	mut out := [
		tree.expr('id', r.id),
		svelte_text_prop('mode', r.mode),
		estree.ForeignProp{
			name: 'variable'
			prop: estree.Prop{
				kind: if r.variable < 0 { estree.ValueKind.null } else { estree.ValueKind.node }
				idx:  tree.variables + r.variable
			}
		},
	]
	if r.has_kind {
		out << svelte_flag_prop('isValueReference', r.is_value_reference)
		out << svelte_flag_prop('isTypeReference', r.is_type_reference)
	}
	return out
}

// index is the node of the tree for a node of the traversal (vue_template_steps).
fn (tree &VueSelectorTree) index(n VueTNode) int {
	return match n.kind {
		.vnode { tree.base + n.v }
		.estree { tree.snippets[n.snippet] + n.es }
		.filter_callee { tree.callees[n.v] }
	}
}

fn (tree &VueSelectorTree) vnode(name string, i int, unvisited bool) estree.ForeignProp {
	return estree.ForeignProp{
		name:      name
		prop:      estree.Prop{
			kind: if i < 0 { estree.ValueKind.null } else { estree.ValueKind.node }
			idx:  tree.base + i
		}
		unvisited: unvisited
	}
}

fn (tree &VueSelectorTree) expr(name string, e vue.Expr) estree.ForeignProp {
	return estree.ForeignProp{
		name: name
		prop: estree.Prop{
			kind: if e.is_null() { estree.ValueKind.null } else { estree.ValueKind.node }
			idx:  tree.expr_index(e)
		}
	}
}

fn (tree &VueSelectorTree) expr_index(e vue.Expr) int {
	return match e.kind {
		.null { -1 }
		.vnode { tree.base + e.node }
		.estree { tree.snippets[e.snippet] + e.node }
	}
}

fn (mut tree VueSelectorTree) list(name string, items []int, unvisited bool) estree.ForeignProp {
	tree.t.lists << items
	return estree.ForeignProp{
		name:      name
		prop:      estree.Prop{
			kind: .list
			idx:  tree.t.lists.len - 1
		}
		unvisited: unvisited
	}
}

fn (mut tree VueSelectorTree) vnodes(name string, items []int) estree.ForeignProp {
	base := tree.base
	return tree.list(name, items.map(base + it), false)
}

// items are some of the objects that start at `first`; none when no selector names them.
fn (mut tree VueSelectorTree) items(name string, first int, items []int) estree.ForeignProp {
	return tree.list(name, if first < 0 { []int{} } else { items.map(first + it) }, true)
}

// adopted is the list of the expressions of the V* node `i`, which is their parent.
fn (mut tree VueSelectorTree) adopted(name string, i int, exprs []vue.Expr) estree.ForeignProp {
	for e in exprs {
		tree.adopt(i, e)
	}
	indexes := exprs.map(tree.expr_index(it))
	return tree.list(name, indexes, false)
}

fn (mut tree VueSelectorTree) adopt(i int, e vue.Expr) {
	if e.kind == .estree {
		tree.t.nodes[tree.expr_index(e)].parent = tree.base + i
	}
}

// document_props are the ones of the fragment and of templateBody.
fn (mut tree VueSelectorTree) document_props(doc &vue.Document) []estree.ForeignProp {
	return [
		tree.items('tokens', tree.tokens, []int{len: doc.tokens.len, init: index}),
		tree.items('comments', tree.comments, []int{len: doc.comments.len, init: index}),
		tree.items('errors', tree.errors, []int{len: tree.error_list.len, init: index}),
	]
}

// props are the properties of a V* node (those vue/json.v writes), the ones with its children in the
// order vue-eslint-parser visits them. The expressions get it as their parent.
fn (mut tree VueSelectorTree) props(doc &vue.Document, i int) []estree.ForeignProp {
	n := &doc.nodes[i]
	mut out := []estree.ForeignProp{}
	match n.typ {
		.v_document_fragment {
			out << tree.vnodes('children', n.children)
			out << tree.document_props(doc)
		}
		.v_element {
			out << svelte_text_prop('name', n.name)
			out << svelte_text_prop('rawName', n.raw_name)
			out << svelte_text_prop('namespace', n.namespace.uri())
			out << tree.vnode('startTag', n.start_tag, false)
			out << tree.vnodes('children', n.children)
			out << tree.vnode('endTag', n.end_tag, false)
			out << tree.items('variables', tree.variables, n.variables)
			if n.style {
				out << svelte_flag_prop('style', true)
			}
			if i == doc.template_body {
				out << tree.document_props(doc)
			}
		}
		.v_start_tag {
			out << svelte_flag_prop('selfClosing', n.self_closing)
			out << tree.vnodes('attributes', n.attributes)
		}
		.v_end_tag {}
		.v_attribute {
			out << svelte_flag_prop('directive', n.directive)
			out << tree.vnode('key', n.key, false)
			out << tree.vnode('value', n.value, false)
		}
		.v_identifier {
			out << svelte_text_prop('name', n.name)
			out << svelte_text_prop('rawName', n.raw_name)
		}
		.v_directive_key {
			out << tree.vnode('name', n.dir_name, false)
			out << tree.vnode('argument', n.argument, false)
			out << tree.vnodes('modifiers', n.modifiers)
		}
		.v_literal, .v_text {
			out << svelte_text_prop('value', n.text)
		}
		.v_expression_container {
			tree.adopt(i, n.expression)
			out << tree.expr('expression', n.expression)
			out << tree.items('references', tree.references, n.references)
		}
		.v_for_expression {
			out << tree.adopted('left', i, n.exprs)
			tree.adopt(i, n.right)
			out << tree.expr('right', n.right)
		}
		.v_on_expression {
			out << tree.adopted('body', i, n.exprs)
		}
		.v_slot_scope_expression {
			out << tree.adopted('params', i, n.exprs)
		}
		.v_generic_expression {
			out << tree.adopted('params', i, n.exprs)
			out << estree.ForeignProp{
				name:       'rawParams'
				strings:    n.raw_params
				is_strings: true
			}
		}
		.v_filter_sequence_expression {
			tree.adopt(i, n.expression)
			out << tree.expr('expression', n.expression)
			out << tree.vnodes('filters', n.filters)
		}
		.v_filter {
			callee := tree.t.nodes.len
			tree.t.nodes << estree.EsNode{
				typ:    .identifier
				start:  n.callee_start
				end:    n.callee_end
				parent: tree.base + i
				props:  [
					estree.Prop{
						key:  .name
						kind: .string
						str:  n.callee_name
					},
				]
			}
			tree.callees[i] = callee
			out << estree.ForeignProp{
				name: 'callee'
				prop: estree.Prop{
					kind: .node
					idx:  callee
				}
			}
			out << tree.adopted('arguments', i, n.exprs)
		}
	}
	return out
}

// vue_selector_matches are the calls vue-eslint-parser makes to the listeners named by `sources` of a
// rule that eslint-plugin-vue wraps for the whole document (wrapCoreRule with applyDocument): the ones
// of the Program are those of the document.
fn (mut c Checker) vue_selector_matches(sources []string) ![]VueSelectorMatch {
	mut listeners := []string{}
	mut indexes := []int{}
	for i, source in sources {
		// A listener given twice is the last one, and the Program's takes the place of the document's.
		if source in sources[i + 1..] || (source in ['VDocumentFragment', 'VDocumentFragment:exit']
			&& source.replace('VDocumentFragment', 'Program') in sources) {
			continue
		}
		listeners << if source in ['Program', 'Program:exit'] {
			source.replace('Program', 'VDocumentFragment')
		} else {
			source
		}
		indexes << i
	}
	tree := c.vue_selector_tree(unsafe { nil }, sources)
	traversal := c.vue_document_steps()
	steps := traversal.map(estree.Step{tree.index(it.node), it.leave})
	mut out := []VueSelectorMatch{}
	for m in esquery.run_vue_steps(&tree.t, steps, listeners)! {
		out << VueSelectorMatch{traversal[m.step].node, indexes[m.selector]}
	}
	return out
}

// VueSelectorMatch is a node a selector matches (its index in the option), in the order of the reports.
struct VueSelectorMatch {
	node     VueTNode
	selector int
}

// lint_vue_no_restricted_syntax ports vue/no-restricted-syntax of eslint-plugin-vue 10.14.0: ESLint's
// no-restricted-syntax on the document.
fn (mut c Checker) lint_vue_no_restricted_syntax(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	if !c.is_vue() {
		return []
	}
	sw := time.new_stopwatch()
	opts := nrsx_options(c.rule_options(vue_no_restricted_syntax))!
	mut findings := []Finding{}
	if opts.selectors.len == 0 {
		return findings
	}
	for m in c.vue_selector_matches(opts.selectors)! {
		stats.checked++
		start, end := c.vue_tnode_range(m.node)
		findings << c.vue_report(start, end, 'restrictedSyntax', {
			'message': opts.messages[m.selector]
		})
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
