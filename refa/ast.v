module refa

import math

// The AST of refa. It is mutable, as in refa: the parser and the transformers share and change the
// lists of alternatives and elements in place.

pub enum NodeKind {
	expression
	alternation
	assertion
	quantifier
	concatenation
	character_class
	unknown
}

@[heap]
pub struct Node {
pub:
	kind NodeKind
	// Unknown: the node of the reference or assertion.
	id int = -1
pub mut:
	// CharacterClass: `characters`.
	characters &CharSet = unsafe { nil }
	// Assertion: `kind` (ahead or behind) and `negate`.
	ahead  bool
	negate bool
	// Expression, Alternation, Assertion, Quantifier: `alternatives` (Concatenation nodes).
	alternatives []&Node
	// Concatenation: `elements`.
	elements []&Node
	// Quantifier: `lazy`, `min` and `max` (math.inf(1) is no limit).
	lazy bool
	min  f64
	max  f64
}

pub fn new_expression(alternatives []&Node) &Node {
	return &Node{
		kind:         .expression
		alternatives: alternatives
	}
}

pub fn new_concatenation(elements []&Node) &Node {
	return &Node{
		kind:     .concatenation
		elements: elements
	}
}

pub fn new_alternation(alternatives []&Node) &Node {
	return &Node{
		kind:         .alternation
		alternatives: alternatives
	}
}

pub fn new_character_class(characters &CharSet) &Node {
	return &Node{
		kind:       .character_class
		characters: characters
	}
}

pub fn new_quantifier(min f64, max f64, lazy bool, alternatives []&Node) &Node {
	return &Node{
		kind:         .quantifier
		min:          min
		max:          max
		lazy:         lazy
		alternatives: alternatives
	}
}

pub fn new_assertion(negate bool, ahead bool, alternatives []&Node) &Node {
	return &Node{
		kind:         .assertion
		negate:       negate
		ahead:        ahead
		alternatives: alternatives
	}
}

fn (n &Node) is(other &Node) bool {
	return voidptr(n) == voidptr(other)
}

// clone copies the whole tree.
pub fn (n &Node) clone_tree() &Node {
	return &Node{
		...*n
		alternatives: n.alternatives.map(it.clone_tree())
		elements:     n.elements.map(it.clone_tree())
	}
}

// children are the alternatives or the elements.
fn (n &Node) children() []&Node {
	return if n.kind == .concatenation { n.elements } else { n.alternatives }
}

// some_node tells if the node or one inside it, in order, meets the condition.
pub fn (n &Node) some_node(condition fn (n &Node) bool) bool {
	if condition(n) {
		return true
	}
	for child in n.children() {
		if child.some_node(condition) {
			return true
		}
	}
	return false
}

// is_zero_length is isZeroLength of refa's ast-analysis.
pub fn (n &Node) is_zero_length() bool {
	return match n.kind {
		.alternation, .expression { n.alternatives.all(it.is_zero_length()) }
		.assertion { true }
		.character_class, .unknown { false }
		.concatenation { n.elements.all(it.is_zero_length()) }
		.quantifier { n.max == 0 || n.alternatives.all(it.is_zero_length()) }
	}
}

pub fn (n &Node) is_potentially_zero_length() bool {
	return match n.kind {
		.alternation, .expression { n.alternatives.any(it.is_potentially_zero_length()) }
		.assertion { true }
		.character_class, .unknown { false }
		.concatenation { n.elements.all(it.is_potentially_zero_length()) }
		.quantifier { n.min == 0 || n.alternatives.any(it.is_potentially_zero_length()) }
	}
}

fn all_empty(alternatives []&Node) bool {
	return alternatives.len >= 1 && alternatives.all(it.is_empty())
}

pub fn (n &Node) is_empty() bool {
	return match n.kind {
		.alternation, .expression { all_empty(n.alternatives) }
		.assertion { n.is_trivially_accepting() }
		.character_class, .unknown { false }
		.concatenation { n.elements.all(it.is_empty()) }
		.quantifier { n.max == 0 || all_empty(n.alternatives) }
	}
}

pub fn (n &Node) is_potentially_empty() bool {
	return match n.kind {
		.alternation, .expression { n.alternatives.any(it.is_potentially_empty()) }
		.assertion { n.is_trivially_accepting() }
		.character_class, .unknown { false }
		.concatenation { n.elements.all(it.is_potentially_empty()) }
		.quantifier { n.min == 0 || n.alternatives.any(it.is_potentially_empty()) }
	}
}

pub fn (n &Node) always_consumes_characters() bool {
	return match n.kind {
		.alternation, .expression { n.alternatives.all(it.always_consumes_characters()) }
		.assertion, .unknown { false }
		.character_class { true }
		.concatenation { n.elements.any(it.always_consumes_characters()) }
		.quantifier { n.min > 0 && n.alternatives.all(it.always_consumes_characters()) }
	}
}

// is_trivially_accepting tells if an assertion never rejects.
pub fn (n &Node) is_trivially_accepting() bool {
	if n.negate {
		return n.alternatives.len == 0
	}
	return n.alternatives.any(it.is_potentially_empty())
}

// length_range_of_alternatives is getLengthRange of a list: none when nothing can match.
pub fn length_range_of_alternatives(alternatives []&Node) ?LengthRange {
	mut min := math.inf(1)
	mut max := 0.0
	for a in alternatives {
		if range := a.length_range() {
			min = math.min(min, range.min)
			max = math.max(max, range.max)
		}
	}
	if min > max {
		return none
	}
	return LengthRange{min, max}
}

pub fn (n &Node) length_range() ?LengthRange {
	match n.kind {
		.alternation, .expression {
			return length_range_of_alternatives(n.alternatives)
		}
		.assertion {
			return LengthRange{0, 0}
		}
		.character_class {
			if n.characters.is_empty() {
				return none
			}
			return LengthRange{1, 1}
		}
		.concatenation {
			mut min := 0.0
			mut max := 0.0
			for e in n.elements {
				range := e.length_range()?
				min += range.min
				max += range.max
			}
			return LengthRange{min, max}
		}
		.quantifier {
			if n.max == 0 {
				return LengthRange{0, 0}
			}
			range := length_range_of_alternatives(n.alternatives) or {
				if n.min == 0 {
					return LengthRange{0, 0}
				}
				return none
			}
			if range.max == 0 {
				return LengthRange{0, 0}
			}
			return LengthRange{range.min * n.min, range.max * n.max}
		}
		.unknown {
			return none
		}
	}
}
