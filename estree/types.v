module estree

// An ESTree view of a TypeScript file, identical to what @typescript-eslint/typescript-estree
// 8.77.0 (the parser of typescript-eslint) produces for it, converted from veslint's tree-sitter
// tree. The nodes live in an arena (EsTree.nodes) and refer to each other by index; -1 is no node.

// type_name is the ESTree name of the type (`Identifier`, `TSAsExpression`…).
pub fn (t NodeType) type_name() string {
	return node_type_names[int(t)]
}

// key_name is the ESTree name of the property (`typeAnnotation`, `in`…).
pub fn (k Key) key_name() string {
	return key_names[int(k)]
}

// ValueKind is the kind of the value of a property, as JavaScript sees it.
pub enum ValueKind as u8 {
	null
	bool
	number   // Prop.num
	string   // Prop.str (WTF-8: a lone UTF-16 surrogate is kept as its 3-byte encoding)
	node     // Prop.idx: index in EsTree.nodes
	list     // Prop.idx: index in EsTree.lists, whose items are node indexes or -1 (a hole)
	regex    // Literal.regex: Prop.str is the pattern, Prop.str2 the flags
	template // TemplateElement.value: Prop.str is `cooked` (null when Prop.b), Prop.str2 `raw`
	bigint   // Literal.value of a BigInt literal: Prop.str is its decimal digits (with `-`)
	regexp   // Literal.value of a regular expression V8 accepts: a RegExp object
}

// Prop is one own enumerable property of a node, other than `type`, `range`, `loc` and
// `parent`. A property whose value is `undefined` is not stored.
pub struct Prop {
pub:
	key  Key
	kind ValueKind
	b    bool
	num  f64
	idx  int
	str  string
	str2 string
}

// EsNode is an ESTree node. `start` and `end` are its `range` in bytes of the source (the end of
// its last token). `ts` is the tree-sitter node it was converted from, when `has_ts` (for a node
// typescript-estree makes up, like a ChainExpression or the TSTypeAnnotation of a type predicate,
// the node it is made from; a JSXText has none). `parent` is -1 for the Program.
pub struct EsNode {
pub mut:
	typ    NodeType
	start  int
	end    int
	parent int = -1
	ts     C.vt_node
	has_ts bool
	props  []Prop
}

pub struct EsTree {
pub mut:
	nodes []EsNode
	lists [][]int
	root  int
	// src is the text the tree was converted from; line_starts are the byte offsets where its
	// lines start, and line_units the UTF-16 offsets of the same places (see positions.v).
	src         string
	line_starts []int
	line_units  []int
	// text_lines are the starts of the lines of ESLint's `sourceCode.lines` when they are not those of the
	// locations (line_starts): in a .vue file with a line that does not end at a line feed. Empty in any other.
	text_lines []int
	// visit, when not empty, are the nodes a rule's listeners get (by index): the others are
	// still in the tree, but a traversal (steps) does not stop at them. A rule of ESLint run on the
	// expressions of a Vue template gets only the nodes vue-eslint-parser's traversal visits, and
	// not the code around them that makes a snippet parse (rules/vue_wrap.v).
	visit []bool
	// foreign are the types of the nodes that are not ESTree's, by index: the Svelte nodes a
	// .svelte file's template expressions are under (`SvelteIfBlock`…), whose `typ` is a
	// placeholder no rule handles (rules/svelte_file.v), and the parent of the expressions of a
	// snippet of a Vue template (`VExpressionContainer`, `VOnExpression`…; rules/vue_wrap.v).
	foreign map[int]string
	// foreign_props are the properties of the nodes of `foreign` a selector may read (esquery), by
	// index: they are named by the parser of the file, not by Key (rules/svelte_selectors.v).
	foreign_props map[int][]ForeignProp
	// statement_owners say, in the tree of a .svelte file, what ESLint has the statements of the
	// Program in, by index: a number for each SvelteScriptElement, which has the statements of its
	// <script>, and -1 for the ones that wrap the template's code, which are in no list. So are the
	// ones of a block that is a wrapper too (rules/svelte_statements.v). Empty in any other tree.
	statement_owners map[int]int
	// wrapper_functions are the functions of the tree of a .svelte file that ESLint does not have, by
	// index: the ones that give the parameters of a block ({#each}, {#snippet}…) their scope. The code
	// in them is in the code path around the block.
	wrapper_functions map[int]bool
	// template: the nodes are the ones of a .vue file's document, which vue-eslint-parser visits by keys
	// of its own (template_children). Only selectors read such a tree (rules/vue_selectors.v): it also
	// has the objects a selector reaches from a node that are none, as tokens (their type in `foreign` is
	// '' when they have no `type`, their `parent` no_parent, and `start` -1 when they have no `range`).
	template bool
	// locs are the ranges the `loc` of a node goes over, by index, when that is not its `range`.
	locs map[int][]int
	// css: the tree is the one of a .css file (rules/css_selectors.v), which only selectors read. Its
	// nodes have no `range` and no `parent`, the columns of their `loc` count from 1, with an `offset`,
	// and none is of a class (`:statement`).
	css bool
}

const no_foreign_props = []ForeignProp{}

// no_parent is the `parent` of an object that has no such property (EsTree.template).
pub const no_parent = -2

// ForeignProp is a property of a node that is not ESTree's (its `prop.key` says nothing).
// A property that is a list of strings, which no ESTree node has, is `strings` when `is_strings`. One
// that is `unvisited` is not among the visitor keys of the node: a selector reads it, but does not look
// for nodes there (`:has`, siblings). The one named '' is what String(node) gives.
pub struct ForeignProp {
pub:
	name       string
	prop       Prop
	strings    []string
	is_strings bool
	unvisited  bool
}

// foreign_props_of are the properties of a node that is not ESTree's (EsTree.foreign_props).
pub fn (t &EsTree) foreign_props_of(i int) []ForeignProp {
	return if t.foreign_props.len == 0 {
		no_foreign_props
	} else {
		t.foreign_props[i] or { no_foreign_props }
	}
}

// type_name is the `type` of a node, that of a node that is not ESTree's included (EsTree.foreign).
pub fn (t &EsTree) type_name(i int) string {
	if t.foreign.len > 0 {
		if name := t.foreign[i] {
			return name
		}
	}
	return t.nodes[i].typ.type_name()
}

// in_one_list: the statements `a` and `b` of a list of the tree are in one list for ESLint too (see
// EsTree.statement_owners).
pub fn (t &EsTree) in_one_list(a int, b int) bool {
	if t.statement_owners.len == 0 {
		return true
	}
	owner := t.statement_owners[a] or { return b !in t.statement_owners }
	return owner >= 0 && (t.statement_owners[b] or { -1 }) == owner
}

// visits: a rule's listeners get the node (see EsTree.visit).
@[inline]
pub fn (t &EsTree) visits(i int) bool {
	return t.visit.len == 0 || t.visit[i]
}

// Value is the value of a property as a sum type (see EsTree.get).
pub type Value = Undefined
	| Null
	| bool
	| f64
	| string
	| NodeRef
	| NodeList
	| RegexInfo
	| TemplateValue
	| BigIntValue
	| RegExpValue

// Undefined is the value of a property the node does not have (or has as `undefined`).
pub struct Undefined {}

pub struct Null {}

pub struct NodeRef {
pub:
	index int
}

// NodeList is an array of nodes; -1 is a hole (`null`, as in `[a, , b]`).
pub struct NodeList {
pub:
	items []int
}

// RegexInfo is `Literal.regex`.
pub struct RegexInfo {
pub:
	pattern string
	flags   string
}

// TemplateValue is `TemplateElement.value`: `cooked` is null (has_cooked false) in a tagged
// template with an invalid escape.
pub struct TemplateValue {
pub:
	cooked     string
	has_cooked bool
	raw        string
}

// BigIntValue is the value of a BigInt literal (a JavaScript bigint), in decimal digits.
pub struct BigIntValue {
pub:
	digits string
}

// RegExpValue is the value of a regular expression literal that V8 accepts (a RegExp object;
// one it rejects has the value null).
pub struct RegExpValue {}

// prop returns the stored property, if the node has it.
pub fn (t &EsTree) prop(i int, key Key) ?Prop {
	if i < 0 {
		return none
	}
	for p in t.nodes[i].props {
		if p.key == key {
			return p
		}
	}
	return none
}

// get returns the value of a property of the node `i`.
pub fn (t &EsTree) get(i int, key Key) Value {
	p := t.prop(i, key) or { return Undefined{} }
	return t.value_of(p)
}

// value_of converts a stored property to a Value.
pub fn (t &EsTree) value_of(p Prop) Value {
	return match p.kind {
		.null { Null{} }
		.bool { p.b }
		.number { p.num }
		.string { p.str }
		.node { NodeRef{p.idx} }
		.list { NodeList{t.lists[p.idx]} }
		.regex { RegexInfo{p.str, p.str2} }
		.template { TemplateValue{p.str, !p.b, p.str2} }
		.bigint { BigIntValue{p.str} }
		.regexp { RegExpValue{} }
	}
}

// node returns the node a property refers to, or none (absent, null or not a node).
pub fn (t &EsTree) node(i int, key Key) ?int {
	p := t.prop(i, key)?
	if p.kind == .node {
		return p.idx
	}
	return none
}

// list returns the list a property holds, or none.
pub fn (t &EsTree) list(i int, key Key) ?[]int {
	p := t.prop(i, key)?
	if p.kind == .list {
		return t.lists[p.idx]
	}
	return none
}

// string_of returns the string a property holds (`name`, `operator`, `raw`…), or none.
pub fn (t &EsTree) string_of(i int, key Key) ?string {
	p := t.prop(i, key)?
	if p.kind == .string {
		return p.str
	}
	return none
}

// flag returns the boolean a property holds, or none.
pub fn (t &EsTree) flag(i int, key Key) ?bool {
	p := t.prop(i, key)?
	if p.kind == .bool {
		return p.b
	}
	return none
}

// typ is the type of the node `i`.
pub fn (t &EsTree) typ(i int) NodeType {
	return t.nodes[i].typ
}

// ts_node is the tree-sitter node the ESTree node was converted from, if any.
pub fn (t &EsTree) ts_node(i int) ?C.vt_node {
	n := t.nodes[i]
	if n.has_ts {
		return n.ts
	}
	return none
}

const keys_by_name = build_keys_by_name()

fn build_keys_by_name() map[string]Key {
	mut m := map[string]Key{}
	for k, name in key_names {
		m[name] = unsafe { Key(k) }
	}
	return m
}

// key_from_name is the Key of an ESTree property name.
pub fn key_from_name(name string) ?Key {
	return keys_by_name[name] or { return none }
}
