module refa

import math

// The factorOut transformer.

fn (mut x TransformContext) factor_out(mut node Node) {
	if node.alternatives.len < 2 {
		return
	}
	prefix, suffix := common_affixes(node.alternatives)
	if prefix.len > 0 || suffix.len > 0 {
		x.changed = true
		for alternative in node.alternatives {
			mut a := unsafe { alternative }
			a.elements = a.elements[prefix.len..a.elements.len - suffix.len].clone()
		}
		mut elements := prefix.clone()
		elements << new_alternation(node.alternatives)
		elements << suffix
		node.alternatives = [new_concatenation(elements)]
		return
	}
	x.factor_out_character(mut node, .ltr)
	x.factor_out_character(mut node, .rtl)
	x.factor_out_group(mut node, .ltr)
	x.factor_out_group(mut node, .rtl)
	x.factor_out_assertion(mut node, .ltr)
	x.factor_out_assertion(mut node, .rtl)
}

// common_affixes is getPrefixAndSuffix.
fn common_affixes(alternatives []&Node) ([]&Node, []&Node) {
	mut shortest := unsafe { alternatives[0].elements }
	for a in alternatives {
		if a.elements.len < shortest.len {
			shortest = unsafe { a.elements }
		}
	}
	mut before := 0
	for before < shortest.len && alternatives.all(shortest[before].structurally_equal(it.elements[before])) {
		before++
	}
	mut after := 0
	for after < shortest.len - before {
		e := shortest[shortest.len - 1 - after]
		if !alternatives.all(e.structurally_equal(it.elements[it.elements.len - 1 - after])) {
			break
		}
		after++
	}
	return shortest[..before].clone(), shortest[shortest.len - after..].clone()
}

// CharPrefix is the quantified character that a concatenation starts with.
struct CharPrefix {
	set      &CharSet
	constant f64
	star     bool
}

fn char_prefix(concat &Node, direction Direction) ?CharPrefix {
	if concat.elements.len == 0 {
		return none
	}
	first := concat.elements[place(direction, 0, concat.elements.len)]
	if first.kind == .character_class {
		return CharPrefix{
			set:      first.characters
			constant: 1
		}
	}
	if first.kind == .quantifier {
		single := first.single_element(.character_class)?
		return CharPrefix{
			set:      single.characters
			constant: first.min
			star:     math.is_inf(first.max, 1)
		}
	}
	return none
}

fn common_char_prefix(alternatives []&Node, direction Direction) ?CharPrefix {
	if alternatives.len == 0 {
		return none
	}
	mut all := char_prefix(alternatives[0], direction)?
	for a in alternatives[1..] {
		other := char_prefix(a, direction)?
		if !all.set.equals(other.set) {
			return none
		}
		all = CharPrefix{
			set:      all.set
			constant: math.min(all.constant, other.constant)
			star:     all.star && other.star
		}
		if !all.star && all.constant <= 0 {
			return none
		}
	}
	return all
}

fn (mut x TransformContext) factor_out_character(mut node Node, direction Direction) {
	prefix := common_char_prefix(node.alternatives, direction) or { return }
	if prefix.constant <= 0 && !prefix.star {
		return
	}
	// subtractCharPrefix
	for alternative in node.alternatives {
		mut a := unsafe { alternative }
		at := place(direction, 0, a.elements.len)
		mut first := a.elements[at]
		if first.kind == .character_class {
			a.elements = splice(a.elements, at, 1)
		} else if first.kind == .quantifier {
			first.min -= prefix.constant
			if prefix.star {
				first.max = first.min
			} else {
				first.max -= prefix.constant
			}
			if first.max == 0 {
				a.elements = splice(a.elements, at, 1)
			} else if first.min == 1 && first.max == 1 {
				a.elements[at] = first.alternatives[0].elements[0]
			}
		}
	}
	mut character := new_character_class(prefix.set)
	if prefix.star || prefix.constant != 1 {
		character = new_quantifier(prefix.constant, if prefix.star {
			math.inf(1)
		} else {
			prefix.constant
		}, false, [new_concatenation([character])])
	}
	rest := new_alternation(node.alternatives)
	node.alternatives = [new_concatenation(oriented(direction, [character, rest]))]
	x.changed = true
}

fn (mut x TransformContext) factor_out_assertion(mut node Node, direction Direction) {
	if node.alternatives.len < 2 {
		return
	}
	for i := 0; i < node.alternatives.len; i++ {
		elements := node.alternatives[i].elements
		if elements.len == 0 {
			continue
		}
		assertion := elements[place(direction, 0, elements.len)]
		if assertion.kind != .assertion {
			continue
		}
		mut end := i + 1
		for end < node.alternatives.len {
			others := node.alternatives[end].elements
			if others.len == 0
				|| !assertion.structurally_equal(others[place(direction, 0, others.len)]) {
				break
			}
			end++
		}
		if end == i + 1 {
			continue
		}
		x.changed = true
		old := node.alternatives[i..end].clone()
		for alternative in old {
			mut a := unsafe { alternative }
			a.elements = splice(a.elements, place(direction, 0, a.elements.len), 1)
		}
		node.alternatives = splice(node.alternatives, i, old.len, new_concatenation(oriented(direction,
			[assertion, new_alternation(old)])))
	}
}

fn (mut x TransformContext) factor_out_group(mut node Node, direction Direction) {
	if node.alternatives.len < 3 {
		return
	}
	for i := 0; i < node.alternatives.len; i++ {
		mut a := node.alternatives[i]
		if a.elements.len < 2 {
			continue
		}
		candidate := a.elements[place(direction, 0, a.elements.len)]
		if candidate.kind != .alternation || candidate.alternatives.len < 2
			|| node.alternatives.len < candidate.alternatives.len + 1 {
			continue
		}
		mut matched := []&Node{}
		for alternative in candidate.alternatives {
			mut found := false
			for other in node.alternatives {
				if alternative.structurally_equal(other) {
					if index_of(matched, other) < 0 {
						matched << other
					}
					found = true
					break
				}
			}
			if !found {
				break
			}
		}
		if matched.len != candidate.alternatives.len {
			continue
		}
		x.changed = true
		node.alternatives = node.alternatives.filter(index_of(matched, it) < 0)
		rest := a.elements.filter(!it.is(candidate))
		a.elements = oriented(direction, [candidate, new_quantifier(0, 1, false, [
			new_concatenation(rest),
		])])
	}
}
