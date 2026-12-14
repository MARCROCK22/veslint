module refa

// The removeUnnecessaryAssertions transformer, and what it shares with applyAssertions.

enum Triviality {
	accept
	reject
	depends
}

fn (t Triviality) negated(negate bool) Triviality {
	return match t {
		.depends { Triviality.depends }
		.accept {
			if negate { Triviality.reject } else { Triviality.accept }
		}
		.reject {
			if negate { Triviality.accept } else { Triviality.reject }
		}
	}
}

// trivial_result is getTrivialResult.
fn (assertion &Node) trivial_result() Triviality {
	if assertion.alternatives.len == 0 {
		return Triviality.reject.negated(assertion.negate)
	}
	if assertion.alternatives.any(it.is_potentially_empty()) {
		return Triviality.accept.negated(assertion.negate)
	}
	return .depends
}

// trivial_result_with_after is getTrivialResultWithAfter.
fn (mut x TransformContext) trivial_result_with_after(mut assertion Node, after LookChar) Triviality {
	direction := direction_of(assertion.ahead)
	if x.remove_rejecting_branches(mut assertion, after.set, after.edge, direction) {
		x.changed = true
		if assertion.alternatives.len == 0 {
			return Triviality.reject.negated(assertion.negate)
		}
	}
	if after.edge {
		return .depends
	}
	first := first_consumed_of(assertion.alternatives, direction, x.maximum)
	if first.empty {
		return .depends
	}
	if after.set.is_disjoint_with(first.set) {
		return Triviality.reject.negated(assertion.negate)
	}
	if assertion.accepts_single_character(first, after.set) {
		return Triviality.accept.negated(assertion.negate)
	}
	return .depends
}

// accepts_single_character tells if the assertion looks at one character only, and all those of the
// set are accepted.
fn (assertion &Node) accepts_single_character(first ConsumedChar, set &CharSet) bool {
	if assertion.has_inner_assertion() {
		return false
	}
	range := length_range_of_alternatives(assertion.alternatives) or { return false }
	return range.max == 1 && first.exact && set.is_subset_of(first.set)
}

// remove_trivial_assertions is removeTrivialAssertions; with the path, the characters around the
// assertion count too (analyzeAssertion).
fn (mut x TransformContext) remove_trivial_assertions(mut node Node, stack []&Node, with_path bool) {
	for i := 0; i < node.elements.len; i++ {
		mut element := node.elements[i]
		if element.kind != .assertion {
			continue
		}
		result := if with_path {
			x.analyze_assertion(stack, mut element)
		} else {
			element.trivial_result()
		}
		if result == .accept {
			x.changed = true
			node.elements = splice(node.elements, i, 1)
			i--
		} else if result == .reject {
			x.changed = true
			node.elements = [new_alternation([])]
			break
		}
	}
}

// remove_trivial_in_path visits the tree as onExpression does: the concatenations when they are left.
fn (mut x TransformContext) remove_trivial_in_path(mut node Node, above []&Node) {
	if node.kind in [.character_class, .unknown] {
		return
	}
	mut stack := []&Node{cap: above.len + 1}
	stack << above
	stack << node
	for child in node.children() {
		mut c := unsafe { child }
		x.remove_trivial_in_path(mut c, stack)
	}
	if node.kind == .concatenation {
		x.remove_trivial_assertions(mut node, stack, true)
	}
}

fn (mut x TransformContext) analyze_assertion(stack []&Node, mut assertion Node) Triviality {
	trivial := assertion.trivial_result()
	if trivial != .depends {
		return trivial
	}
	direction := direction_of(assertion.ahead)
	// getTrivialResultBecauseOfNeighbor
	parent := stack.last()
	step := if direction == .ltr { -1 } else { 1 }
	for i := index_of(parent.elements, assertion) + step; i >= 0 && i < parent.elements.len; i += step {
		element := parent.elements[i]
		if element.kind != .assertion {
			break
		}
		if element.ahead != assertion.ahead || element.negate {
			continue
		}
		after := first_consumed_of(element.alternatives, direction, x.maximum).to_look()
		if x.trivial_result_with_after(mut assertion, after) != .depends {
			// The library returns the first result here, not that of the neighbour.
			return .depends
		}
	}
	return x.trivial_result_with_after(mut assertion, first_char_after(stack, assertion,
		direction, x.maximum))
}

// negated_character is isNegatedSingleCharAssertion.
fn (n &Node) negated_character(ahead bool) ?&CharSet {
	if n.kind == .assertion && n.ahead == ahead && n.negate {
		single := n.single_element(.character_class)?
		return single.characters
	}
	return none
}

fn (mut x TransformContext) remove_nested_negated(mut node Node, direction Direction, ahead bool, set &CharSet) {
	for alternative in node.alternatives {
		mut a := unsafe { alternative }
		for n := 0; n < a.elements.len; n++ {
			at := place(direction, n, a.elements.len)
			mut element := a.elements[at]
			if element.kind == .assertion {
				if own := element.negated_character(ahead) {
					if own.is_subset_of(set) {
						x.changed = true
						a.elements = splice(a.elements, at, 1)
						n--
					}
				}
			} else {
				if element.kind == .alternation || (element.kind == .quantifier && element.max == 1) {
					x.remove_nested_negated(mut element, direction, ahead, set)
				}
				break
			}
		}
	}
}

// remove_adjacent_assertions is removeAdjacentAssertions: /(?!a)(?!\w)/ is /(?!\w)/.
fn (mut x TransformContext) remove_adjacent_assertions(mut node Node, ahead bool) {
	if node.elements.len < 2 {
		return
	}
	direction := direction_of(ahead)
	for n := 0; n < node.elements.len; n++ {
		set := node.elements[place(direction, n, node.elements.len)].negated_character(ahead) or {
			continue
		}
		mut removed := false
		for k := n + 1; k < node.elements.len; k++ {
			at := place(direction, k, node.elements.len)
			if node.elements[at].kind != .assertion {
				break
			}
			other := node.elements[at].negated_character(ahead) or { continue }
			if other.is_subset_of(set) {
				x.changed = true
				node.elements = splice(node.elements, at, 1)
				k--
			} else if other.is_superset_of(set) {
				x.changed = true
				removed = true
				node.elements = splice(node.elements, place(direction, n, node.elements.len), 1)
				n--
				break
			}
		}
		if removed {
			continue
		}
		len := node.elements.len
		for side in [1, -1] {
			// Going back, the library counts below zero: after the first element comes the last one.
			for k := n + side; k >= -len && k < len; k += side {
				mut other := node.elements[place(direction, if k < 0 { k + len } else { k }, len)]
				if other.kind == .assertion {
					continue
				}
				if other.kind == .alternation || (other.kind == .quantifier && other.max == 1) {
					x.remove_nested_negated(mut other, if side == 1 {
						direction
					} else {
						direction.invert()
					}, ahead, set)
				}
				break
			}
		}
	}
}

// remove_dead_assertion_branches is the removeDeadBranches of this transformer: what an assertion
// may or may not match at its end does not count.
fn (mut x TransformContext) remove_dead_assertion_branches(mut assertion Node) {
	x.trim_branches(mut assertion, direction_of(assertion.ahead).invert())
}

fn (mut x TransformContext) trim_branches(mut node Node, direction Direction) {
	for alternative in node.alternatives {
		mut a := unsafe { alternative }
		for a.elements.len > 0 {
			at := place(direction, 0, a.elements.len)
			mut element := a.elements[at]
			if element.is_potentially_empty() {
				x.changed = true
				a.elements = splice(a.elements, at, 1)
				continue
			}
			if element.kind == .quantifier && element.min != element.max {
				x.changed = true
				element.max = element.min
				element.lazy = false
			}
			if element.kind == .alternation {
				x.trim_branches(mut element, direction)
			}
			break
		}
	}
}

// remove_edge_assertion is removeEdgeAssertion: /(?=$|a)/ is /(?![^a])/.
fn (mut x TransformContext) remove_edge_assertion(mut assertion Node) {
	if assertion.alternatives.len != 2 {
		return
	}
	mut character := -1
	mut edge := -1
	for i, a in assertion.alternatives {
		if a.elements.len != 1 {
			continue
		}
		if character < 0 && a.elements[0].kind == .character_class {
			character = i
		}
		if edge < 0 {
			if set := a.elements[0].negated_character(assertion.ahead) {
				if set.is_all() {
					edge = i
				}
			}
		}
	}
	if character < 0 || edge < 0 {
		return
	}
	x.changed = true
	assertion.alternatives = [assertion.alternatives[character]]
	mut class := assertion.alternatives[0].elements[0]
	class.characters = class.characters.negate()
	assertion.negate = !assertion.negate
}

enum Elimination {
	remove_branch
	remove_element
	keep
}

// remove_rejecting_branches is tryRemoveRejectingAssertionBranches: the branches that cannot match
// when the next character is in `set` (or the end, with `edge`).
fn (x &TransformContext) remove_rejecting_branches(mut parent Node, set &CharSet, edge bool, direction Direction) bool {
	mut changed := false
	mut kept := []&Node{cap: parent.alternatives.len}
	for alternative in parent.alternatives {
		mut a := unsafe { alternative }
		mut keep := true
		for n := 0; n < a.elements.len; n++ {
			at := place(direction, n, a.elements.len)
			mut element := a.elements[at]
			result, inner := x.eliminate_element(mut element, set, edge, direction)
			changed = changed || inner
			if result == .remove_element {
				changed = true
				a.elements = splice(a.elements, at, 1)
				n--
			} else if result == .remove_branch {
				changed = true
				keep = false
				break
			} else if element.kind != .assertion {
				if (element.kind == .alternation
					|| (element.kind == .quantifier && element.min == 1 && element.max == 1))
					&& element.alternatives.len == 1 {
					changed = true
					a.elements = splice(a.elements, at, 1, ...element.alternatives[0].elements)
					n--
				} else {
					break
				}
			}
		}
		if keep {
			kept << a
		}
	}
	if kept.len < parent.alternatives.len {
		parent.alternatives = kept
	}
	return changed
}

fn (x &TransformContext) eliminate_element(mut element Node, set &CharSet, edge bool, direction Direction) (Elimination, bool) {
	match element.kind {
		.assertion {
			if edge && element.negate {
				return Elimination.keep, false
			}
			reject := if element.negate {
				Elimination.remove_element
			} else {
				Elimination.remove_branch
			}
			accept := if element.negate {
				Elimination.remove_branch
			} else {
				Elimination.remove_element
			}
			if element.alternatives.len == 0 {
				return reject, false
			}
			if element.alternatives.any(it.is_potentially_empty()) {
				return accept, false
			}
			if direction_of(element.ahead) != direction {
				return Elimination.keep, false
			}
			changed := x.remove_rejecting_branches(mut element, set, edge, direction)
			if changed && element.alternatives.len == 0 {
				return reject, true
			}
			first := first_consumed_of(element.alternatives, direction, x.maximum)
			if first.empty {
				return Elimination.keep, changed
			}
			if set.is_disjoint_with(first.set) {
				return reject, changed
			}
			if element.accepts_single_character(first, set) {
				return accept, changed
			}
			return Elimination.keep, changed
		}
		.alternation {
			changed := x.remove_rejecting_branches(mut element, set, edge, direction)
			return if element.alternatives.len == 0 {
				Elimination.remove_branch
			} else {
				Elimination.keep
			}, changed
		}
		.character_class {
			return if element.characters.is_disjoint_with(set) {
				Elimination.remove_branch
			} else {
				Elimination.keep
			}, false
		}
		.quantifier {
			if element.max == 0 {
				return Elimination.remove_element, false
			}
			dead := if element.min == 0 {
				Elimination.remove_element
			} else {
				Elimination.remove_branch
			}
			if element.max == 1 {
				changed := x.remove_rejecting_branches(mut element, set, edge, direction)
				return if element.alternatives.len == 0 { dead } else { Elimination.keep }, changed
			}
			first := first_consumed_of(element.alternatives, direction, x.maximum)
			return if !first.empty && first.set.is_disjoint_with(set) {
				dead
			} else {
				Elimination.keep
			}, false
		}
		else {
			return Elimination.keep, false
		}
	}
}
