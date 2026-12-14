module regexp_ast

import refa

// PrefixOptions are the options of getLongestPrefix.
@[params]
pub struct PrefixOptions {
pub:
	include_after bool
	only_inside   bool
	loose_groups  bool
}

struct Prefix {
	chars    []&refa.CharSet
	complete bool
}

// longest_prefix is getLongestPrefix: the sets of characters that the alternative starts with.
pub fn (mut a Analysis) longest_prefix(alternative int, direction Direction, options PrefixOptions) []&refa.CharSet {
	key := '${alternative} ${int(direction)}${int(options.include_after)}${int(options.only_inside)}${int(options.loose_groups)}'
	if known := a.prefixes[key] {
		return known
	}
	result := a.longest_prefix_uncached(alternative, direction, options)
	a.prefixes[key] = result
	return result
}

fn (mut a Analysis) longest_prefix_uncached(alternative int, direction Direction, options PrefixOptions) []&refa.CharSet {
	prefix := a.alternative_prefix(alternative, direction, options, alternative)
	for i, c in prefix.chars {
		if c.is_empty() {
			return prefix.chars[..i].clone()
		}
	}
	if prefix.complete && options.include_after && !options.only_inside {
		mut chars := prefix.chars.clone()
		chars << a.first_char_after_alternative(alternative, direction).char
		return chars
	}
	return prefix.chars
}

fn (mut a Analysis) alternative_prefix(alternative int, direction Direction, options PrefixOptions, root int) Prefix {
	elements := a.node(alternative).elements
	mut chars := []&refa.CharSet{}
	for i in 0 .. elements.len {
		inner := a.element_prefix(elements[if direction == .ltr { i } else { elements.len - 1 - i }],
			direction, options, root)
		chars << inner.chars
		if !inner.complete {
			return Prefix{
				chars: chars
			}
		}
	}
	return Prefix{chars, true}
}

fn (mut a Analysis) element_prefix(element int, direction Direction, options PrefixOptions, root int) Prefix {
	n := a.node(element)
	match n.kind {
		.assertion {
			return Prefix{
				complete: true
			}
		}
		.capturing_group, .group {
			mut prefixes := []Prefix{}
			for alternative in n.alternatives {
				prefixes << a.alternative_prefix(alternative, direction, options, root)
			}
			return a.alternation_prefix(element, prefixes, direction, options, root)
		}
		.quantifier {
			return a.quantifier_prefix(element, direction, options, root)
		}
		.backreference {
			if a.is_empty_backreference(element) {
				return Prefix{
					complete: true
				}
			}
			if a.is_strict_backreference(element) {
				return a.element_prefix(n.resolved[0], direction, PrefixOptions{
					...options
					include_after: false
				}, root)
			}
			return a.look_ahead_prefix(element, direction, options, root)
		}
		else {
			set := a.to_unicode_set(element)
			if set.accept.is_empty() {
				return Prefix{[set.chars], true}
			}
			mut prefixes := []Prefix{}
			if !set.chars.is_empty() {
				prefixes << Prefix{[set.chars], true}
			}
			// The library gives the words from the first to the last character in both directions.
			for word in set.accept.word_sets() {
				prefixes << Prefix{word, true}
			}
			return a.alternation_prefix(element, prefixes, direction, options, root)
		}
	}
}

fn (mut a Analysis) look_ahead_prefix(element int, direction Direction, options PrefixOptions, root int) Prefix {
	if !a.may_look_ahead(element, options, direction, root) {
		return Prefix{}
	}
	return Prefix{
		chars: [a.first_consumed_char_plus_after(element, direction).to_look().char]
	}
}

fn (mut a Analysis) alternation_prefix(element int, alternatives []Prefix, direction Direction, options PrefixOptions, root int) Prefix {
	if alternatives.len == 1 {
		return alternatives[0]
	}
	mut chars := []&refa.CharSet{}
	mut complete := true
	mut different := 0
	for i := 0; complete; i++ {
		mut sets := []&refa.CharSet{}
		mut end := false
		for prefix in alternatives {
			if i >= prefix.chars.len {
				end = true
				continue
			}
			sets << prefix.chars[i]
			if i == prefix.chars.len - 1 && !prefix.complete && options.include_after {
				complete = false
			}
		}
		if sets.len == 0 {
			break
		}
		if end {
			complete = false
			if !a.may_look_ahead_after(element, options, direction, root) {
				break
			}
			sets << a.first_char_after(element, direction).char
		} else if !options.loose_groups {
			if complete && sets.any(!it.equals(sets[0])) {
				different++
			}
			if different >= 2 {
				complete = false
				if !options.include_after {
					break
				}
			}
		}
		chars << sets[0].union_all(sets[1..])
	}
	return Prefix{chars, complete}
}

fn (mut a Analysis) quantifier_prefix(element int, direction Direction, options PrefixOptions, root int) Prefix {
	if a.is_zero_length(element) {
		return Prefix{
			complete: true
		}
	}
	if a.is_length_range_min_zero(element) {
		return a.look_ahead_prefix(element, direction, options, root)
	}
	n := a.node(element)
	inner := a.element_prefix(n.element, direction, options, root)
	if !inner.complete || inner.chars.len == 0 {
		return inner
	}
	mut chars := []&refa.CharSet{}
	for i := 0; i < n.min; i++ {
		chars << inner.chars
		if chars.len > 1000 {
			return Prefix{
				chars: chars
			}
		}
	}
	if n.min == n.max {
		return Prefix{chars, true}
	}
	if a.may_look_ahead_after(element, options, direction, root) {
		chars << a.first_char_after(element, direction).char.union_with(inner.chars[0])
	}
	return Prefix{
		chars: chars
	}
}

fn (mut a Analysis) first_consumed_char_plus_after(element int, direction Direction) FirstConsumedChar {
	consumed := a.first_consumed_char(element, direction)
	if !consumed.empty {
		return consumed
	}
	return a.concat_consumed(consumed, a.first_consumed_char_after(element, direction))
}

fn (mut a Analysis) first_char_after_alternative(alternative int, direction Direction) FirstLookChar {
	elements := a.node(alternative).elements
	for i in 0 .. elements.len {
		element := elements[if direction == .ltr { elements.len - 1 - i } else { i }]
		if !a.is_zero_length(element) {
			return a.first_char_after(element, direction)
		}
	}
	return a.first_consumed_char_plus_after(alternative, direction).to_look()
}

fn (a &Analysis) may_look_ahead(element int, options PrefixOptions, direction Direction, root int) bool {
	return options.include_after && (!options.only_inside || !a.is_length_range_min_zero(element)
		|| a.is_next_character_inside_after(element, direction, root))
}

fn (a &Analysis) may_look_ahead_after(element int, options PrefixOptions, direction Direction, root int) bool {
	return options.include_after
		&& (!options.only_inside || a.is_next_character_inside_after(element, direction, root))
}

fn (a &Analysis) is_next_character_inside_after(after int, direction Direction, root int) bool {
	mut element := after
	for a.parent(element) >= 0 {
		parent := a.parent(element)
		p := a.node(parent)
		if p.kind == .quantifier {
			element = parent
			continue
		}
		if p.kind != .alternative {
			return false
		}
		index := p.elements.index(element)
		rest := if direction == .ltr { p.elements[index + 1..] } else { p.elements[..index] }
		if rest.any(!a.is_length_range_min_zero(it)) {
			return true
		}
		if parent == root {
			return false
		}
		element = p.parent
	}
	return false
}
