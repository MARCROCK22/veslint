module rules

import refa
import regexp_ast
import regexpp

// Whether a piece of a pattern matches all that another one matches (isCoveredNode) and whether two
// pieces are the same (isEqualNodes), ported from utils/regexp-ast/is-covered.ts and is-equals.ts of
// eslint-plugin-regexp 3.3.3.

// rx_normal_max_elements is how many times a quantifier's element is repeated to compare it: with
// more, ESLint's stack overflows.
const rx_normal_max_elements = 10_000

enum RxNormalKind {
	other
	character
	alternative
	disjunctions
	lookaround
	optional
}

// RxNormal is a NormalizedNode.
@[heap]
struct RxNormal {
	kind RxNormalKind
	node int
	// character.
	set &refa.CharSet = unsafe { nil }
	// alternative.
	elements []&RxNormal
	// optional: how many times the element can be repeated.
	max f64
mut:
	// disjunctions and lookaround, made when they are first asked for.
	has_alternatives bool
	alternatives     []&RxNormal
}

// RxCovering has the normalized nodes of a pattern.
struct RxCovering {
	a &regexp_ast.Analysis
mut:
	nodes map[int]&RxNormal
}

// is_covered ports isCoveredNode: `left` matches all that `right` matches. can_omit_right: nothing
// is after them, so what `right` has after what `left` matches does not matter.
fn (mut v RxCovering) is_covered(left int, right int, can_omit_right bool) bool {
	l := v.normalize(left)
	r := v.normalize(right)
	return v.covers(l, r, can_omit_right)
}

fn (mut v RxCovering) normalize(node int) &RxNormal {
	if n := v.nodes[node] {
		return n
	}
	n := v.normalize_uncached(node)
	v.nodes[node] = n
	return n
}

fn (mut v RxCovering) normalize_uncached(node int) &RxNormal {
	n := v.a.node(node)
	match n.kind {
		.alternative {
			mut elements := []&RxNormal{}
			for e in n.elements {
				elements << rx_normal_flat(v.normalize(e))
			}
			return rx_normal_alternative(node, elements)
		}
		.quantifier {
			return v.normalize_quantifier(node)
		}
		.capturing_group, .group, .pattern {
			if n.alternatives.len == 1 {
				return v.normalize(n.alternatives[0])
			}
			return &RxNormal{
				kind: .disjunctions
				node: node
			}
		}
		.assertion {
			return &RxNormal{
				kind: if v.a.is_lookaround(node) { .lookaround } else { .other }
				node: node
			}
		}
		.character_set, .character_class, .character, .character_class_range,
		.expression_character_class, .class_intersection, .class_subtraction,
		.class_string_disjunction, .string_alternative {
			set := v.a.to_unicode_set(node)
			if set.accept.is_empty() {
				return rx_normal_character(set.chars)
			}
			mut alternatives := []&RxNormal{}
			for word in set.word_sets() {
				alternatives << &RxNormal{
					kind:     .alternative
					node:     node
					elements: word.map(rx_normal_character(it))
				}
			}
			return &RxNormal{
				kind:             .disjunctions
				node:             node
				has_alternatives: true
				alternatives:     alternatives
			}
		}
		else {
			return &RxNormal{
				node: node
			}
		}
	}
}

fn rx_normal_character(set &refa.CharSet) &RxNormal {
	return &RxNormal{
		kind: .character
		node: -1
		set:  set
	}
}

fn rx_normal_flat(n &RxNormal) []&RxNormal {
	return if n.kind == .alternative { n.elements } else { [n] }
}

// rx_normal_alternative is the alternative of the elements, or its only element.
fn rx_normal_alternative(node int, elements []&RxNormal) &RxNormal {
	if elements.len == 1 {
		return elements[0]
	}
	return &RxNormal{
		kind:     .alternative
		node:     node
		elements: elements
	}
}

fn (mut v RxCovering) normalize_quantifier(node int) &RxNormal {
	n := v.a.node(node)
	mut elements := []&RxNormal{}
	if n.min > 0 {
		flat := rx_normal_flat(v.normalize(n.element))
		if n.min * f64(flat.len + 1) > rx_normal_max_elements {
			return &RxNormal{
				node: node
			}
		}
		for _ in 0 .. int(n.min) {
			elements << flat
		}
	}
	if n.max - n.min > 0 {
		optional := &RxNormal{
			kind: .optional
			node: node
			max:  n.max - n.min
		}
		if n.min == 0 {
			return optional
		}
		elements << optional
		return &RxNormal{
			kind:     .alternative
			node:     node
			elements: elements
		}
	}
	if n.min == 0 {
		return &RxNormal{
			node: node
		}
	}
	return rx_normal_alternative(node, elements)
}

// alternatives_of are the alternatives of a disjunction or a lookaround, each an .alternative.
fn (mut v RxCovering) alternatives_of(n &RxNormal) []&RxNormal {
	if n.has_alternatives {
		return n.alternatives
	}
	mut alternatives := []&RxNormal{}
	for alternative in v.a.node(n.node).alternatives {
		normal := v.normalize(alternative)
		alternatives << if normal.kind == .alternative {
			normal
		} else {
			&RxNormal{
				kind:     .alternative
				node:     alternative
				elements: [normal]
			}
		}
	}
	mut keep := unsafe { n }
	keep.has_alternatives = true
	keep.alternatives = alternatives
	return alternatives
}

// covers ports isCoveredForNormalizedNode.
fn (mut v RxCovering) covers(left &RxNormal, right &RxNormal, can_omit_right bool) bool {
	if right.kind == .disjunctions {
		for r in v.alternatives_of(right) {
			if !v.covers(left, r, can_omit_right) {
				return false
			}
		}
		return true
	}
	if left.kind == .disjunctions {
		return v.any_covers(v.alternatives_of(left), right, can_omit_right)
	}
	if left.kind in [.alternative, .optional] || right.kind in [.alternative, .optional] {
		return v.covers_list(rx_normal_flat(left), rx_normal_flat(right), can_omit_right)
	}
	if left.kind == .other || right.kind == .other {
		return left.kind == right.kind && rx_is_equal_nodes(v.a, left.node, right.node)
	}
	if left.kind == .lookaround || right.kind == .lookaround {
		if left.kind != right.kind {
			return false
		}
		l := v.a.node(left.node)
		r := v.a.node(right.node)
		if l.assertion_kind == r.assertion_kind && !l.negate && !r.negate {
			alternatives := v.alternatives_of(left)
			for alternative in v.alternatives_of(right) {
				if !v.any_covers(alternatives, alternative, can_omit_right) {
					return false
				}
			}
			return true
		}
		return rx_is_equal_nodes(v.a, left.node, right.node)
	}
	return right.set.is_subset_of(left.set)
}

fn (mut v RxCovering) any_covers(left []&RxNormal, right &RxNormal, can_omit_right bool) bool {
	for l in left {
		if v.covers(l, right, can_omit_right) {
			return true
		}
	}
	return false
}

// rx_normal_without ports decrementMax: the optional element with fewer repetitions, or none.
fn rx_normal_without(n &RxNormal, count f64) []&RxNormal {
	if n.max <= count {
		return []
	}
	return [&RxNormal{
		kind: .optional
		node: n.node
		max:  n.max - count
	}]
}

fn rx_normal_omit_ends(nodes []&RxNormal) []&RxNormal {
	mut end := nodes.len
	for end > 0 && nodes[end - 1].kind == .optional {
		end--
	}
	return nodes[..end]
}

fn rx_normal_join(first []&RxNormal, rest []&RxNormal) []&RxNormal {
	mut out := []&RxNormal{cap: first.len + rest.len}
	out << first
	out << rest
	return out
}

// covers_list ports isCoveredAltNodes.
fn (mut v RxCovering) covers_list(left_nodes []&RxNormal, right_nodes []&RxNormal, can_omit_right bool) bool {
	left := if can_omit_right { rx_normal_omit_ends(left_nodes) } else { left_nodes }
	right := if can_omit_right { rx_normal_omit_ends(right_nodes) } else { right_nodes }
	mut i := 0
	for i < left.len && i < right.len {
		l := left[i]
		r := right[i]
		i++
		if r.kind == .optional {
			r_element := v.normalize(v.a.node(r.node).element)
			if l.kind == .optional {
				l_element := v.normalize(v.a.node(l.node).element)
				if !v.covers(l_element, r_element, can_omit_right) {
					return false
				}
				less_left := rx_normal_without(l, r.max)
				if less_left.len > 0 {
					return v.covers_list(rx_normal_join(less_left, left[i..]), right[i..],
						can_omit_right)
				}
				less_right := rx_normal_without(r, l.max)
				if less_right.len > 0 {
					return v.covers_list(left[i..], rx_normal_join(less_right, right[i..]),
						can_omit_right)
				}
			} else {
				if !v.covers(l, r_element, can_omit_right) {
					return false
				}
				if !v.covers_list(left[i - 1..], right[i..], can_omit_right) {
					return false
				}
				less_right := rx_normal_without(r, 1)
				if less_right.len > 0 {
					return v.covers_list(left[i..], rx_normal_join(less_right, right[i..]),
						can_omit_right)
				}
			}
		} else if l.kind == .optional {
			if v.covers_list(left[i..], right[i - 1..], can_omit_right) {
				return true
			}
			l_element := v.normalize(v.a.node(l.node).element)
			if !v.covers(l_element, r, can_omit_right) {
				return false
			}
			less_left := rx_normal_without(l, 1)
			if less_left.len > 0
				&& v.covers_list(rx_normal_join(less_left, left[i..]), right[i..], can_omit_right) {
				return true
			}
		} else if !v.covers(l, r, can_omit_right) {
			return false
		}
	}
	if !can_omit_right && i < right.len {
		return false
	}
	return i >= left.len
}

// rx_is_equal_char ports isEqualChar.
fn rx_is_equal_char(a &regexp_ast.Analysis, x int, y int) bool {
	m := a.node(x)
	n := a.node(y)
	if m.kind == .character && n.kind == .character {
		if m.value == n.value {
			return true
		}
	} else if m.kind in [.character, .character_set] && n.kind in [.character, .character_set] {
		return m.kind == n.kind && rx_raw(a.ast, x) == rx_raw(a.ast, y)
	} else if m.kind == .character_class_range && n.kind == .character_class_range {
		return a.node(m.min_char).value == a.node(n.min_char).value
			&& a.node(m.max_char).value == a.node(n.max_char).value
	}
	return rx_raw(a.ast, x) == rx_raw(a.ast, y) || a.to_unicode_set(x).equals(a.to_unicode_set(y))
}

fn rx_is_char_set_element(kind regexpp.NodeKind) bool {
	return kind in [.character, .character_class, .character_class_range, .character_set]
}

// rx_is_equal_nodes ports isEqualNodes (without the short circuit, that no rule uses).
fn rx_is_equal_nodes(a &regexp_ast.Analysis, x int, y int) bool {
	m := a.node(x)
	n := a.node(y)
	if rx_is_char_set_element(m.kind) && rx_is_char_set_element(n.kind) {
		return rx_is_equal_char(a, x, y)
	}
	if m.kind != n.kind {
		return false
	}
	raw_x := rx_raw(a.ast, x)
	raw_y := rx_raw(a.ast, y)
	if !raw_x.contains_any('(*+?[\\{|') && !raw_y.contains_any('(*+?[\\{|') {
		return raw_x == raw_y
	}
	match m.kind {
		.alternative, .string_alternative {
			if m.elements.len != n.elements.len {
				return false
			}
			for i, e in m.elements {
				if !rx_is_equal_nodes(a, e, n.elements[i]) {
					return false
				}
			}
			return true
		}
		.assertion {
			if m.assertion_kind != n.assertion_kind {
				return false
			}
			return match m.assertion_kind {
				.start, .end { true }
				.word { m.negate == n.negate }
				else { m.negate == n.negate && rx_is_equal_set(a, m.alternatives, n.alternatives) }
			}
		}
		.backreference {
			return m.ref_is_name == n.ref_is_name && m.ref_name == n.ref_name
				&& m.ref_num == n.ref_num
		}
		.capturing_group {
			return m.has_name == n.has_name && m.name == n.name
				&& rx_is_equal_set(a, m.alternatives, n.alternatives)
		}
		.class_intersection {
			return rx_is_equal_set(a, [m.left, m.right], [n.left, n.right])
		}
		.class_subtraction {
			return rx_is_equal_nodes(a, m.left, n.left) && rx_is_equal_nodes(a, m.right, n.right)
		}
		.expression_character_class {
			return m.negate == n.negate && rx_is_equal_nodes(a, m.expression, n.expression)
		}
		.group, .pattern, .class_string_disjunction {
			return rx_is_equal_set(a, m.alternatives, n.alternatives)
		}
		.quantifier {
			return m.min == n.min && m.max == n.max && m.greedy == n.greedy
				&& rx_is_equal_nodes(a, m.element, n.element)
		}
		else {
			return raw_x == raw_y
		}
	}
}

// rx_is_equal_set ports isEqualSet: the same nodes, in any order.
fn rx_is_equal_set(a &regexp_ast.Analysis, x []int, y []int) bool {
	if x.len != y.len {
		return false
	}
	mut left := y.clone()
	for e in x {
		mut found := -1
		for i, other in left {
			if rx_is_equal_nodes(a, e, other) {
				found = i
				break
			}
		}
		if found < 0 {
			return false
		}
		left.delete(found)
	}
	return true
}
