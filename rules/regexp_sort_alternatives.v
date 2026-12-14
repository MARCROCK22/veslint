module rules

import math
import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/sort-alternatives` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix: words and numbers whose order does not change what the pattern matches, in order.

const regexp_sort_alternatives_messages = {
	'sort': 'The {{alternatives}} can be sorted without affecting the regex.'
}

// rxsa_allowed are the characters that an alternative can have besides those of `\w`: `+-*/'?` and
// the space.
const rxsa_allowed = [refa.CharRange{0x20, 0x20}, refa.CharRange{0x27, 0x27},
	refa.CharRange{0x2a, 0x2b}, refa.CharRange{0x2d, 0x2d}, refa.CharRange{0x2f, 0x2f},
	refa.CharRange{0x3f, 0x3f}]

const rxsa_prefix = regexp_ast.PrefixOptions{
	include_after: true
	only_inside:   true
	loose_groups:  true
}

// RxsaRun are alternatives next to each other: the first one's place and all of them.
struct RxsaRun {
	start int
mut:
	elements []int
}

struct RxsaSorter {
mut:
	a        &regexp_ast.Analysis
	parser   &refa.Parser
	smallest map[int][]int
}

fn (mut c Checker) lint_regexp_sort_alternatives(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		mut s := RxsaSorter{
			a:      a
			parser: c.rx_parser(a)
		}
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind !in [.pattern, .group, .capturing_group, .class_string_disjunction] {
				continue
			}
			if n.alternatives.len < 2 {
				continue
			}
			runs := if n.kind == .class_string_disjunction {
				[s.sorted_strings(n.alternatives)]
			} else {
				s.sorted_runs(n.alternatives)
			}
			for run in runs {
				original := n.alternatives[run.start..run.start + run.elements.len]
				mut first := 0
				for first < original.len && original[first] == run.elements[first] {
					first++
				}
				if first == original.len {
					continue
				}
				mut last := original.len - 1
				for original[last] == run.elements[last] {
					last--
				}
				finding := c.rx_report(t, &re, RxRange{ast.nodes[original[first]].start, ast.nodes[original[last]].end},
					'sort', {
						'alternatives': if n.kind == .class_string_disjunction {
							'string alternatives'
						} else {
							'alternatives of this group'
						}
					})
				text := ast.slice(n.start, ast.nodes[original[0]].start) +
					run.elements.map(rx_raw(ast, it)).join('|') +
					ast.slice(ast.nodes[original.last()].end, n.end)
				findings << rx_with_fix(finding, c.rx_fix_replace_node(t, &re, rx_node_range(ast, i), text))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// sorted_runs ports onParent: the alternatives that can be sorted, in order.
fn (mut s RxsaSorter) sorted_runs(alternatives []int) []RxsaRun {
	mut runs := []RxsaRun{}
	mut elements := []int{}
	for i, alternative in alternatives {
		if s.is_sortable(alternative) {
			elements << alternative
		} else if elements.len > 0 {
			runs << RxsaRun{i - elements.len, elements}
			elements = []int{}
		}
	}
	if elements.len > 0 {
		runs << RxsaRun{alternatives.len - elements.len, elements}
	}
	mut out := []RxsaRun{}
	for run in runs {
		if run.elements.len == alternatives.len || run.elements.len >= 3 {
			out << RxsaRun{run.start, s.sorted(run.elements)}
		}
	}
	return out
}

fn (s &RxsaSorter) is_sortable(alternative int) bool {
	a := s.a
	// containsOnlyLiterals.
	if a.some_descendant_into(alternative, fn [a] (i int) bool {
		n := a.node(i)
		return n.kind in [.backreference, .character_set]
			|| (n.kind == .quantifier && regexpp.quantifier_is_infinite(n.max))
			|| (n.kind in [.character_class, .expression_character_class] && n.negate)
	}, fn [a] (i int) bool {
		return a.kind(i) != .assertion
	}) {
		return false
	}
	consumed := a.consumed_chars(alternative).chars
	return !consumed.is_empty() && !consumed.is_disjoint_with(a.env.word)
		&& consumed.is_subset_of(a.env.word.union_ranges(rxsa_allowed))
}

// sorted ports trySortRun.
fn (mut s RxsaSorter) sorted(alternatives []int) []int {
	if s.can_reorder(alternatives) {
		return s.sorted_numbers(s.sorted_words(alternatives))
	}
	if !alternatives.any(!s.a.consumed_chars(it).chars.is_disjoint_with(s.a.env.digit)) {
		return alternatives
	}
	mut out := alternatives.clone()
	for run in s.number_runs(alternatives) {
		if run.elements.len > 1 && s.can_reorder(run.elements) {
			for i, e in s.sorted_numbers(run.elements) {
				out[run.start + i] = e
			}
		}
	}
	return out
}

fn (s &RxsaSorter) can_reorder(alternatives []int) bool {
	return s.a.can_reorder(alternatives, [s.a.matching_direction(alternatives[0])], false)
}

fn (mut s RxsaSorter) sorted_strings(alternatives []int) RxsaRun {
	for alternative in alternatives {
		s.smallest_of(alternative)
	}
	smallest := s.smallest.clone()
	sorted := rxsa_sort(alternatives, fn [smallest] (a int, b int) int {
		return rx_compare_words(smallest[a], smallest[b])
	})
	return RxsaRun{0, s.sorted_numbers(sorted)}
}

// sorted_words ports sortAlternatives.
fn (mut s RxsaSorter) sorted_words(alternatives []int) []int {
	mut prefixes := map[int][]&refa.CharSet{}
	mut texts := map[int][]u16{}
	mut upper := map[int][]u16{}
	for alternative in alternatives {
		s.smallest_of(alternative)
		prefixes[alternative] = s.a.longest_prefix(alternative, .ltr, rxsa_prefix)
		texts[alternative] = s.a.ast.raw16(alternative)
		if s.a.flags.ignore_case {
			upper[alternative] = rxsa_upper(texts[alternative])
		}
	}
	smallest := s.smallest.clone()
	ignore_case := s.a.flags.ignore_case
	return rxsa_sort(alternatives, fn [smallest, prefixes, texts, upper, ignore_case] (a int, b int) int {
		words := rx_compare_words(smallest[a], smallest[b])
		if words != 0 {
			return words
		}
		sets := rxsa_compare_prefixes(prefixes[a] or { [] }, prefixes[b] or { [] })
		if sets != 0 {
			return sets
		}
		if ignore_case {
			text := rxsa_compare_units(upper[a], upper[b])
			if text != 0 {
				return text
			}
		}
		return rxsa_compare_units(texts[a], texts[b])
	})
}

// rxsa_sort is a stable sort, as that of JavaScript.
fn rxsa_sort(items []int, compare fn (a int, b int) int) []int {
	if items.len < 2 {
		return items
	}
	left := rxsa_sort(items[..items.len / 2], compare)
	right := rxsa_sort(items[items.len / 2..], compare)
	mut out := []int{cap: items.len}
	mut i := 0
	mut j := 0
	for i < left.len || j < right.len {
		if j >= right.len || (i < left.len && compare(left[i], right[j]) <= 0) {
			out << left[i]
			i++
		} else {
			out << right[j]
			j++
		}
	}
	return out
}

fn rxsa_upper(text []u16) []u16 {
	return regexpp.wtf8_to_utf16(regexpp.utf16_to_wtf8(text).runes().map(it.to_upper()).string())
}

fn rxsa_compare_units(a []u16, b []u16) int {
	for i in 0 .. math.min(a.len, b.len) {
		if a[i] != b[i] {
			return int(a[i]) - int(b[i])
		}
	}
	return a.len - b.len
}

// rxsa_compare_prefixes ports compareCharSetStrings.
fn rxsa_compare_prefixes(a []&refa.CharSet, b []&refa.CharSet) int {
	for i in 0 .. math.min(a.len, b.len) {
		order := rxsa_compare_sets(a[i].ranges, b[i].ranges)
		if order != 0 {
			return order
		}
	}
	return a.len - b.len
}

// rxsa_compare_sets ports compareCharSets.
fn rxsa_compare_sets(a []refa.CharRange, b []refa.CharRange) int {
	for i in 0 .. math.min(a.len, b.len) {
		if a[i].min != b[i].min {
			return a[i].min - b[i].min
		}
		if a[i].max < b[i].max {
			return if i + 1 < a.len { 1 } else { -1 }
		}
		if a[i].max > b[i].max {
			return if i + 1 < b.len { -1 } else { 1 }
		}
	}
	return a.len - b.len
}

// number_runs are the alternatives next to each other that are integers (getRuns, isIntegerString).
fn (s &RxsaSorter) number_runs(alternatives []int) []RxsaRun {
	mut runs := []RxsaRun{}
	for i, alternative in alternatives {
		raw := rx_raw(s.a.ast, alternative)
		if raw == '' || raw.bytes().any(!it.is_digit()) || (raw[0] == `0` && raw.len > 1) {
			continue
		}
		if runs.len > 0 && runs[runs.len - 1].start + runs[runs.len - 1].elements.len == i {
			runs[runs.len - 1].elements << alternative
		} else {
			runs << RxsaRun{i, [alternative]}
		}
	}
	return runs
}

// sorted_numbers ports trySortNumberAlternatives.
fn (s &RxsaSorter) sorted_numbers(alternatives []int) []int {
	mut out := alternatives.clone()
	for run in s.number_runs(alternatives) {
		mut values := map[int]f64{}
		for e in run.elements {
			values[e] = rx_raw(s.a.ast, e).f64()
		}
		sorted := rxsa_sort(run.elements, fn [values] (a int, b int) int {
			return if values[a] < values[b] {
				-1
			} else if values[a] > values[b] {
				1
			} else {
				0
			}
		})
		for i, e in sorted {
			out[run.start + i] = e
		}
	}
	return out
}

// smallest_of ports approximateLexicographicallySmallest.
fn (mut s RxsaSorter) smallest_of(alternative int) {
	if alternative in s.smallest {
		return
	}
	s.smallest[alternative] = s.smallest_word(alternative) or {
		mut word := []int{}
		for set in s.a.longest_prefix(alternative, .ltr, rxsa_prefix) {
			if set.is_empty() {
				break
			}
			word << set.ranges[0].min
		}
		word
	}
}

// smallest_word ports getLexicographicallySmallestFromAlternative.
fn (mut s RxsaSorter) smallest_word(alternative int) ?[]int {
	a := s.a
	n := a.node(alternative)
	only_characters := n.kind == .string_alternative || n.elements.all(a.is_character_element(it))
	if only_characters && (n.kind == .string_alternative || !n.elements.any(a.has_strings(it))) {
		mut word := []int{}
		for e in n.elements {
			chars := a.to_unicode_set(e).chars
			if chars.is_empty() {
				return none
			}
			word << chars.ranges[0].min
		}
		return word
	}
	if only_characters {
		return rx_lexicographically_smallest_of(n.elements.map(a.to_unicode_set(it)))
	}
	mut expression := s.parser.parse_element(alternative, refa.ParseOptions{
		assertions:              .unknown
		backreferences:          .disable
		max_backreference_words: 4
		max_nodes:               1000
	}) or { return none }
	rxsa_remove_unknown(mut expression)
	nfa := refa.nfa_of(expression.alternatives, s.parser.max_character, refa.NfaOptions{
		max_nodes: 1000
	}) or { return none }
	return rxsa_smallest_of_nfa(nfa)
}

fn rxsa_remove_unknown(mut n refa.Node) {
	n.elements = n.elements.filter(it.kind != .unknown)
	for mut child in n.elements {
		rxsa_remove_unknown(mut child)
	}
	for mut child in n.alternatives {
		rxsa_remove_unknown(mut child)
	}
}

// rxsa_smallest_of_nfa ports getLexicographicallySmallestFromNfa.
fn rxsa_smallest_of_nfa(nfa refa.Automaton) ?[]int {
	mut smallest := []int{}
	mut states := [nfa.initial]
	for _ in 0 .. 1000 {
		if states.any(nfa.is_final(it)) {
			return smallest
		}
		mut min := max_int
		for state in states {
			for link in nfa.links(state) {
				if !link.set.is_empty() {
					min = math.min(min, link.set.ranges[0].min)
				}
			}
		}
		if min == max_int {
			return none
		}
		smallest << min
		mut next := map[int]bool{}
		for state in states {
			for link in nfa.links(state) {
				if link.set.has(min) {
					next[link.to] = true
				}
			}
		}
		states = next.keys()
	}
	return none
}
