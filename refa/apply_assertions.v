module refa

import math

// The applyAssertions transformer.

fn (mut x TransformContext) apply_assertions(mut node Node) {
	if node.elements.len == 0 {
		return
	}
	for ahead in [true, false] {
		x.apply_single_character_assertion(mut node, ahead)
	}
	for ahead in [true, false] {
		x.move_assertion_outside_loop(mut node, ahead)
	}
	for ahead in [true, false] {
		x.rewrite_loop_assertion(mut node, ahead)
	}
	for ahead in [true, false] {
		x.move_assertion_into_alternation(mut node, ahead)
	}
	for ahead in [true, false] {
		x.apply_one_character(mut node, ahead)
		if x.failed {
			return
		}
	}
	for ahead in [true, false] {
		x.remove_rejected_branches(mut node, ahead)
	}
	for ahead in [true, false] {
		x.move_character_into_alternation(mut node, ahead)
	}
}

// push_back adds a node at the end in the direction, push_front at its start.
fn push_back(direction Direction, list []&Node, node &Node) []&Node {
	return if direction == .ltr {
		splice(list, list.len, 0, node)
	} else {
		splice(list, 0, 0, node)
	}
}

fn push_front(direction Direction, list []&Node, node &Node) []&Node {
	return push_back(direction.invert(), list, node)
}

// convertible_set is isCharConvertible: the character that the element starts and ends with, as a
// character class or a quantified one.
fn (n &Node) convertible_set() ?&CharSet {
	if n.kind == .character_class {
		return n.characters
	}
	if n.kind == .quantifier && n.min >= 1 {
		single := n.single_element(.character_class)?
		return single.characters
	}
	return none
}

// take_first removes the character that a list of elements starts with.
fn take_first(mut concat Node, direction Direction) {
	at := place(direction, 0, concat.elements.len)
	mut first := concat.elements[at]
	if first.kind == .character_class {
		concat.elements = splice(concat.elements, at, 1)
	} else {
		first.min--
		first.max--
	}
}

fn (n &Node) is_single_character() bool {
	return n.single_element(.character_class) != none
}

struct AssertedCharacter {
	applied  bool
	elements []&Node
}

// assert_character is assertCharacter: the elements in place of the assertion and the character.
fn (mut x TransformContext) assert_character(mut assertion Node, mut character Node) AssertedCharacter {
	direction := direction_of(assertion.ahead)
	if x.remove_rejecting_branches(mut assertion, character.characters, false, direction) {
		x.changed = true
	}
	if assertion.negate {
		mut kept := []&Node{cap: assertion.alternatives.len}
		for alternative in assertion.alternatives {
			if alternative.elements.len == 1 && alternative.elements[0].kind == .character_class {
				character.characters = character.characters.without(alternative.elements[0].characters)
				x.changed = true
			} else {
				kept << alternative
			}
		}
		if kept.len < assertion.alternatives.len {
			assertion.alternatives = kept
			return AssertedCharacter{true, oriented(direction, [&assertion, &character])}
		}
		for alternative in assertion.alternatives {
			mut a := unsafe { alternative }
			if a.elements.len == 0 {
				continue
			}
			first := a.elements[place(direction, 0, a.elements.len)].convertible_set() or { continue }
			x.changed = true
			take_first(mut a, direction)
			mut out := []&Node{}
			if assertion.alternatives.len != 1 {
				others := assertion.alternatives.filter(!it.is(a)).map(it.clone_tree())
				out << new_assertion(assertion.negate, assertion.ahead, others)
			}
			if first.is_superset_of(character.characters) {
				out << character
				out << assertion
				return AssertedCharacter{true, oriented(direction, out)}
			}
			common := first.intersect(character.characters)
			if common.is_empty() {
				x.failed = true
				return AssertedCharacter{}
			}
			character.characters = character.characters.without(first)
			out << new_alternation([
				new_concatenation([&character]),
				new_concatenation(oriented(direction, [new_character_class(common), &assertion])),
			])
			return AssertedCharacter{true, oriented(direction, out)}
		}
		return AssertedCharacter{}
	}
	if assertion.alternatives.len != 1 || assertion.alternatives[0].elements.len == 0 {
		return AssertedCharacter{}
	}
	mut only := assertion.alternatives[0]
	first := only.elements[place(direction, 0, only.elements.len)].convertible_set() or {
		return AssertedCharacter{}
	}
	x.changed = true
	take_first(mut only, direction)
	common := first.intersect(character.characters)
	if common.is_empty() {
		x.failed = true
		return AssertedCharacter{}
	}
	character.characters = common
	return AssertedCharacter{true, oriented(direction, [&character, &assertion])}
}

fn (mut x TransformContext) apply_one_character(mut node Node, ahead bool) {
	if node.elements.len < 2 {
		return
	}
	direction := direction_of(ahead)
	for n := 0; n < node.elements.len; n++ {
		mut assertion := node.elements[place(direction, n, node.elements.len)]
		if assertion.kind != .assertion || assertion.ahead != ahead {
			continue
		}
		// findNextCharConvertible
		mut convertible := unsafe { &Node(nil) }
		for k in n + 1 .. node.elements.len {
			element := node.elements[place(direction, k, node.elements.len)]
			if element.convertible_set() != none {
				convertible = element
				break
			}
			if !element.is_zero_length() {
				break
			}
		}
		if convertible == unsafe { nil } {
			continue
		}
		mut character := convertible
		if convertible.kind == .quantifier {
			character = new_character_class(convertible.alternatives[0].elements[0].characters)
		}
		result := x.assert_character(mut assertion, mut character)
		if x.failed {
			return
		}
		at := place(direction, n, node.elements.len)
		if !result.applied {
			if assertion.is_trivially_accepting() {
				x.changed = true
				node.elements = splice(node.elements, at, 1)
				n--
			}
			continue
		}
		x.changed = true
		mut rest := splice(node.elements, at, 1)
		n--
		mut elements := result.elements.filter(it.kind != .assertion || !it.is_trivially_accepting())
		if convertible.kind == .quantifier {
			convertible.min--
			convertible.max--
			elements = push_back(direction, elements, convertible)
		}
		node.elements = splice(rest, index_of(rest, convertible), 1, ...elements)
	}
}

fn (mut x TransformContext) remove_rejected_branches(mut node Node, ahead bool) {
	if node.elements.len < 2 {
		return
	}
	direction := direction_of(ahead)
	for n := 0; n < node.elements.len; n++ {
		assertion := node.elements[place(direction, n, node.elements.len)]
		if assertion.kind != .assertion || assertion.ahead != ahead
			|| (assertion.negate && !assertion.is_single_character()) {
			continue
		}
		// findNextParent
		mut parent := unsafe { &Node(nil) }
		for k in n + 1 .. node.elements.len {
			element := node.elements[place(direction, k, node.elements.len)]
			if element.is_zero_length() {
				continue
			}
			if element.kind in [.quantifier, .alternation] {
				parent = element
			}
			break
		}
		if parent == unsafe { nil } {
			continue
		}
		first := first_consumed_of(assertion.alternatives, direction, x.maximum)
		if first.empty {
			continue
		}
		set := if assertion.negate { first.set.negate() } else { first.set }
		edge := assertion.negate
		if parent.kind == .quantifier && parent.min == 0 && parent.max >= 1 {
			parent_first := first_consumed_of(parent.alternatives, direction, x.maximum)
			if !parent_first.empty {
				if parent_first.set.is_disjoint_with(set) {
					x.changed = true
					node.elements = splice(node.elements, index_of(node.elements, parent), 1)
					continue
				}
				after := first_char_after([new_expression([&node]), &node], parent, direction, x.maximum)
				if after.set.is_disjoint_with(set) && !(after.edge && edge) {
					x.changed = true
					parent.min = 1
					continue
				}
			}
		}
		if parent.kind == .alternation || (parent.kind == .quantifier && parent.max == 1) {
			if x.remove_rejecting_branches(mut parent, set, edge, direction) {
				x.changed = true
			}
		}
	}
}

fn (mut x TransformContext) apply_single_character_assertion(mut node Node, ahead bool) {
	direction := direction_of(ahead)
	for n := 1; n < node.elements.len; n++ {
		assertion_at := place(direction, n - 1, node.elements.len)
		assertion := node.elements[assertion_at]
		if assertion.kind != .assertion || assertion.ahead != ahead || !assertion.is_single_character() {
			continue
		}
		quantifier_at := place(direction, n, node.elements.len)
		mut quantifier := node.elements[quantifier_at]
		if quantifier.kind != .quantifier || quantifier.min != 0 || quantifier.max <= 0
			|| !quantifier.alternatives.all(it.always_consumes_characters()) {
			continue
		}
		x.changed = true
		quantifier.min++
		mut alternatives := [
			new_concatenation(oriented(direction, [assertion.clone_tree(), quantifier])),
			new_concatenation([assertion]),
		]
		if quantifier.lazy {
			alternatives = alternatives.reverse()
		}
		node.elements[assertion_at] = new_alternation(alternatives)
		node.elements = splice(node.elements, quantifier_at, 1)
	}
}

// optional_into_alternation is optionalQuantifierIntoAlternation.
fn optional_into_alternation(quant &Node) &Node {
	mut alternatives := quant.alternatives.clone()
	if quant.lazy {
		alternatives.insert(0, new_concatenation([]))
	} else {
		alternatives << new_concatenation([])
	}
	return new_alternation(alternatives)
}

// edge_assertion is the getAssertion of moveCharacterIntoAlternation: the assertion that an
// alternative ends with, if a character follows in it.
fn (a &Node) edge_assertion(ahead bool) ?&Node {
	if a.elements.len == 0 {
		return none
	}
	direction := direction_of(ahead)
	assertion := a.elements[place(direction, a.elements.len - 1, a.elements.len)]
	if assertion.kind != .assertion || assertion.ahead != ahead || assertion.alternatives.len != 1 {
		return none
	}
	elements := assertion.alternatives[0].elements
	if elements.len == 0 || elements[place(direction, 0, elements.len)].convertible_set() == none {
		return none
	}
	return assertion
}

fn (mut x TransformContext) move_character_into_alternation(mut node Node, ahead bool) {
	direction := direction_of(ahead)
	for n := 1; n < node.elements.len; n++ {
		at := place(direction, n, node.elements.len)
		mut convertible := node.elements[at]
		set := convertible.convertible_set() or { continue }
		alternation_at := place(direction, n - 1, node.elements.len)
		mut alternation := node.elements[alternation_at]
		if alternation.kind == .quantifier && alternation.min == 0 && alternation.max == 1
			&& alternation.alternatives.any(it.edge_assertion(ahead) != none) {
			alternation = optional_into_alternation(alternation)
			x.changed = true
			node.elements[alternation_at] = alternation
		} else if alternation.kind != .alternation {
			continue
		}
		mut kept := []&Node{cap: alternation.alternatives.len}
		mut appended := []&CharSet{cap: alternation.alternatives.len}
		mut append := false
		for alternative in alternation.alternatives {
			mut a := unsafe { alternative }
			mut own := unsafe { set }
			if assertion := a.edge_assertion(ahead) {
				inner := assertion.alternatives[0].elements
				single := assertion.is_single_character()
				mut needed := true
				// getFirstAssertedCharacter: nothing for a negated assertion of several characters
				if !assertion.negate || single {
					first := inner[place(direction, 0, inner.len)].convertible_set() or { continue }
					asserted := if assertion.negate { first.negate() } else { first }
					if asserted.is_disjoint_with(set) {
						x.changed = true
						continue
					}
					if single {
						x.changed = true
						a.elements = splice(a.elements, index_of(a.elements, assertion), 1)
						if set.is_subset_of(asserted) {
							needed = false
						} else {
							own = asserted.intersect(set)
						}
					}
				}
				append = append || needed
			}
			kept << a
			appended << own
		}
		alternation.alternatives = kept
		if append {
			x.changed = true
			for i, alternative in kept {
				mut a := unsafe { alternative }
				a.elements = push_back(direction, a.elements, new_character_class(appended[i]))
			}
			if convertible.kind == .character_class {
				node.elements = splice(node.elements, at, 1)
			} else {
				convertible.min--
				convertible.max--
			}
		}
	}
}

fn (mut x TransformContext) move_assertion_into_alternation(mut node Node, ahead bool) {
	direction := direction_of(ahead)
	for n := 1; n < node.elements.len; n++ {
		assertion_at := place(direction, n - 1, node.elements.len)
		assertion := node.elements[assertion_at]
		if assertion.kind != .assertion || assertion.ahead != ahead {
			continue
		}
		at := place(direction, n, node.elements.len)
		mut element := node.elements[at]
		mut alternation := element
		if element.kind == .alternation && !element.is_zero_length() {
			node.elements = splice(node.elements, assertion_at, 1)
		} else if element.kind == .quantifier && element.min >= 1
			&& element.always_consumes_characters() && !element.is_single_character() {
			element.min--
			element.max--
			alternation = new_alternation(element.clone_tree().alternatives)
			replaced := splice(node.elements, at, 1, ...oriented(direction, [
				alternation,
				element,
			]))
			node.elements = splice(replaced, index_of(replaced, assertion), 1)
		} else if element.kind == .quantifier && element.min == 0 && element.max == 1
			&& !element.is_single_character() {
			alternation = optional_into_alternation(element)
			node.elements[at] = alternation
			node.elements = splice(node.elements, assertion_at, 1)
		} else {
			continue
		}
		x.changed = true
		mut asserted := unsafe { &CharSet(nil) }
		if single := assertion.single_element(.character_class) {
			asserted = if assertion.negate { single.characters.negate() } else { single.characters }
		} else if !assertion.negate {
			first := first_consumed_of(assertion.alternatives, direction, x.maximum).to_look()
			if !first.edge {
				asserted = first.set
			}
		}
		mut kept := []&Node{cap: alternation.alternatives.len}
		for alternative in alternation.alternatives {
			mut a := unsafe { alternative }
			if asserted != unsafe { nil } {
				first := a.first_consumed(direction, x.maximum)
				if !first.empty {
					if first.set.is_disjoint_with(asserted) {
						continue
					}
					if first.set.is_subset_of(asserted) {
						kept << a
						continue
					}
				}
			}
			a.elements = push_front(direction, a.elements, assertion.clone_tree())
			kept << a
		}
		alternation.alternatives = kept
	}
}

// last_assertion is the getAssertion of the functions for loops: the assertion at the end of the
// alternative that looks at what comes after it.
fn (a &Node) last_assertion(ahead bool, words bool) ?&Node {
	direction := direction_of(ahead)
	for n := a.elements.len - 1; n >= 0; n-- {
		element := a.elements[place(direction, n, a.elements.len)]
		if element.kind == .assertion && element.ahead == ahead && (element.is_single_character()
			|| (words && element.alternatives.len == 1 && element.alternatives[0].elements.len >= 2
				&& element.alternatives[0].elements.all(it.kind == .character_class))) {
			return element
		}
		if !element.is_zero_length() {
			break
		}
	}
	return none
}

fn (mut x TransformContext) move_assertion_outside_loop(mut node Node, ahead bool) {
	direction := direction_of(ahead)
	for i := 0; i < node.elements.len; i++ {
		mut quant := node.elements[i]
		if quant.kind != .quantifier || quant.alternatives.len != 1 || quant.max < 2
			|| !quant.alternatives.all(it.always_consumes_characters()) {
			continue
		}
		mut a := quant.alternatives[0]
		assertion := a.last_assertion(ahead, false) or { continue }
		single := assertion.alternatives[0].elements[0].characters
		asserted := if assertion.negate { single.negate() } else { single }
		first := a.first_consumed(direction, x.maximum)
		trivially_accepting := !first.empty && first.set.is_subset_of(asserted)
		optional := quant.min == 0
		if optional {
			quant.min = 1
		}
		x.changed = true
		a.elements = splice(a.elements, index_of(a.elements, assertion), 1)
		mut replacement := []&Node{}
		if trivially_accepting {
			replacement = oriented(direction, [quant, assertion])
		} else {
			prefix := a.clone_tree().elements
			a.elements = push_front(direction, a.elements, assertion.clone_tree())
			quant.min--
			quant.max--
			if direction == .ltr {
				replacement << prefix
				replacement << quant
				replacement << assertion
			} else {
				replacement << assertion
				replacement << quant
				replacement << prefix
			}
		}
		if optional {
			replacement = [
				new_quantifier(0, 1, quant.lazy, [new_concatenation(replacement)]),
			]
		}
		node.elements = splice(node.elements, i, 1, ...replacement)
	}
}

// WordPrefix is what rewriteLoopAssertion knows of the start of an alternative.
struct WordPrefix {
	sets  []&CharSet
	after LookChar
}

fn (x &TransformContext) word_prefix(a &Node, direction Direction) WordPrefix {
	mut sets := []&CharSet{}
	for n in 0 .. a.elements.len {
		e := a.elements[place(direction, n, a.elements.len)]
		if e.kind != .character_class {
			break
		}
		sets << e.characters
	}
	rest := if direction == .ltr {
		a.elements[sets.len..]
	} else {
		a.elements[..a.elements.len - sets.len]
	}
	return WordPrefix{
		sets:  sets
		after: new_concatenation(rest.clone()).first_consumed(direction, x.maximum).to_look()
	}
}

fn (p &WordPrefix) look_at(index int) LookChar {
	if index < p.sets.len {
		return LookChar{
			set:   p.sets[index]
			exact: true
		}
	}
	return p.after
}

fn (a &WordPrefix) is_disjoint_with(b &WordPrefix) bool {
	len := math.min(a.sets.len, b.sets.len)
	for i in 0 .. len {
		if a.sets[i].is_disjoint_with(b.sets[i]) {
			return true
		}
	}
	x, y := a.look_at(len), b.look_at(len)
	return !(x.edge && y.edge) && x.set.is_disjoint_with(y.set)
}

fn (x &TransformContext) can_reorder(a &Node, others []&Node) bool {
	range := a.length_range() or { LengthRange{-1, -2} }
	for other in others {
		if range.min == range.max {
			if other_range := other.length_range() {
				if other_range.min == other_range.max && range.min == other_range.min {
					continue
				}
			}
		}
		for direction in [Direction.ltr, .rtl] {
			if !x.word_prefix(a, direction).is_disjoint_with(x.word_prefix(other, direction)) {
				return false
			}
		}
	}
	return true
}

// alternatives_to_element is alternativesToElement and concatToElement.
fn alternatives_to_element(alternatives []&Node) &Node {
	if alternatives.len == 1 && alternatives[0].elements.len == 1 {
		return alternatives[0].elements[0]
	}
	return new_alternation(alternatives)
}

fn (mut x TransformContext) rewrite_loop_assertion(mut node Node, ahead bool) {
	direction := direction_of(ahead)
	for i := 0; i < node.elements.len; i++ {
		mut quant := node.elements[i]
		if quant.kind != .quantifier || quant.alternatives.len < 2 || !math.is_inf(quant.max, 1)
			|| !quant.alternatives.all(it.always_consumes_characters()) {
			continue
		}
		if quant.max_depth() > 20 || quant.count_nodes() > 100 {
			continue
		}
		last := quant.alternatives.len - 1
		mut chosen := 0
		mut is_first := true
		mut assertion := unsafe { &Node(nil) }
		if found := quant.alternatives[0].last_assertion(ahead, true) {
			assertion = found
		} else if found := quant.alternatives[last].last_assertion(ahead, true) {
			assertion = found
			chosen = last
			is_first = false
		} else {
			for j in 1 .. last {
				a := quant.alternatives[j]
				found := a.last_assertion(ahead, true) or { continue }
				if x.can_reorder(a, quant.alternatives[..j]) {
					is_first = true
				} else if x.can_reorder(a, quant.alternatives[j + 1..]) {
					is_first = false
				} else {
					continue
				}
				assertion = found
				chosen = j
				break
			}
		}
		if assertion == unsafe { nil } {
			continue
		}
		x.changed = true
		mut replacement := []&Node{}
		if quant.min > 0 {
			mut unrolled := quant.clone_tree()
			unrolled.max = unrolled.min
			unrolled.lazy = false
			replacement << unrolled
			quant.min = 0
		}
		mut b := quant.alternatives[chosen]
		others := splice(quant.alternatives, chosen, 1)
		b.elements = splice(b.elements, index_of(b.elements, assertion), 1)
		// A is the assertion and the other alternatives, B is the assertion and `b`:
		// (?:b B* A|others)* (?:b B* assertion)?
		big_a := new_concatenation(oriented(direction, [assertion.clone_tree(),
			alternatives_to_element(others.map(it.clone_tree()))]))
		mut big_b := b.clone_tree()
		big_b.elements = push_front(direction, big_b.elements, assertion.clone_tree())
		star := new_quantifier(0, math.inf(1), quant.lazy, [big_b.clone_tree()])
		inner := new_concatenation(oriented(direction, [
			alternatives_to_element([b]).clone_tree(),
			star.clone_tree(),
			alternatives_to_element([big_a]),
		]))
		prefix := new_quantifier(0, math.inf(1), quant.lazy, if is_first {
			splice(others, 0, 0, inner)
		} else {
			splice(others, others.len, 0, inner)
		})
		suffix := new_quantifier(0, 1, quant.lazy, [
			new_concatenation(oriented(direction, [alternatives_to_element([b]), star, assertion])),
		])
		replacement << prefix
		replacement << suffix
		node.elements = splice(node.elements, i, 1, ...oriented(direction, replacement))
	}
}
