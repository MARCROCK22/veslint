module refa

import math

// The parts of refa's ast-analysis that look at the characters around an element. They are not those
// of regexp-ast-analysis: the union of exact and inexact sets depends on the order here.

pub enum Direction {
	ltr
	rtl
}

pub fn direction_of(ahead bool) Direction {
	return if ahead { .ltr } else { .rtl }
}

pub fn (d Direction) invert() Direction {
	return if d == .ltr { .rtl } else { .ltr }
}

// LookChar is FirstLookChar: the character that must be next, `edge` when it can be the end.
struct LookChar {
	set   &CharSet
	edge  bool
	exact bool
}

// ConsumedChar is FirstConsumedChar: `look` counts only when `empty`.
struct ConsumedChar {
	set   &CharSet
	empty bool
	exact bool
	look  LookChar
}

struct CharUnion {
mut:
	set   &CharSet
	exact bool = true
}

fn (mut u CharUnion) add(set &CharSet, exact bool) {
	if u.exact && !exact && !u.set.is_superset_of(set) {
		u.exact = false
	} else if !u.exact && exact && set.is_superset_of(u.set) {
		u.exact = true
	}
	u.set = u.set.union_with(set)
}

fn look_anything(maximum int) LookChar {
	return LookChar{
		set:   all_set(maximum)
		edge:  true
		exact: true
	}
}

// consumed_nothing is firstConsumedCharEmptyWord.
fn consumed_nothing(maximum int, look LookChar) ConsumedChar {
	return ConsumedChar{
		set:   empty_set(maximum)
		empty: true
		exact: true
		look:  look
	}
}

fn consumed_set(set &CharSet, exact bool) ConsumedChar {
	return ConsumedChar{
		set:   set
		exact: exact
		look:  LookChar{
			set: set
		}
	}
}

fn consumed_union(items []ConsumedChar, maximum int) ConsumedChar {
	mut all := CharUnion{
		set: empty_set(maximum)
	}
	mut look := CharUnion{
		set: empty_set(maximum)
	}
	mut edge := false
	mut empty := false
	for item in items {
		all.add(item.set, item.exact)
		if item.empty {
			empty = true
			look.add(item.look.set, item.look.exact)
			edge = edge || item.look.edge
		}
	}
	return ConsumedChar{
		set:   all.set
		exact: all.exact
		empty: empty
		look:  LookChar{
			set:   look.set
			exact: look.exact
			edge:  edge
		}
	}
}

// ConsumedConcat is firstConsumedCharConcat, one item at a time.
struct ConsumedConcat {
mut:
	all  CharUnion
	look LookChar
	done bool
}

fn new_consumed_concat(maximum int) ConsumedConcat {
	return ConsumedConcat{
		all:  CharUnion{
			set: empty_set(maximum)
		}
		look: look_anything(maximum)
	}
}

fn (mut c ConsumedConcat) add(item ConsumedChar) {
	if c.done {
		return
	}
	c.all.add(item.set.intersect(c.look.set), c.look.exact && item.exact)
	if !item.empty {
		c.done = true
		return
	}
	common := c.look.set.intersect(item.look.set)
	c.look = LookChar{
		set:   common
		exact: (c.look.exact && item.look.exact) || common.is_empty()
		edge:  c.look.edge && item.look.edge
	}
}

fn (c &ConsumedConcat) result() ConsumedChar {
	return ConsumedChar{
		set:   c.all.set
		exact: c.all.exact
		empty: !c.done
		look:  c.look
	}
}

// to_look is firstConsumedToLook.
fn (c ConsumedChar) to_look() LookChar {
	if !c.empty {
		return LookChar{
			set:   c.set
			exact: c.exact
		}
	}
	mut all := CharUnion{
		set: empty_set(c.set.maximum)
	}
	all.add(c.set, c.exact)
	all.add(c.look.set, c.look.exact)
	return LookChar{
		set:   all.set
		exact: all.exact
		edge:  c.look.edge
	}
}

// has_inner_assertion tells if there is an assertion inside the node, not counting itself.
fn (n &Node) has_inner_assertion() bool {
	return n.children().any(it.some_node(fn (d &Node) bool {
		return d.kind == .assertion
	}))
}

// first_consumed_of is getFirstCharConsumedBy of a list of alternatives.
fn first_consumed_of(alternatives []&Node, direction Direction, maximum int) ConsumedChar {
	return consumed_union(alternatives.map(it.first_consumed(direction, maximum)), maximum)
}

// first_consumed is getFirstCharConsumedBy.
fn (n &Node) first_consumed(direction Direction, maximum int) ConsumedChar {
	match n.kind {
		.alternation, .expression {
			return first_consumed_of(n.alternatives, direction, maximum)
		}
		.assertion {
			misdirected := consumed_nothing(maximum, LookChar{
				set:  all_set(maximum)
				edge: true
			})
			if direction_of(n.ahead) != direction {
				return misdirected
			}
			if !n.negate {
				return consumed_nothing(maximum, first_consumed_of(n.alternatives, direction, maximum).to_look())
			}
			if n.has_inner_assertion() {
				return misdirected
			}
			first := first_consumed_of(n.alternatives, direction, maximum)
			range := length_range_of_alternatives(n.alternatives) or {
				return consumed_set(empty_set(maximum), true)
			}
			if first.empty {
				return consumed_set(empty_set(maximum), true)
			}
			if !first.exact || range.max != 1 {
				return misdirected
			}
			return consumed_nothing(maximum, LookChar{
				set:   first.set.negate()
				edge:  true
				exact: true
			})
		}
		.character_class {
			return consumed_set(n.characters, true)
		}
		.concatenation {
			mut concat := new_consumed_concat(maximum)
			for i in 0 .. n.elements.len {
				e := if direction == .ltr {
					n.elements[i]
				} else {
					n.elements[n.elements.len - 1 - i]
				}
				concat.add(e.first_consumed(direction, maximum))
				if concat.done {
					break
				}
			}
			return concat.result()
		}
		.quantifier {
			if n.max == 0 {
				return consumed_nothing(maximum, look_anything(maximum))
			}
			first := first_consumed_of(n.alternatives, direction, maximum)
			if n.min == 0 {
				return consumed_union([
					consumed_nothing(maximum, look_anything(maximum)),
					first,
				],
					maximum)
			}
			return first
		}
		.unknown {
			return consumed_set(all_set(maximum), false)
		}
	}
}

// first_char_after is getFirstCharAfter: `stack` has the ancestors of the element, from the
// expression to its concatenation.
fn first_char_after(stack []&Node, element &Node, direction Direction, maximum int) LookChar {
	mut state := consumed_nothing(maximum, look_anything(maximum))
	mut at := unsafe { element }
	mut depth := stack.len - 1
	enter := fn [direction, maximum] (state ConsumedChar, element &Node) ConsumedChar {
		mut concat := new_consumed_concat(maximum)
		concat.add(state)
		concat.add(element.first_consumed(direction, maximum))
		return concat.result()
	}
	for state.empty {
		// getNextElement: the next element, and the loops that are left before it
		mut loops := []&Node{}
		mut next := unsafe { &Node(nil) }
		for {
			parent := stack[depth]
			index := index_of(parent.elements, at) + if direction == .ltr { 1 } else { -1 }
			if index >= 0 && index < parent.elements.len {
				next = parent.elements[index]
				break
			}
			above := stack[depth - 1]
			if above.kind == .expression || above.kind == .assertion {
				break
			}
			if above.kind == .quantifier && above.max > 1 {
				loops << above
			}
			at = above
			depth -= 2
		}
		for loop in loops {
			state = consumed_union([state, enter(state, loop)], maximum)
		}
		if next == unsafe { nil } {
			break
		}
		state = enter(state, next)
		at = next
	}
	return state.to_look()
}

// index_of is indexOf, by identity.
fn index_of(nodes []&Node, node &Node) int {
	for i, n in nodes {
		if n.is(node) {
			return i
		}
	}
	return -1
}

// structurally_equal_alternatives is structurallyEqual of two lists.
pub fn structurally_equal_alternatives(a []&Node, b []&Node) bool {
	if a.len != b.len {
		return false
	}
	for i, n in a {
		if !n.structurally_equal(b[i]) {
			return false
		}
	}
	return true
}

pub fn (a &Node) structurally_equal(b &Node) bool {
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.alternation, .expression {
			structurally_equal_alternatives(a.alternatives, b.alternatives)
		}
		.assertion {
			a.ahead == b.ahead && a.negate == b.negate
				&& structurally_equal_alternatives(a.alternatives, b.alternatives)
		}
		.character_class {
			a.characters.equals(b.characters)
		}
		.concatenation {
			structurally_equal_alternatives(a.elements, b.elements)
		}
		.quantifier {
			a.min == b.min && a.max == b.max && a.lazy == b.lazy
				&& structurally_equal_alternatives(a.alternatives, b.alternatives)
		}
		.unknown {
			a.id == b.id
		}
	}
}

// equals_quantified is structurallyEqualToQuantifiedElement.
fn (quant &Node) equals_quantified(element &Node) bool {
	if element.kind == .alternation {
		return structurally_equal_alternatives(quant.alternatives, element.alternatives)
	}
	return quant.alternatives.len == 1 && quant.alternatives[0].elements.len == 1
		&& quant.alternatives[0].elements[0].structurally_equal(element)
}

fn (n &Node) max_depth() int {
	mut depth := 0
	for child in n.children() {
		depth = math.max(depth, child.max_depth())
	}
	return depth + 1
}

fn (n &Node) count_nodes() int {
	mut count := 1
	for child in n.children() {
		count += child.count_nodes()
	}
	return count
}
