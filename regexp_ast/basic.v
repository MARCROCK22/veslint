// Port of the parts of regexp-ast-analysis 0.7.1 that the rules of eslint-plugin-regexp 3.3.3 and
// scslre reach, on the arena AST of regexpp. A node is its index, -1 is null. Where the library has
// one function for an element and for a list of alternatives, the one of lists has its own name.
// A reference to a name that several groups have (ES2025) makes the library throw; here it can refer
// to any of them.
module regexp_ast

import math
import refa
import regexpp

pub enum Direction {
	ltr
	rtl
}

pub fn (d Direction) invert() Direction {
	return if d == .ltr { .rtl } else { .ltr }
}

// direction_of_assertion is getMatchingDirectionFromAssertionKind.
pub fn direction_of_assertion(kind regexpp.AssertionKind) Direction {
	return if kind in [.end, .lookahead] { .ltr } else { .rtl }
}

// SetCache has the character sets of the nodes, which depend only on the pattern and its flags.
@[heap]
struct SetCache {
mut:
	char_sets    map[int]&refa.CharSet
	unicode_sets map[int]&refa.UnicodeSet
	empty_refs   map[int]bool
	strict_refs  map[int]bool
}

// Analysis is a pattern with its flags, and the caches of the library (its CacheInstance).
@[heap]
pub struct Analysis {
	sets &SetCache
pub:
	ast   &regexpp.Ast
	flags refa.Flags
	env   &refa.CharEnv
mut:
	consumed_ltr    map[int]FirstConsumedChar
	consumed_rtl    map[int]FirstConsumedChar
	prefixes        map[string][]&refa.CharSet
	word_boundaries []int
}

pub fn new_analysis(ast &regexpp.Ast, flags refa.Flags, mut tables refa.Tables) &Analysis {
	return &Analysis{
		ast:   ast
		flags: flags
		env:   tables.env(flags)
		sets:  &SetCache{}
	}
}

// fresh is the same analysis without the caches of the characters that can be consumed first: what
// they have depends on the order of the calls.
pub fn (a &Analysis) fresh() &Analysis {
	return &Analysis{
		ast:   a.ast
		flags: a.flags
		env:   a.env
		sets:  a.sets
	}
}

@[inline]
pub fn (a &Analysis) node(i int) &regexpp.Node {
	return unsafe { &a.ast.nodes[i] }
}

@[inline]
pub fn (a &Analysis) kind(i int) regexpp.NodeKind {
	return a.ast.nodes[i].kind
}

@[inline]
pub fn (a &Analysis) parent(i int) int {
	return a.ast.nodes[i].parent
}

pub fn (a &Analysis) is_lookaround(i int) bool {
	n := a.node(i)
	return n.kind == .assertion && n.assertion_kind in [.lookahead, .lookbehind]
}

// is_character_element tells if the node is one of the elements that match one character or a
// string: Character, CharacterSet, CharacterClass, ExpressionCharacterClass.
pub fn (a &Analysis) is_character_element(i int) bool {
	return a.kind(i) in [.character, .character_set, .character_class, .expression_character_class]
}

// is_part_of_class tells the same of the parts of character classes too (CharacterElement).
fn (a &Analysis) is_class_part(i int) bool {
	return a.is_character_element(i) || a.kind(i) in [.character_class_range, .class_intersection,
		.class_subtraction, .class_string_disjunction, .string_alternative]
}

// to_char_set is toCharSet of one element. The library throws when it does not know the Unicode
// property (one newer than its data): here it has no characters.
pub fn (a &Analysis) to_char_set(node int) &refa.CharSet {
	if set := a.sets.char_sets[node] {
		return set
	}
	set := a.env.parse_char_set(a.ast, node, a.flags) or { a.env.empty() }
	mut sets := unsafe { a.sets }
	sets.char_sets[node] = set
	return set
}

// to_unicode_set is toUnicodeSet of one element.
pub fn (a &Analysis) to_unicode_set(node int) &refa.UnicodeSet {
	if set := a.sets.unicode_sets[node] {
		return set
	}
	set := a.env.parse_unicode_set(a.ast, node, a.flags) or { refa.unicode_set_of(a.env.empty()) }
	mut sets := unsafe { a.sets }
	sets.unicode_sets[node] = set
	return set
}

// to_unicode_set_of is toUnicodeSet of several elements: what any of them matches.
pub fn (a &Analysis) to_unicode_set_of(nodes []int) &refa.UnicodeSet {
	if nodes.len == 1 {
		return a.to_unicode_set(nodes[0])
	}
	return refa.unicode_set_of(a.env.empty()).union_all(nodes.map(a.to_unicode_set(it)))
}

// matches_all_characters is matchesAllCharacters.
pub fn (a &Analysis) matches_all_characters(i int) bool {
	n := a.node(i)
	return match n.kind {
		.character_class_range {
			a.node(n.min_char).value == 0 && a.node(n.max_char).value == a.env.max_character
		}
		.character_set {
			match n.set_kind {
				.property { !n.strings && a.to_char_set(i).is_all() }
				.any { a.flags.dot_all }
				else { false }
			}
		}
		.character_class {
			if n.negate {
				n.elements.all(a.matches_no_characters(it))
			} else if n.elements.len == 0 {
				false
			} else if n.elements.len == 1 {
				a.matches_all_characters(n.elements[0])
			} else {
				a.to_unicode_set(i).chars.is_all()
			}
		}
		.expression_character_class {
			a.matches_all_characters(n.expression)
		}
		.class_intersection {
			a.matches_all_characters(n.left) && a.matches_all_characters(n.right)
		}
		.class_subtraction {
			a.to_unicode_set(i).chars.is_all()
		}
		else {
			false
		}
	}
}

// matches_no_characters is matchesNoCharacters.
pub fn (a &Analysis) matches_no_characters(i int) bool {
	n := a.node(i)
	return match n.kind {
		.character_set {
			n.set_kind == .property && !n.strings && a.to_char_set(i).is_empty()
		}
		.character_class {
			if !n.negate {
				n.elements.all(a.matches_no_characters(it))
			} else if n.elements.len == 0 {
				false
			} else if n.elements.len == 1 {
				a.matches_all_characters(n.elements[0])
			} else {
				a.to_unicode_set(i).is_empty()
			}
		}
		.expression_character_class {
			a.matches_no_characters(n.expression)
		}
		.class_intersection, .class_subtraction {
			a.to_unicode_set(i).is_empty()
		}
		else {
			false
		}
	}
}

// has_strings is hasStrings.
pub fn (a &Analysis) has_strings(i int) bool {
	n := a.node(i)
	return match n.kind {
		.character_set {
			n.set_kind == .property && n.strings
		}
		.character_class {
			!n.negate && n.unicode_sets && n.elements.any(a.has_strings(it))
		}
		.expression_character_class {
			a.has_strings(n.expression)
		}
		.class_intersection, .class_subtraction {
			!a.to_unicode_set(i).accept.is_empty()
		}
		.class_string_disjunction {
			n.alternatives.any(a.has_strings(it))
		}
		.string_alternative {
			n.elements.len != 1
		}
		else {
			false
		}
	}
}

fn (a &Analysis) character_is_empty(i int) bool {
	n := a.node(i)
	return match n.kind {
		.character_class {
			n.unicode_sets && !n.negate && n.elements.len > 0
				&& n.elements.all(a.character_is_empty(it))
		}
		.expression_character_class {
			!n.negate && a.character_is_empty(n.expression)
		}
		.class_intersection, .class_subtraction {
			if range := a.to_unicode_set(i).length_range() {
				range.min == 0 && range.max == 0
			} else {
				false
			}
		}
		.class_string_disjunction {
			n.alternatives.all(a.character_is_empty(it))
		}
		.string_alternative {
			n.elements.len == 0
		}
		else {
			false
		}
	}
}

fn (a &Analysis) character_is_potentially_empty(i int) bool {
	n := a.node(i)
	return match n.kind {
		.character_class {
			n.unicode_sets && !n.negate && n.elements.any(a.character_is_potentially_empty(it))
		}
		.expression_character_class {
			!n.negate && a.character_is_potentially_empty(n.expression)
		}
		.class_intersection {
			a.character_is_potentially_empty(n.left) && a.character_is_potentially_empty(n.right)
		}
		.class_subtraction {
			a.character_is_potentially_empty(n.left) && !a.character_is_potentially_empty(n.right)
		}
		.class_string_disjunction {
			n.alternatives.any(a.character_is_potentially_empty(it))
		}
		.string_alternative {
			n.elements.len == 0
		}
		else {
			false
		}
	}
}

// is_zero_length is isZeroLength of an element or alternative.
pub fn (a &Analysis) is_zero_length(i int) bool {
	n := a.node(i)
	return match n.kind {
		.alternative { n.elements.all(a.is_zero_length(it)) }
		.assertion { true }
		.quantifier { n.max == 0 || a.is_zero_length(n.element) }
		.backreference { a.is_empty_backreference(i) }
		.capturing_group, .group { n.alternatives.all(a.is_zero_length(it)) }
		else { a.character_is_empty(i) }
	}
}

// is_potentially_zero_length is isPotentiallyZeroLength.
pub fn (a &Analysis) is_potentially_zero_length(i int) bool {
	return a.potentially_zero_length(i, i)
}

fn (a &Analysis) potentially_zero_length(i int, root int) bool {
	n := a.node(i)
	return match n.kind {
		.alternative { n.elements.all(a.potentially_zero_length(it, root)) }
		.assertion { true }
		.backreference { a.backreference_is_potentially_empty(i, root) }
		.capturing_group, .group { n.alternatives.any(a.potentially_zero_length(it, root)) }
		.quantifier { n.min == 0 || a.potentially_zero_length(n.element, root) }
		else { a.character_is_potentially_empty(i) }
	}
}

// is_empty is isEmpty: the element does not consume characters, and it asserts nothing.
pub fn (a &Analysis) is_empty(i int) bool {
	n := a.node(i)
	return match n.kind {
		.alternative { n.elements.all(a.is_empty(it)) }
		.assertion { false }
		.backreference { a.is_empty_backreference(i) }
		.capturing_group, .group { n.alternatives.all(a.is_empty(it)) }
		.quantifier { n.max == 0 || a.is_empty(n.element) }
		else { a.character_is_empty(i) }
	}
}

// is_potentially_empty is isPotentiallyEmpty.
pub fn (a &Analysis) is_potentially_empty(i int) bool {
	return a.potentially_empty(i, i)
}

fn (a &Analysis) potentially_empty(i int, root int) bool {
	n := a.node(i)
	return match n.kind {
		.alternative { n.elements.all(a.potentially_empty(it, root)) }
		.assertion { false }
		.backreference { a.backreference_is_potentially_empty(i, root) }
		.capturing_group, .group { n.alternatives.any(a.potentially_empty(it, root)) }
		.quantifier { n.min == 0 || a.potentially_empty(n.element, root) }
		else { a.character_is_potentially_empty(i) }
	}
}

fn (a &Analysis) backreference_is_potentially_empty(back int, root int) bool {
	if a.is_empty_backreference(back) {
		return true
	}
	for group in a.node(back).resolved {
		if a.is_inside(group, root) {
			if !a.is_strict_backreference(back) || a.potentially_zero_length(group, root) {
				return true
			}
		}
	}
	return false
}

// is_inside is hasSomeAncestor with a node: `ancestor` is above the node (it is not the node).
pub fn (a &Analysis) is_inside(node int, ancestor int) bool {
	for p := a.parent(node); p >= 0; p = a.parent(p) {
		if p == ancestor {
			return true
		}
	}
	return false
}

// has_descendant is hasSomeDescendant with a node: the node itself, or one inside it.
pub fn (a &Analysis) has_descendant(node int, descendant int) bool {
	return node == descendant || a.is_inside(descendant, node)
}

// some_descendant is hasSomeDescendant: the node or one inside it, in order, meets the condition.
pub fn (a &Analysis) some_descendant(node int, condition fn (i int) bool) bool {
	if condition(node) {
		return true
	}
	for child in a.descent_children(node) {
		if a.some_descendant(child, condition) {
			return true
		}
	}
	return false
}

// some_descendant_into is the same without going into the nodes `descend` is false for.
pub fn (a &Analysis) some_descendant_into(node int, condition fn (i int) bool, descend fn (i int) bool) bool {
	if condition(node) {
		return true
	}
	if !descend(node) {
		return false
	}
	for child in a.descent_children(node) {
		if a.some_descendant_into(child, condition, descend) {
			return true
		}
	}
	return false
}

fn (a &Analysis) descent_children(i int) []int {
	n := a.node(i)
	return match n.kind {
		.alternative, .character_class, .string_alternative { n.elements }
		.assertion, .capturing_group, .class_string_disjunction, .group, .pattern { n.alternatives }
		.class_intersection, .class_subtraction { [n.left, n.right] }
		.expression_character_class { [n.expression] }
		.character_class_range { [n.min_char, n.max_char] }
		.quantifier { [n.element] }
		.regexp_literal { [n.pattern, n.flags] }
		else { []int{} }
	}
}

// capturing_group_number is getCapturingGroupNumber.
pub fn (a &Analysis) capturing_group_number(group int) int {
	mut found := 0
	for e in a.ast.visit_events() {
		if e.enter && a.kind(e.node) == .capturing_group {
			found++
			if e.node == group {
				break
			}
		}
	}
	return found
}

// matching_direction is getMatchingDirection.
pub fn (a &Analysis) matching_direction(node int) Direction {
	for p := a.parent(node); p >= 0; p = a.parent(p) {
		n := a.node(p)
		if n.kind == .assertion {
			return if n.assertion_kind == .lookahead { .ltr } else { .rtl }
		}
	}
	return .ltr
}

// is_empty_backreference is isEmptyBackreference: the group cannot have matched a character where
// the reference is.
pub fn (a &Analysis) is_empty_backreference(back int) bool {
	if known := a.sets.empty_refs[back] {
		return known
	}
	resolved := a.node(back).resolved
	empty := resolved.all(a.is_empty_reference_to(back, it))
	mut sets := unsafe { a.sets }
	sets.empty_refs[back] = empty
	return empty
}

fn (a &Analysis) is_empty_reference_to(back int, group int) bool {
	closest := a.closest_ancestor(back, group)
	if closest == group || a.kind(closest) != .alternative {
		return true
	}
	return !a.finds_backreference(back, group, false) || a.is_zero_length(group)
}

// is_strict_backreference is isStrictBackreference: the group has always matched where the
// reference is.
pub fn (a &Analysis) is_strict_backreference(back int) bool {
	if known := a.sets.strict_refs[back] {
		return known
	}
	resolved := a.node(back).resolved
	mut strict := false
	if resolved.len == 1 {
		closest := a.closest_ancestor(back, resolved[0])
		strict = closest != resolved[0] && a.kind(closest) == .alternative
			&& a.finds_backreference(back, resolved[0], true)
	}
	mut sets := unsafe { a.sets }
	sets.strict_refs[back] = strict
	return strict
}

// finds_backreference follows the paths after the group up to the reference; with `strict`, only
// when the group is in all of them.
fn (a &Analysis) finds_backreference(back int, group int, strict bool) bool {
	mut node := group
	for {
		parent := a.parent(node)
		p := a.node(parent)
		if p.kind == .quantifier {
			if strict && p.min == 0 {
				return false
			}
			node = parent
			continue
		}
		index := p.elements.index(node)
		next := if a.matching_direction(node) == .ltr {
			p.elements[index + 1..]
		} else {
			p.elements[..index]
		}
		if next.any(a.has_descendant(it, back)) {
			return true
		}
		grandparent := p.parent
		g := a.node(grandparent)
		if g.kind == .pattern || (g.kind == .assertion && g.negate) {
			return false
		}
		if strict && g.alternatives.len > 1 {
			return false
		}
		node = grandparent
	}
	return false
}

// contains_capturing_group is containsCapturingGroup.
pub fn (a &Analysis) contains_capturing_group(node int) bool {
	return a.some_descendant(node, fn [a] (i int) bool {
		return a.kind(i) == .capturing_group
	})
}

pub const zero_length_range = refa.LengthRange{0, 0}
pub const one_length_range = refa.LengthRange{1, 1}

// length_range_of is getLengthRange of a list of alternatives (not empty).
pub fn (a &Analysis) length_range_of(alternatives []int) refa.LengthRange {
	mut min := math.inf(1)
	mut max := 0.0
	for alternative in alternatives {
		range := a.length_range(alternative)
		min = math.min(min, range.min)
		max = math.max(max, range.max)
	}
	return refa.LengthRange{min, max}
}

// length_range is getLengthRange: how many characters an element consumes.
pub fn (a &Analysis) length_range(i int) refa.LengthRange {
	n := a.node(i)
	match n.kind {
		.assertion {
			return zero_length_range
		}
		.character_set {
			if n.strings {
				return a.to_unicode_set(i).length_range() or { one_length_range }
			}
			return one_length_range
		}
		.character_class {
			if !n.unicode_sets || n.negate || n.elements.len == 0 {
				return one_length_range
			}
			return a.length_range_of(n.elements)
		}
		.expression_character_class {
			if n.negate {
				return one_length_range
			}
			return a.length_range(n.expression)
		}
		.class_intersection, .class_subtraction {
			return a.to_unicode_set(i).length_range() or { one_length_range }
		}
		.string_alternative {
			return refa.LengthRange{n.elements.len, n.elements.len}
		}
		.quantifier {
			if n.max == 0 {
				return zero_length_range
			}
			range := a.length_range(n.element)
			if range.max == 0 {
				return zero_length_range
			}
			return refa.LengthRange{range.min * n.min, range.max * n.max}
		}
		.alternative {
			mut min := 0.0
			mut max := 0.0
			for e in n.elements {
				range := a.length_range(e)
				min += range.min
				max += range.max
			}
			return refa.LengthRange{min, max}
		}
		.capturing_group, .group, .class_string_disjunction {
			return a.length_range_of(n.alternatives)
		}
		.backreference {
			if a.is_empty_backreference(i) {
				return zero_length_range
			}
			range := a.length_range_of(n.resolved)
			if range.min > 0 && !a.is_strict_backreference(i) {
				return refa.LengthRange{0, range.max}
			}
			return range
		}
		else {
			return one_length_range
		}
	}
}

// is_length_range_min_zero is isLengthRangeMinZero.
pub fn (a &Analysis) is_length_range_min_zero(i int) bool {
	n := a.node(i)
	return match n.kind {
		.assertion {
			true
		}
		.character_class {
			n.unicode_sets && !n.negate && n.elements.len > 0
				&& n.elements.any(a.is_length_range_min_zero(it))
		}
		.expression_character_class {
			!n.negate && a.is_length_range_min_zero(n.expression)
		}
		.class_intersection, .class_subtraction {
			a.to_unicode_set(i).has_empty_word()
		}
		.quantifier {
			n.min == 0 || a.is_length_range_min_zero(n.element)
		}
		.alternative {
			n.elements.all(a.is_length_range_min_zero(it))
		}
		.string_alternative {
			n.elements.len == 0
		}
		.capturing_group, .group, .class_string_disjunction {
			n.alternatives.any(a.is_length_range_min_zero(it))
		}
		.backreference {
			a.is_empty_backreference(i) || !a.is_strict_backreference(i)
				|| a.is_length_range_min_zero(n.resolved[0])
		}
		else {
			false
		}
	}
}

// closest_ancestor is getClosestAncestor: the first node that has both, or is one of them.
pub fn (a &Analysis) closest_ancestor(x int, y int) int {
	mut above := map[int]bool{}
	for p := x; p >= 0; p = a.parent(p) {
		above[p] = true
	}
	for p := y; p >= 0; p = a.parent(p) {
		if above[p] {
			return p
		}
	}
	return -1
}

// effective_maximum_repetition is getEffectiveMaximumRepetition.
pub fn (a &Analysis) effective_maximum_repetition(element int) f64 {
	mut max := 1.0
	for i := a.parent(element); i >= 0; i = a.parent(i) {
		n := a.node(i)
		if n.kind == .quantifier {
			max *= n.max
			if max == 0 {
				return 0
			}
		} else if n.kind == .assertion {
			break
		}
	}
	return max
}

// ConsumedChars are all the characters that an element can consume.
pub struct ConsumedChars {
pub:
	chars &refa.CharSet
	exact bool
}

// consumed_chars is getConsumedChars.
pub fn (a &Analysis) consumed_chars(element int) ConsumedChars {
	mut sets := []&refa.CharSet{}
	exact := a.add_consumed_chars(element, mut sets)
	return ConsumedChars{
		chars: a.env.empty().union_all(sets)
		exact: exact
	}
}

fn (a &Analysis) add_consumed_chars(node int, mut sets []&refa.CharSet) bool {
	match a.kind(node) {
		.character, .character_class, .character_set, .expression_character_class {
			set := a.to_unicode_set(node)
			sets << set.chars
			for word in set.accept.word_sets() {
				sets << word
			}
			return !set.is_empty()
		}
		.backreference {
			if a.is_empty_backreference(node) {
				return true
			}
			mut exact := true
			for group in a.node(node).resolved {
				c := a.consumed_chars(group)
				sets << c.chars
				exact = exact && c.exact && c.chars.size() < 2
			}
			return exact
		}
		.assertion {
			return false
		}
		else {
			mut exact := true
			for child in a.descent_children(node) {
				exact = a.add_consumed_chars(child, mut sets) && exact
			}
			return exact
		}
	}
}
