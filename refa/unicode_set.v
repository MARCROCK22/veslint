module refa

import regexpp

// StringSet is a set of strings (words of characters), sorted by length and then by character.
// With the `i` flag the words have the first character of each class of characters that are the
// same, and `folding` tells the sets of both kinds apart.
@[heap]
pub struct StringSet {
	folding &CaseFolding = unsafe { nil }
pub:
	words [][]int
}

// stable_sort is Array#sort: equal elements keep their order.
fn stable_sort[T](mut items []T, compare fn (T, T) int) {
	if items.len < 2 {
		return
	}
	mut from := items.clone()
	mut to := items.clone()
	mut width := 1
	for width < from.len {
		for start := 0; start < from.len; start += 2 * width {
			middle := if start + width < from.len { start + width } else { from.len }
			end := if start + 2 * width < from.len { start + 2 * width } else { from.len }
			mut i := start
			mut j := middle
			for k in start .. end {
				if i < middle && (j >= end || compare(from[i], from[j]) <= 0) {
					to[k] = from[i]
					i++
				} else {
					to[k] = from[j]
					j++
				}
			}
		}
		from, to = to, from
		width *= 2
	}
	for i, item in from {
		items[i] = item
	}
}

fn compare_words(a []int, b []int) int {
	if a.len != b.len {
		return a.len - b.len
	}
	for i, c in a {
		if c != b[i] {
			return c - b[i]
		}
	}
	return 0
}

fn (e &CharEnv) string_set(words [][]int) &StringSet {
	return normalized_strings(words.map(it.map(e.canonicalize(it))), e.folding)
}

fn normalized_strings(words [][]int, folding &CaseFolding) &StringSet {
	mut sorted := words.clone()
	stable_sort(mut sorted, compare_words)
	mut items := [][]int{cap: sorted.len}
	for w in sorted {
		if items.len == 0 || compare_words(items[items.len - 1], w) != 0 {
			items << w
		}
	}
	return &StringSet{
		folding: folding
		words:   items
	}
}

pub fn (s &StringSet) is_empty() bool {
	return s.words.len == 0
}

pub fn (s &StringSet) has_empty_word() bool {
	return s.words.len > 0 && s.words[0].len == 0
}

fn (s &StringSet) index_of(word []int) int {
	mut low := 0
	mut high := s.words.len
	for low < high {
		m := low + ((high - low) >> 1)
		diff := compare_words(word, s.words[m])
		if diff == 0 {
			return m
		}
		if diff < 0 {
			high = m
		} else {
			low = m + 1
		}
	}
	return -1
}

// same_folding tells if both sets are made with the same case folding.
fn (s &StringSet) same_folding(other &StringSet) bool {
	return voidptr(s.folding) == voidptr(other.folding)
}

// FoldedCount compares the words of a set without the `i` flag with those of one with it: how many
// of `plain` are words of `folded`, and how many words `folded` has when each variation counts.
struct FoldedCount {
	inside     int
	variations f64
}

fn folded_count(plain &StringSet, folded &StringSet) FoldedCount {
	mut inside := 0
	for w in plain.words {
		canonical := w.map(fn [folded] (c int) int {
			class := folded.folding.classes[c] or { return c }
			return class[0]
		})
		if folded.index_of(canonical) >= 0 {
			inside++
		}
	}
	mut variations := 0.0
	for w in folded.words {
		mut product := 1.0
		for c in w {
			if class := folded.folding.classes[c] {
				product *= class.len
			}
		}
		variations += product
	}
	return FoldedCount{inside, variations}
}

// The words of sets with different case foldings are compared as the strings they match (what refa
// does with tries).
pub fn (s &StringSet) equals(other &StringSet) bool {
	if s.is_empty() || other.is_empty() {
		return s.is_empty() == other.is_empty()
	}
	if !s.same_folding(other) {
		plain, folded := if isnil(s.folding) { s, other } else { other, s }
		count := folded_count(plain, folded)
		return count.inside == plain.words.len && count.variations == f64(plain.words.len)
	}
	return s.words == other.words
}

pub fn (s &StringSet) union_with(other &StringSet) &StringSet {
	if s.is_empty() {
		return other
	}
	if other.is_empty() {
		return s
	}
	mut words := s.words.clone()
	words << other.words
	return normalized_strings(words, s.folding)
}

fn (s &StringSet) filter(keep fn (word []int) bool) &StringSet {
	mut words := [][]int{}
	for w in s.words {
		if keep(w) {
			words << w
		}
	}
	return &StringSet{
		folding: s.folding
		words:   words
	}
}

pub fn (s &StringSet) intersect(other &StringSet) &StringSet {
	return s.filter(fn [other] (w []int) bool {
		return other.index_of(w) >= 0
	})
}

pub fn (s &StringSet) without(other &StringSet) &StringSet {
	return s.filter(fn [other] (w []int) bool {
		return other.index_of(w) < 0
	})
}

pub fn (s &StringSet) is_superset_of(other &StringSet) bool {
	if other.is_empty() {
		return true
	}
	if s.is_empty() {
		return false
	}
	if !s.same_folding(other) {
		if isnil(s.folding) {
			count := folded_count(s, other)
			return f64(count.inside) == count.variations
		}
		return folded_count(other, s).inside == other.words.len
	}
	return other.words.all(s.index_of(it) >= 0)
}

pub fn (s &StringSet) is_disjoint_with(other &StringSet) bool {
	if s.is_empty() || other.is_empty() {
		return true
	}
	if !s.same_folding(other) {
		plain, folded := if isnil(s.folding) { s, other } else { other, s }
		return folded_count(plain, folded).inside == 0
	}
	return !s.words.any(other.index_of(it) >= 0)
}

// word_sets are the words with the set of characters that each character stands for.
pub fn (s &StringSet) word_sets() [][]&CharSet {
	return s.words.map(it.map(s.char_to_set(it)))
}

fn (s &StringSet) char_to_set(c int) &CharSet {
	if !isnil(s.folding) {
		if class := s.folding.classes[c] {
			return set_of_chars(max_unicode, class)
		}
	}
	return set_of_range(max_unicode, CharRange{c, c})
}

// LengthRange is the length of the shortest and of the longest string.
pub struct LengthRange {
pub:
	min f64
	max f64
}

// UnicodeSet are the characters and the strings that an element of a pattern matches.
@[heap]
pub struct UnicodeSet {
pub:
	chars  &CharSet
	accept &StringSet
}

pub fn unicode_set_of(chars &CharSet) &UnicodeSet {
	return &UnicodeSet{
		chars:  chars
		accept: &StringSet{}
	}
}

// unicode_set_from moves the strings of one character to the characters.
fn unicode_set_from(chars &CharSet, accept &StringSet) &UnicodeSet {
	if !accept.words.any(it.len == 1) {
		return &UnicodeSet{
			chars:  chars
			accept: accept
		}
	}
	mut all := unsafe { chars }
	for w in accept.words {
		if w.len == 1 {
			all = all.union_with(accept.char_to_set(w[0]))
		}
	}
	return &UnicodeSet{
		chars:  all
		accept: accept.filter(fn (w []int) bool {
			return w.len != 1
		})
	}
}

pub fn (s &UnicodeSet) is_empty() bool {
	return s.chars.is_empty() && s.accept.is_empty()
}

pub fn (s &UnicodeSet) has_empty_word() bool {
	return s.accept.has_empty_word()
}

pub fn (s &UnicodeSet) equals(other &UnicodeSet) bool {
	return s.chars.equals(other.chars) && s.accept.equals(other.accept)
}

pub fn (s &UnicodeSet) union_with(other &UnicodeSet) &UnicodeSet {
	return &UnicodeSet{
		chars:  s.chars.union_with(other.chars)
		accept: s.accept.union_with(other.accept)
	}
}

pub fn (s &UnicodeSet) union_all(others []&UnicodeSet) &UnicodeSet {
	mut accept := unsafe { s.accept }
	for o in others {
		accept = accept.union_with(o.accept)
	}
	return &UnicodeSet{
		chars:  s.chars.union_all(others.map(it.chars))
		accept: accept
	}
}

pub fn (s &UnicodeSet) intersect(other &UnicodeSet) &UnicodeSet {
	return &UnicodeSet{
		chars:  s.chars.intersect(other.chars)
		accept: s.accept.intersect(other.accept)
	}
}

pub fn (s &UnicodeSet) without(other &UnicodeSet) &UnicodeSet {
	return &UnicodeSet{
		chars:  s.chars.without(other.chars)
		accept: s.accept.without(other.accept)
	}
}

pub fn (s &UnicodeSet) is_superset_of(other &UnicodeSet) bool {
	return s.chars.is_superset_of(other.chars) && s.accept.is_superset_of(other.accept)
}

pub fn (s &UnicodeSet) is_subset_of(other &UnicodeSet) bool {
	return other.is_superset_of(s)
}

pub fn (s &UnicodeSet) is_disjoint_with(other &UnicodeSet) bool {
	return s.chars.is_disjoint_with(other.chars) && s.accept.is_disjoint_with(other.accept)
}

// length_range is none when the set is empty.
pub fn (s &UnicodeSet) length_range() ?LengthRange {
	mut min := 1
	mut max := 1
	if !s.accept.is_empty() {
		first := s.accept.words[0].len
		last := s.accept.words[s.accept.words.len - 1].len
		if s.chars.is_empty() {
			min = first
			max = last
		} else {
			min = if first < 1 { first } else { 1 }
			max = if last > 1 { last } else { 1 }
		}
	} else if s.chars.is_empty() {
		return none
	}
	return LengthRange{min, max}
}

// word_sets are the words of the set, the longest first, with the characters as one word.
pub fn (s &UnicodeSet) word_sets() [][]&CharSet {
	mut out := s.accept.word_sets()
	if !s.chars.is_empty() {
		out << [s.chars]
	}
	stable_sort(mut out, fn (a []&CharSet, b []&CharSet) int {
		if a.len != b.len {
			return b.len - a.len
		}
		for i, set in a {
			diff := set.compare(b[i])
			if diff != 0 {
				return diff
			}
		}
		return 0
	})
	return out
}

// class_item makes the member of createCharSet of a Character, CharacterClassRange or
// CharacterSet node.
fn class_item(ast &regexpp.Ast, node int) ClassItem {
	n := &ast.nodes[node]
	return match n.kind {
		.character {
			ClassItem{
				range: CharRange{n.value, n.value}
			}
		}
		.character_class_range {
			ClassItem{
				range: CharRange{ast.nodes[n.min_char].value, ast.nodes[n.max_char].value}
			}
		}
		else {
			ClassItem{
				escape: node
			}
		}
	}
}

// parse_char_set is parseCharSet, for the elements without strings.
pub fn (e &CharEnv) parse_char_set(ast &regexpp.Ast, node int, flags Flags) !&CharSet {
	n := &ast.nodes[node]
	if n.kind == .character {
		return e.char_to_set(n.value)
	}
	if n.kind != .character_class {
		return e.create_char_set(ast, [class_item(ast, node)], flags)!
	}
	set := e.create_char_set(ast, n.elements.map(class_item(ast, it)), flags)!
	return if n.negate { set.negate() } else { set }
}

// parse_unicode_set is parseUnicodeSet: what a character, a class, or a part of a class matches.
pub fn (e &CharEnv) parse_unicode_set(ast &regexpp.Ast, node int, flags Flags) !&UnicodeSet {
	n := &ast.nodes[node]
	if !flags.unicode_sets {
		if n.kind in [.expression_character_class, .class_intersection, .class_subtraction,
			.class_string_disjunction, .string_alternative]
			|| (n.kind == .character_class && n.unicode_sets)
			|| (n.kind == .character_set && n.strings) {
			return error('Invalid flags. The AST contains elements exclusive to Unicode-sets mode even though the `v` flag is not set.')
		}
		return unicode_set_of(e.parse_char_set(ast, node, flags)!)
	}
	match n.kind {
		.character {
			return unicode_set_of(e.char_to_set(n.value))
		}
		.character_set {
			if n.strings {
				return e.string_property(n.key)!
			}
			return unicode_set_of(e.create_char_set(ast, [class_item(ast, node)], flags)!)
		}
		.character_class {
			if !n.unicode_sets {
				return error('Invalid flags. The AST contains elements exclusive to non-Unicode-sets mode even though the `v` flag is set.')
			}
			return e.negated_set(ast, node, e.parse_class_elements(ast, n.elements, flags)!)!
		}
		.class_intersection {
			return e.parse_unicode_set(ast, n.left, flags)!.intersect(e.parse_unicode_set(ast,
				n.right, flags)!)
		}
		.class_subtraction {
			return e.parse_unicode_set(ast, n.left, flags)!.without(e.parse_unicode_set(ast,
				n.right, flags)!)
		}
		.expression_character_class {
			return e.negated_set(ast, node, e.parse_unicode_set(ast, n.expression, flags)!)!
		}
		.class_string_disjunction {
			mut words := [][]int{}
			mut chars := []ClassItem{}
			for alternative in n.alternatives {
				elements := ast.nodes[alternative].elements
				if elements.len == 1 {
					chars << class_item(ast, elements[0])
				} else {
					words << elements.map(ast.nodes[it].value)
				}
			}
			return unicode_set_from(e.create_char_set(ast, chars, flags)!, e.string_set(words))
		}
		.string_alternative {
			if n.elements.len == 1 {
				return unicode_set_of(e.char_to_set(ast.nodes[n.elements[0]].value))
			}
			return &UnicodeSet{
				chars:  e.empty()
				accept: e.string_set([n.elements.map(ast.nodes[it].value)])
			}
		}
		else {
			return unicode_set_of(e.create_char_set(ast, [class_item(ast, node)], flags)!)
		}
	}
}

fn (e &CharEnv) negated_set(ast &regexpp.Ast, node int, set &UnicodeSet) !&UnicodeSet {
	if !ast.nodes[node].negate {
		return set
	}
	if !set.accept.is_empty() {
		return error('The character class ${ast.raw(node)} cannot be negated because it contains strings.')
	}
	return unicode_set_of(set.chars.negate())
}

fn (e &CharEnv) parse_class_elements(ast &regexpp.Ast, elements []int, flags Flags) !&UnicodeSet {
	if elements.len == 1 {
		return e.parse_unicode_set(ast, elements[0], flags)!
	}
	mut chars := []ClassItem{}
	mut sets := []&UnicodeSet{}
	for el in elements {
		n := &ast.nodes[el]
		if n.kind in [.character, .character_class_range]
			|| (n.kind == .character_set && !n.strings) {
			chars << class_item(ast, el)
		} else {
			sets << e.parse_unicode_set(ast, el, flags)!
		}
	}
	return unicode_set_of(e.create_char_set(ast, chars, flags)!).union_all(sets)
}
