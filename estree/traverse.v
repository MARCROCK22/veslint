module estree

// Traversal in the order of ESLint's Traverser (lib/shared/traverser.js) with the visitor keys of
// typescript-eslint: per node, its keys in visitor_keys order; an array is visited in order,
// skipping its holes.

// keys_of are the visitor keys of a node type.
pub fn keys_of(typ NodeType) []Key {
	return visitor_keys[int(typ)]
}

// The keys of typescript-estree's visitor keys that eslint-visitor-keys 5 does not have.
const typescript_only_keys = [Key.type_arguments, .type_parameters, .type_annotation, .return_type,
	.super_type_arguments, .implements_, .decorators]

// template_props are the properties with the children of a node in the traversal of vue-eslint-parser
// (src/ast/traverse.ts), in its order: an ESTree type has the keys of eslint-visitor-keys (a type
// argument in a template is not visited); a type that is not there (`TS*`, AccessorProperty,
// Decorator) the ones of getFallbackKeys, its own properties in the order typescript-estree creates
// them, which is alphabetical.
fn (t &EsTree) template_props(i int) []Prop {
	typ := t.nodes[i].typ
	if typ in [.accessor_property, .decorator] || typ.type_name().starts_with('TS') {
		mut props := t.nodes[i].props.filter(it.kind in [.node, .list])
		props.sort(a.key.key_name() < b.key.key_name())
		return props
	}
	mut props := []Prop{}
	for key in visitor_keys[int(typ)] {
		if key in typescript_only_keys {
			continue
		}
		p := t.prop(i, key) or { continue }
		if p.kind in [.node, .list] {
			props << p
		}
	}
	return props
}

// template_children are the children of `i` in the traversal of vue-eslint-parser (template_props).
pub fn (t &EsTree) template_children(i int) []int {
	mut out := []int{}
	for p in t.template_props(i) {
		if p.kind == .node {
			out << p.idx
			continue
		}
		for item in t.lists[p.idx] {
			if item >= 0 {
				out << item
			}
		}
	}
	return out
}

// child_lists are the lists among the visitor keys of a node.
pub fn (t &EsTree) child_lists(i int) [][]int {
	mut out := [][]int{}
	if t.template {
		for p in t.template_props(i) {
			if p.kind == .list {
				out << t.lists[p.idx]
			}
		}
		return out
	}
	for key in visitor_keys[int(t.nodes[i].typ)] {
		if items := t.list(i, key) {
			out << items
		}
	}
	return out
}

// children are the child nodes of `i` in traversal order.
pub fn (t &EsTree) children(i int) []int {
	if t.template {
		return t.template_children(i)
	}
	mut out := []int{}
	for key in visitor_keys[int(t.nodes[i].typ)] {
		p := t.prop(i, key) or { continue }
		match p.kind {
			.node {
				out << p.idx
			}
			.list {
				for item in t.lists[p.idx] {
					if item >= 0 {
						out << item
					}
				}
			}
			else {}
		}
	}
	return out
}

// push_children_reversed pushes the children of `i` (what children gives) in reverse order, without
// the array children makes: steps does it for every node of the file.
fn (t &EsTree) push_children_reversed(i int, mut stack []int) {
	keys := visitor_keys[int(t.nodes[i].typ)]
	for k := keys.len - 1; k >= 0; k-- {
		p := t.prop(i, keys[k]) or { continue }
		match p.kind {
			.node {
				stack << p.idx
			}
			.list {
				items := t.lists[p.idx]
				for j := items.len - 1; j >= 0; j-- {
					if items[j] >= 0 {
						stack << items[j]
					}
				}
			}
			else {}
		}
	}
}

// Step is one event of a traversal: entering or leaving a node.
pub struct Step {
pub:
	node  int
	leave bool
}

// steps are the enter and leave events of a traversal from the root, in order (of the nodes it
// visits: see EsTree.visit).
pub fn (t &EsTree) steps() []Step {
	mut out := []Step{cap: t.nodes.len * 2}
	if t.root < 0 {
		return out
	}
	// The stack holds nodes to enter, and the leave events (as -2 - index) to emit after their
	// children.
	mut stack := [t.root]
	for stack.len > 0 {
		top := stack.pop()
		if top < -1 {
			if t.visits(-2 - top) {
				out << Step{-2 - top, true}
			}
			continue
		}
		if t.visits(top) {
			out << Step{top, false}
		}
		stack << -2 - top
		t.push_children_reversed(top, mut stack)
	}
	return out
}

// traverse calls `enter` and `leave` with each node and its parent (-1 for the root), in the
// order of ESLint's Traverser.
pub fn (t &EsTree) traverse(enter fn (node int, parent int), leave fn (node int, parent int)) {
	for step in t.steps() {
		parent := t.nodes[step.node].parent
		if step.leave {
			leave(step.node, parent)
		} else {
			enter(step.node, parent)
		}
	}
}
