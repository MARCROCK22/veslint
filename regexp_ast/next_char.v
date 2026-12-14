module regexp_ast

import refa

// FirstLookChar is the character that must be next, `edge` when it can be the end of the string.
pub struct FirstLookChar {
pub:
	char  &refa.CharSet
	edge  bool
	exact bool
}

// FirstConsumedChar is the first character that an element consumes; `empty` when it can consume
// none, and then `look` is the character after.
pub struct FirstConsumedChar {
pub:
	char  &refa.CharSet
	empty bool
	exact bool
	look  FirstLookChar
}

// CharUnion is the library's union of exact and inexact sets.
struct CharUnion {
mut:
	exact   &refa.CharSet
	inexact &refa.CharSet
}

fn (mut u CharUnion) add(set &refa.CharSet, exact bool) {
	if exact {
		u.exact = u.exact.union_with(set)
	} else {
		u.inexact = u.inexact.union_with(set)
	}
}

fn (u &CharUnion) char() &refa.CharSet {
	return u.exact.union_with(u.inexact)
}

fn (u &CharUnion) is_exact() bool {
	return u.exact.is_superset_of(u.inexact)
}

fn (a &Analysis) char_union() CharUnion {
	return CharUnion{a.env.empty(), a.env.empty()}
}

fn (a &Analysis) look_all() FirstLookChar {
	return FirstLookChar{
		char:  a.env.all()
		exact: true
		edge:  true
	}
}

// look_to_consumed is FirstLookChars.toConsumed.
fn (a &Analysis) look_to_consumed(look FirstLookChar) FirstConsumedChar {
	return FirstConsumedChar{
		char:  a.env.empty()
		exact: true
		empty: look.edge || !look.char.is_empty()
		look:  look
	}
}

// empty_concat is FirstConsumedChars.emptyConcat.
pub fn (a &Analysis) empty_concat() FirstConsumedChar {
	return FirstConsumedChar{
		char:  a.env.empty()
		exact: true
		empty: true
		look:  a.look_all()
	}
}

// to_look is FirstConsumedChars.toLook.
pub fn (c FirstConsumedChar) to_look() FirstLookChar {
	if !c.empty {
		return FirstLookChar{
			char:  c.char
			exact: c.exact
		}
	}
	exact := if c.exact {
		c.look.exact || c.char.is_superset_of(c.look.char)
	} else {
		c.look.exact && c.look.char.is_superset_of(c.char)
	}
	return FirstLookChar{
		char:  c.char.union_with(c.look.char)
		exact: exact
		edge:  c.look.edge
	}
}

// union_consumed is FirstConsumedChars.union.
pub fn (a &Analysis) union_consumed(chars []FirstConsumedChar) FirstConsumedChar {
	mut all := a.char_union()
	mut look := a.char_union()
	mut edge := false
	mut looks := []FirstLookChar{}
	for c in chars {
		all.add(c.char, c.exact)
		if c.empty {
			looks << c.look
			look.add(c.look.char, c.look.exact)
			edge = edge || c.look.edge
		}
	}
	return FirstConsumedChar{
		char:  all.char()
		exact: all.is_exact()
		empty: looks.len > 0
		look:  if looks.len == 1 {
			looks[0]
		} else {
			FirstLookChar{
				char:  look.char()
				exact: look.is_exact()
				edge:  edge
			}
		}
	}
}

// ConsumedConcat is FirstConsumedChars.concat, one part after the other.
struct ConsumedConcat {
mut:
	all  CharUnion
	look FirstLookChar
	done bool
}

fn (a &Analysis) new_concat() ConsumedConcat {
	return ConsumedConcat{
		all:  a.char_union()
		look: a.look_all()
	}
}

fn (mut c ConsumedConcat) add(item FirstConsumedChar) {
	if c.done {
		return
	}
	set := item.char.intersect(c.look.char)
	c.all.add(set, (item.exact && c.look.exact) || set.is_empty())
	if !item.empty {
		c.done = true
		return
	}
	look := c.look.char.intersect(item.look.char)
	c.look = FirstLookChar{
		char:  look
		exact: (c.look.exact && item.look.exact) || look.is_empty()
		edge:  c.look.edge && item.look.edge
	}
	if !c.look.edge && look.is_empty() {
		c.done = true
	}
}

fn (c &ConsumedConcat) result() FirstConsumedChar {
	return FirstConsumedChar{
		char:  c.all.char()
		exact: c.all.is_exact()
		empty: !c.done
		look:  c.look
	}
}

// concat_consumed is FirstConsumedChars.concat of two.
pub fn (a &Analysis) concat_consumed(first FirstConsumedChar, second FirstConsumedChar) FirstConsumedChar {
	mut c := a.new_concat()
	c.add(first)
	c.add(second)
	return c.result()
}

// make_optional is FirstConsumedChars.makeOptional.
fn (a &Analysis) make_optional(c FirstConsumedChar) FirstConsumedChar {
	return FirstConsumedChar{
		char:  c.char
		exact: c.exact
		empty: true
		look:  a.look_all()
	}
}

// first_consumed_char_of is getFirstConsumedChar of a list of alternatives.
pub fn (mut a Analysis) first_consumed_char_of(alternatives []int, direction Direction) FirstConsumedChar {
	mut chars := []FirstConsumedChar{cap: alternatives.len}
	for alternative in alternatives {
		chars << a.first_consumed_char(alternative, direction)
	}
	return a.union_consumed(chars)
}

// first_consumed_char is getFirstConsumedChar of an element or alternative.
pub fn (mut a Analysis) first_consumed_char(element int, direction Direction) FirstConsumedChar {
	if direction == .ltr {
		if known := a.consumed_ltr[element] {
			return known
		}
	} else if known := a.consumed_rtl[element] {
		return known
	}
	result := a.first_consumed_char_uncached(element, direction)
	if direction == .ltr {
		a.consumed_ltr[element] = result
	} else {
		a.consumed_rtl[element] = result
	}
	return result
}

fn (mut a Analysis) first_consumed_char_uncached(element int, direction Direction) FirstConsumedChar {
	n := a.node(element)
	match n.kind {
		.assertion {
			return a.look_to_consumed(a.assertion_look(element, direction))
		}
		.quantifier {
			if n.max == 0 {
				return a.empty_concat()
			}
			first := a.first_consumed_char(n.element, direction)
			return if n.min == 0 { a.make_optional(first) } else { first }
		}
		.alternative {
			mut c := a.new_concat()
			for i in 0 .. n.elements.len {
				if c.done {
					break
				}
				e := n.elements[if direction == .ltr { i } else { n.elements.len - 1 - i }]
				c.add(a.first_consumed_char(e, direction))
			}
			return c.result()
		}
		.capturing_group, .group {
			return a.first_consumed_char_of(n.alternatives, direction)
		}
		.backreference {
			if a.is_empty_backreference(element) {
				return a.empty_concat()
			}
			first := a.first_consumed_char_of(n.resolved, direction)
			resolved := FirstConsumedChar{
				...first
				exact: first.exact && first.char.size() <= 1
			}
			return if a.is_strict_backreference(element) {
				resolved
			} else {
				a.make_optional(resolved)
			}
		}
		else {
			set := a.to_unicode_set(element)
			if set.accept.is_empty() {
				return FirstConsumedChar{
					char:  set.chars
					exact: true
					look:  a.look_all()
				}
			}
			mut firsts := []&refa.CharSet{}
			for word in set.accept.word_sets() {
				if word.len > 0 {
					firsts << if direction == .ltr { word[0] } else { word.last() }
				}
			}
			consumed := FirstConsumedChar{
				char:  set.chars.union_all(firsts)
				exact: true
				look:  a.look_all()
			}
			return if set.has_empty_word() { a.make_optional(consumed) } else { consumed }
		}
	}
}

// assertion_look is getFirstConsumedCharAssertionImpl, before toConsumed. The library gives a
// result that is not `empty` for an assertion that always rejects: its look has no characters and
// no edge here.
fn (mut a Analysis) assertion_look(element int, direction Direction) FirstLookChar {
	misdirected := FirstLookChar{
		char: a.env.all()
		edge: true
	}
	rejected := FirstLookChar{
		char:  a.env.empty()
		exact: true
	}
	n := a.node(element)
	if n.assertion_kind == .word {
		if element in a.word_boundaries {
			return misdirected
		}
		a.word_boundaries << element
		before := a.first_char_after(element, direction.invert())
		a.word_boundaries.delete_last()
		word := a.env.word
		mut negate := n.negate
		if !before.char.is_disjoint_with(word) {
			if before.edge || !before.char.is_subset_of(word) {
				return misdirected
			}
			negate = !negate
		}
		return FirstLookChar{
			char:  if negate { a.env.non_word } else { word }
			edge:  negate
			exact: true
		}
	}
	if direction_of_assertion(n.assertion_kind) != direction {
		return misdirected
	}
	if n.assertion_kind in [.start, .end] {
		return FirstLookChar{
			char:  if a.flags.multiline { a.env.line_term } else { a.env.empty() }
			edge:  true
			exact: true
		}
	}
	if !n.negate {
		return a.first_consumed_char_of(n.alternatives, direction).to_look()
	}
	if a.some_descendant(element, fn [a, element] (d int) bool {
		return d != element && a.kind(d) == .assertion
	}) {
		return misdirected
	}
	first := a.first_consumed_char_of(n.alternatives, direction)
	if first.empty {
		return rejected
	}
	if !first.exact || a.length_range_of(n.alternatives).max != 1 {
		return misdirected
	}
	return FirstLookChar{
		char:  first.char.negate()
		edge:  true
		exact: true
	}
}

// first_consumed_char_after is getFirstConsumedCharAfter.
pub fn (mut a Analysis) first_consumed_char_after(element int, direction Direction) FirstConsumedChar {
	mut self := unsafe { &Analysis(a) }
	return follow_paths[FirstConsumedChar](self, element, false, a.empty_concat(), FollowOps[FirstConsumedChar]{
		join:             fn [self] (states []FirstConsumedChar, _ Direction) FirstConsumedChar {
			return self.union_consumed(states)
		}
		enter:            fn [mut self] (e int, state FirstConsumedChar, d Direction) FirstConsumedChar {
			return self.concat_consumed(state, self.first_consumed_char(e, d))
		}
		continue_into:    fn (_ int, _ FirstConsumedChar, _ Direction) bool {
			return false
		}
		continue_after:   fn (_ int, state FirstConsumedChar, _ Direction) bool {
			return state.empty
		}
		continue_outside: fn [self] (e int, _ FirstConsumedChar, d Direction) bool {
			return direction_of_assertion(self.node(e).assertion_kind) != d
		}
	}, direction)
}

// first_char_after is getFirstCharAfter.
pub fn (mut a Analysis) first_char_after(element int, direction Direction) FirstLookChar {
	return a.first_consumed_char_after(element, direction).to_look()
}
