module refa

import math

// transform of refa and its transformers, all with `ignoreAmbiguity` and `ignoreOrder`.

pub enum Transformer {
	remove_unnecessary_assertions
	apply_assertions
	sort_assertions
	factor_out
	make_greedy
	merge_with_quantifier
	move_up_empty
	nested_quantifiers
	inline
	remove_dead_branches
	union_characters
	replace_assertions // by the empty set
}

// simplify is the combined transformer of the same name.
pub const simplify = [Transformer.remove_unnecessary_assertions, .apply_assertions, .sort_assertions,
	.factor_out, .make_greedy, .merge_with_quantifier, .move_up_empty, .nested_quantifiers, .inline,
	.remove_dead_branches, .union_characters]

struct TransformContext {
	maximum int
mut:
	changed bool
	// A transformer of refa threw: `Rejecting branch wasn't removed properly.`
	failed bool
}

// transform changes the expression until no transformer changes it, 10 passes at most.
pub fn transform(transformers []Transformer, mut ast Node) ! {
	transform_passes(transformers, mut ast, 10)!
}

fn transform_passes(transformers []Transformer, mut ast Node, max_passes int) ! {
	mut context := &TransformContext{
		maximum: first_maximum(ast) or { 0 }
	}
	for _ in 0 .. max_passes {
		context.changed = false
		context.pass(transformers, mut ast)
		if context.failed {
			return error("Rejecting branch wasn't removed properly.")
		}
		if !context.changed {
			break
		}
	}
}

// first_maximum is determineMaxCharacter: of the first character class.
fn first_maximum(n &Node) ?int {
	if n.kind == .character_class {
		return n.characters.maximum
	}
	for child in n.children() {
		if maximum := first_maximum(child) {
			return maximum
		}
	}
	return none
}

fn (mut x TransformContext) pass(transformers []Transformer, mut node Node) {
	// The children of a node do not change while they are visited: what changes is the node itself.
	for child in node.children() {
		mut c := unsafe { child }
		x.pass(transformers, mut c)
	}
	if node.kind !in [.character_class, .unknown] {
		x.apply(transformers, mut node)
	}
}

// apply runs the transformers on one node.
fn (mut x TransformContext) apply(transformers []Transformer, mut node Node) {
	concat := node.kind == .concatenation
	for t in transformers {
		match t {
			.remove_unnecessary_assertions {
				match node.kind {
					.assertion {
						x.remove_dead_assertion_branches(mut node)
						x.remove_edge_assertion(mut node)
					}
					.concatenation {
						x.remove_trivial_assertions(mut node, [], false)
						x.remove_adjacent_assertions(mut node, true)
						x.remove_adjacent_assertions(mut node, false)
					}
					.expression {
						x.remove_trivial_in_path(mut node, [])
					}
					else {}
				}
			}
			.apply_assertions {
				if concat {
					x.apply_assertions(mut node)
				}
			}
			.sort_assertions {
				if concat {
					x.sort_assertions(mut node)
				}
			}
			.factor_out {
				if !concat {
					x.factor_out(mut node)
				}
			}
			.make_greedy {
				if node.kind == .quantifier && node.lazy {
					x.changed = true
					node.lazy = false
				}
			}
			.merge_with_quantifier {
				if concat {
					x.merge_with_quantifier(mut node)
				}
			}
			.move_up_empty {
				if !concat {
					x.move_up_empty(mut node)
				}
			}
			.nested_quantifiers {
				if node.kind == .quantifier {
					x.nested_quantifiers(mut node)
				}
			}
			.inline {
				match node.kind {
					.concatenation { x.inline_concatenation(mut node) }
					.assertion { x.inline_assertion(mut node) }
					else { x.inline_parent(mut node) }
				}
			}
			.remove_dead_branches {
				if concat {
					x.remove_dead_elements(mut node)
				} else {
					x.remove_dead_alternatives(mut node)
				}
			}
			.union_characters {
				if !concat {
					x.union_characters(mut node)
				}
			}
			.replace_assertions {
				if node.kind in [.alternation, .expression, .quantifier] {
					kept := node.alternatives.filter(!it.elements.any(it.kind == .assertion))
					if kept.len < node.alternatives.len {
						x.changed = true
						node.alternatives = kept
					}
				}
			}
		}
		if x.failed {
			return
		}
	}
}

// splice replaces `count` elements at an index by others, as Array.prototype.splice.
fn splice(list []&Node, index int, count int, items ...&Node) []&Node {
	mut out := []&Node{cap: list.len + items.len}
	out << list[..index]
	out << items
	out << list[index + count..]
	return out
}

// place is the index of the `n`-th element from the start of the direction.
fn place(direction Direction, n int, len int) int {
	return if direction == .ltr { n } else { len - 1 - n }
}

// oriented reverses a list when the direction is rtl: withDirection.
fn oriented(direction Direction, list []&Node) []&Node {
	return if direction == .rtl { list.reverse() } else { list }
}

// --- inline

fn (mut x TransformContext) inline_concatenation(mut node Node) {
	for i := 0; i < node.elements.len; i++ {
		current := node.elements[i]
		if current.kind == .alternation {
			if current.alternatives.len == 1 {
				node.elements = splice(node.elements, i, 1, ...current.alternatives[0].elements)
				x.changed = true
				i--
			}
		} else if current.kind == .quantifier {
			if current.max == 0 {
				node.elements = splice(node.elements, i, 1)
				x.changed = true
				i--
			} else if current.min == 1 && current.max == 1 {
				x.changed = true
				if current.alternatives.len == 1 {
					node.elements = splice(node.elements, i, 1, ...current.alternatives[0].elements)
					i--
				} else {
					node.elements[i] = new_alternation(current.alternatives)
				}
			}
		}
	}
}

fn (mut x TransformContext) inline_parent(mut node Node) {
	for i := 0; i < node.alternatives.len; i++ {
		elements := node.alternatives[i].elements
		if elements.len == 1 && elements[0].kind == .alternation {
			node.alternatives = splice(node.alternatives, i, 1, ...elements[0].alternatives)
			x.changed = true
			i--
		}
	}
}

fn (mut x TransformContext) inline_assertion(mut node Node) {
	x.inline_parent(mut node)
	if node.alternatives.len == 1 && node.alternatives[0].elements.len == 1 {
		single := node.alternatives[0].elements[0]
		if single.kind == .assertion {
			node.ahead = single.ahead
			node.negate = node.negate != single.negate
			node.alternatives = single.alternatives
			x.changed = true
			return
		}
	}
	if try_inline_assertions(mut node, node.ahead) {
		x.changed = true
	}
}

// try_inline_assertions is tryInlineAssertions of the alternatives of a node.
fn try_inline_assertions(mut node Node, ahead bool) bool {
	mut changed := false
	for alternative in node.alternatives {
		mut a := unsafe { alternative }
		if try_inline_assertions_concat(mut a, ahead) {
			changed = true
		}
	}
	return changed
}

fn try_inline_assertions_concat(mut concat Node, ahead bool) bool {
	len := concat.elements.len
	if len == 0 {
		return false
	}
	direction := if ahead { Direction.rtl } else { Direction.ltr }
	mut at := -1
	for n in 0 .. len {
		i := place(direction, n, len)
		element := concat.elements[i]
		if element.kind == .assertion && !element.negate && element.ahead == ahead {
			at = i
			break
		}
		if !element.is_zero_length() {
			break
		}
	}
	if at >= 0 {
		mut assertion := concat.elements[at]
		mut rest := splice(concat.elements, at, 1)
		try_inline_assertions(mut assertion, ahead)
		inlined := if assertion.alternatives.len == 1 {
			assertion.alternatives[0].elements
		} else {
			[new_alternation(assertion.alternatives)]
		}
		mut all := []&Node{cap: rest.len + inlined.len}
		if ahead {
			all << rest
			all << inlined
		} else {
			all << inlined
			all << rest
		}
		concat.elements = all
		return true
	}
	mut element := concat.elements[place(direction, 0, len)]
	if element.kind == .alternation || (element.kind == .quantifier && element.max == 1) {
		return try_inline_assertions(mut element, ahead)
	}
	return false
}

// --- removeDeadBranches

fn (n &Node) is_dead() bool {
	return match n.kind {
		.alternation, .expression { n.alternatives.all(it.is_dead()) }
		.assertion, .unknown { false }
		.character_class { n.characters.is_empty() }
		.concatenation { n.elements.len == 1 && n.elements[0].is_dead() }
		.quantifier { n.min > 0 && n.alternatives.all(it.is_dead()) }
	}
}

fn (mut x TransformContext) remove_dead_elements(mut node Node) {
	mut dead := -1
	for i := 0; i < node.elements.len && dead < 0; i++ {
		current := node.elements[i]
		if current.kind == .quantifier {
			if current.alternatives.all(it.is_dead()) {
				if current.min == 0 {
					node.elements = splice(node.elements, i, 1)
					x.changed = true
					i--
				} else {
					dead = i
				}
			}
		} else if current.is_dead() {
			dead = i
		}
	}
	if dead >= 0 && node.elements.len > 1 {
		node.elements = [node.elements[dead]]
		x.changed = true
	}
}

fn (mut x TransformContext) remove_dead_alternatives(mut node Node) {
	kept := node.alternatives.filter(!it.is_dead())
	if kept.len < node.alternatives.len {
		x.changed = true
		node.alternatives = kept
	}
}

// --- sortAssertions

fn (mut x TransformContext) sort_assertions(mut node Node) {
	mut start := 0
	for i in 0 .. node.elements.len + 1 {
		if i < node.elements.len && node.elements[i].kind == .assertion {
			continue
		}
		// a selection sort with swaps, the lookbehinds first
		for at in start .. i - 1 {
			mut least := at
			for j in at + 1 .. i {
				if !node.elements[j].ahead && node.elements[least].ahead {
					least = j
				}
			}
			if least != at {
				node.elements[least], node.elements[at] = node.elements[at], node.elements[least]
				x.changed = true
			}
		}
		start = i + 1
	}
}

// --- mergeWithQuantifier

// has_single_element tells if the node has one alternative with one element, of that kind.
fn (n &Node) single_element(kind NodeKind) ?&Node {
	if n.alternatives.len == 1 && n.alternatives[0].elements.len == 1
		&& n.alternatives[0].elements[0].kind == kind {
		return n.alternatives[0].elements[0]
	}
	return none
}

fn (mut x TransformContext) consume_using_infinite(quant &Node, after &Node, direction Direction) {
	if !math.is_inf(quant.max, 1)
		|| (after.kind != .alternation && !(after.kind == .quantifier && after.max == 1)) {
		return
	}
	for alternative in after.alternatives {
		mut a := unsafe { alternative }
		if a.elements.len == 0 {
			continue
		}
		at := place(direction, 0, a.elements.len)
		mut first := a.elements[at]
		if first.kind == .quantifier && first.max != first.min
			&& structurally_equal_alternatives(quant.alternatives, first.alternatives) {
			first.max = first.min
			if first.max == 0 {
				a.elements = splice(a.elements, at, 1)
			}
			x.changed = true
		} else if first.kind == .alternation || (first.kind == .quantifier && first.max == 1) {
			x.consume_using_infinite(quant, first, direction)
		}
	}
}

fn (mut x TransformContext) consume_non_quantifier(mut node Node, direction Direction) {
	mut kept := []&Node{cap: node.elements.len}
	for n in 0 .. node.elements.len {
		after := node.elements[place(direction, n, node.elements.len)]
		if kept.len > 0 {
			mut before := kept.last()
			if before.kind == .quantifier && before.equals_quantified(after) {
				before.min++
				before.max++
				x.changed = true
				continue
			}
		}
		kept << after
	}
	for i := 0; i < kept.len; i++ {
		mut current := kept[i]
		if current.kind != .quantifier || current.alternatives.len != 1 {
			continue
		}
		inner := current.alternatives[0].elements
		if inner.len < 2 || i + 1 + inner.len > kept.len {
			continue
		}
		mut same := true
		for j, e in inner {
			if !e.structurally_equal(kept[i + 1 + place(direction, j, inner.len)]) {
				same = false
				break
			}
		}
		if same {
			x.changed = true
			current.min++
			current.max++
			kept = splice(kept, i + 1, inner.len)
			i--
		}
	}
	for i in 1 .. kept.len {
		if kept[i - 1].kind == .quantifier {
			x.consume_using_infinite(kept[i - 1], kept[i], direction)
		}
	}
	node.elements = oriented(direction, kept)
}

fn (mut x TransformContext) merge_with_quantifier(mut node Node) {
	x.consume_non_quantifier(mut node, .ltr)
	x.consume_non_quantifier(mut node, .rtl)
	mut kept := []&Node{cap: node.elements.len}
	for after in node.elements {
		if kept.len > 0 && after.kind == .quantifier {
			mut before := kept.last()
			if before.kind == .quantifier
				&& structurally_equal_alternatives(before.alternatives, after.alternatives) {
				before.min += after.min
				before.max += after.max
				x.changed = true
				continue
			}
		}
		kept << after
	}
	node.elements = kept
}

// --- moveUpEmpty

fn (mut x TransformContext) move_up_empty(mut node Node) {
	if node.alternatives.len < 2 {
		return
	}
	mut mutated := false
	mut need_quantifier := true
	mut kept := []&Node{cap: node.alternatives.len}
	for alternative in node.alternatives {
		mut a := unsafe { alternative }
		if a.is_empty() {
			mutated = true
			continue
		}
		kept << a
		if a.elements.len == 1 {
			mut first := a.elements[0]
			if first.kind == .quantifier && first.min == 0 && first.max > 0 {
				mutated = true
				first.min = 1
				if first.max == 1 && first.alternatives.len == 1 {
					a.elements = first.alternatives[0].elements
				}
				continue
			}
		}
		if a.is_potentially_empty() {
			need_quantifier = false
		}
	}
	if !mutated {
		return
	}
	x.changed = true
	node.alternatives = kept
	if !need_quantifier {
		return
	}
	// makeContentOptional
	if kept.len == 0 {
		node.alternatives = [new_concatenation([])]
		return
	}
	if quant := node.single_element(.quantifier) {
		if quant.min == 1 {
			mut q := unsafe { quant }
			q.min = 0
			return
		}
	}
	node.alternatives = [new_concatenation([new_quantifier(0, 1, false, kept)])]
}

// --- nestedQuantifiers

fn (mut x TransformContext) nested_quantifiers(mut node Node) {
	if node.max == 0 {
		return
	}
	if node.alternatives.len == 1 {
		child := node.single_element(.quantifier) or { return }
		if child.max == 0 {
			return
		}
		a, b, c, d := child.min, child.max, node.min, node.max
		condition := if math.is_inf(b, 1) && c == 0 {
			a <= 1
		} else {
			c == d || b * c + 1 >= a * (c + 1)
		}
		if condition {
			x.changed = true
			node.min = a * c
			node.max = b * d
			node.alternatives = child.alternatives
		}
		return
	}
	for alternative in node.alternatives {
		if alternative.elements.len != 1 || alternative.elements[0].kind != .quantifier {
			continue
		}
		mut child := alternative.elements[0]
		if child.max == 0 {
			continue
		}
		if child.min == 0 && node.min == 0 {
			x.changed = true
			child.min = 1
		}
		if child.max > 1 && math.is_inf(node.max, 1) && child.min <= 1 {
			x.changed = true
			child.max = 1
		}
	}
}

// --- unionCharacters

fn (mut x TransformContext) union_characters(mut node Node) {
	if node.alternatives.len < 2 {
		return
	}
	mut main := unsafe { &Node(nil) }
	mut kept := []&Node{cap: node.alternatives.len}
	for alternative in node.alternatives {
		if alternative.elements.len == 1 && alternative.elements[0].kind == .character_class {
			element := alternative.elements[0]
			if main != unsafe { nil } {
				x.changed = true
				main.characters = main.characters.union_with(element.characters)
				continue
			}
			main = element
		}
		kept << alternative
	}
	node.alternatives = kept
}
