module regexp_ast

import refa

// determinism_eq_classes is getDeterminismEqClasses: the alternatives in classes, where those of
// different classes cannot match the same text.
pub fn (mut a Analysis) determinism_eq_classes(alternatives []int, direction Direction) [][]int {
	mut prefixes := [][]&refa.CharSet{}
	mut all := []&refa.CharSet{}
	for alternative in alternatives {
		prefix := a.longest_prefix(alternative, direction,
			include_after: true
			loose_groups:  true
		)
		mut end := prefix.len
		for end > 0 && prefix[end - 1].is_all() {
			end--
		}
		prefixes << prefix[..end]
		all << prefix[..end]
	}
	base := refa.new_char_base(all)
	characters := prefixes.map(it.map(base.split(it)))
	mut out := [][]int{}
	for class in subdivide(characters, []int{len: alternatives.len, init: index}, 0) {
		out << class.map(alternatives[it])
	}
	return out
}

fn subdivide(characters [][][]int, class []int, index int) [][]int {
	if class.len < 2 || class.any(index >= characters[it].len) {
		return [class]
	}
	mut out := [][]int{}
	for set in merge_overlapping(class, class.map(characters[it][index])) {
		out << subdivide(characters, set, index + 1)
	}
	return out
}

// merge_overlapping is mergeOverlappingSets: the items in classes, where items with a common
// element are together. The classes are in the order of their first items.
fn merge_overlapping(items []int, elements [][]int) [][]int {
	if items.len < 2 {
		return [items]
	}
	mut class_of := []int{len: items.len, init: index}
	mut seen := map[int]int{}
	for i, list in elements {
		for e in list {
			first := seen[e] or {
				seen[e] = i
				continue
			}
			x, y := class_of[i], class_of[first]
			if x != y {
				low := if x < y { x } else { y }
				for k, c in class_of {
					if c == x || c == y {
						class_of[k] = low
					}
				}
			}
		}
	}
	mut out := [][]int{}
	mut at := map[int]int{}
	for i, c in class_of {
		if c !in at {
			at[c] = out.len
			out << []int{}
		}
		out[at[c]] << items[i]
	}
	return out
}

// can_reorder is canReorder of alternatives of one parent: their order does not change what the
// pattern matches. `directions` are the matching directions to check (both when it is unknown).
pub fn (a &Analysis) can_reorder(alternatives []int, directions []Direction, ignore_capturing_groups bool) bool {
	if alternatives.len < 2 {
		return true
	}
	mut target := map[int]bool{}
	for alternative in alternatives {
		target[alternative] = true
	}
	siblings := a.node(a.parent(alternatives[0])).alternatives
	// As in the library, the slice starts at the number of alternatives at most.
	mut min := target.len
	mut max := 0
	for i, alternative in siblings {
		if target[alternative] {
			min = if i < min { i } else { min }
			max = if i > max { i } else { max }
		}
	}
	slice := siblings[min..max + 1]
	mut inner := unsafe { a }
	for direction in directions {
		if !inner.can_reorder_directional(target, slice, direction, ignore_capturing_groups) {
			return false
		}
	}
	return true
}

fn (mut a Analysis) can_reorder_directional(target map[int]bool, slice []int, direction Direction, ignore_capturing_groups bool) bool {
	classes := a.determinism_eq_classes(slice, direction)
	if !ignore_capturing_groups && !a.can_reorder_capturing_groups(target, slice, classes) {
		return false
	}
	for class in classes {
		if class.len < 2 || class.all(!target[it]) {
			continue
		}
		range := a.length_range_of(class)
		if range.min != range.max && !a.can_reorder_consumed_chars(class, direction) {
			return false
		}
	}
	return true
}

fn (a &Analysis) can_reorder_capturing_groups(target map[int]bool, slice []int, classes [][]int) bool {
	mut targets := 0
	mut others := 0
	for alternative in slice {
		if a.contains_capturing_group(alternative) {
			if target[alternative] {
				targets++
			} else {
				others++
			}
		}
	}
	if targets > 1 || (targets == 1 && others != 0) {
		return false
	}
	if others != 0 {
		return classes.all(!it.any(a.contains_capturing_group(it)) || it.all(!target[it]))
	}
	if targets != 0 {
		return classes.all(it.len < 2 || !it.any(a.contains_capturing_group(it)))
	}
	return true
}

fn (mut a Analysis) can_reorder_consumed_chars(slice []int, direction Direction) bool {
	lists := slice.map(a.node(it).elements)
	left := a.longest_pure_char_prefix(lists, .ltr)
	middle := lists.map(it[left.len..])
	right := a.longest_pure_char_prefix(middle, .rtl)
	mut consumed := a.env.empty()
	for list in middle {
		for element in list[..list.len - right.len] {
			consumed = consumed.union_with(a.consumed_chars(element).chars)
		}
	}
	suffix := if direction == .ltr { right } else { left }
	if suffix.any(it.is_disjoint_with(consumed)) {
		return true
	}
	parent := a.parent(slice[0])
	if a.kind(parent) in [.pattern, .assertion] {
		return false
	}
	return a.first_char_after(parent, direction).char.is_disjoint_with(consumed)
}

fn (a &Analysis) longest_pure_char_prefix(lists [][]int, direction Direction) []&refa.CharSet {
	mut prefix := []&refa.CharSet{}
	for i := 0; true; i++ {
		mut common := unsafe { &refa.CharSet(nil) }
		for elements in lists {
			if i >= elements.len {
				return prefix
			}
			element := elements[if direction == .ltr { i } else { elements.len - 1 - i }]
			if !a.is_character_element(element) {
				return prefix
			}
			set := a.to_unicode_set(element)
			if !set.accept.is_empty() || (!isnil(common) && !common.equals(set.chars)) {
				return prefix
			}
			common = set.chars
		}
		prefix << common
	}
	return prefix
}
