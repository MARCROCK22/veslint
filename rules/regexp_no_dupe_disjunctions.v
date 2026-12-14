module rules

import estree
import json2
import offsets
import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/no-dupe-disjunctions` rule of eslint-plugin-regexp 3.3.3 with its options
// (`report`, `reportExponentialBacktracking`, `reportUnreachable`) and its suggestions: alternatives
// that match what others before them match, found with the pattern's tree and with refa's automata.

const regexp_no_dupe_disjunctions_messages = {
	'duplicate':          'Unexpected duplicate alternative. This alternative can be removed.{{cap}}{{exp}}'
	'subset':             'Unexpected useless alternative. This alternative is a strict subset of {{others}} and can be removed.{{cap}}{{exp}}'
	'nestedSubset':       'Unexpected useless element. All paths of {{root}} that go through {{nested}} are a strict subset of {{others}}. This element can be removed.{{cap}}{{exp}}'
	'prefixSubset':       'Unexpected useless alternative. This alternative is already covered by {{others}} and can be removed.{{cap}}'
	'prefixNestedSubset': 'Unexpected useless element. All paths of {{root}} that go through {{nested}} are already covered by {{others}}. This element can be removed.{{cap}}'
	'superset':           'Unexpected superset. This alternative is a superset of {{others}}. It might be possible to remove the other alternative(s).{{cap}}{{exp}}'
	'overlap':            'Unexpected overlap. This alternative overlaps with {{others}}. The overlap is {{expr}}.{{cap}}{{exp}}'
	'remove':             'Remove the {{alternative}} {{type}}.'
	'replaceRange':       'Replace {{range}} with {{replacement}}.'
}

const rxndd_max_dfa_nodes = 100_000

struct RxnddOptions {
	report      string = 'trivial'
	exponential string = 'potential'
	unreachable string = 'certain'
}

fn rxndd_options(options []json2.Any) !RxnddOptions {
	o := option_object(regexp_no_dupe_disjunctions, options, ['report', 'reportExponentialBacktracking',
		'reportUnreachable'])!
	return RxnddOptions{
		report:      rxndd_choice(o, 'report', 'trivial', ['all', 'trivial', 'interesting'])!
		exponential: rxndd_choice(o, 'reportExponentialBacktracking', 'potential', [
			'none',
			'certain',
			'potential',
		])!
		unreachable: rxndd_choice(o, 'reportUnreachable', 'certain', ['certain', 'potential'])!
	}
}

fn rxndd_choice(o OptionObject, name string, default_value string, values []string) !string {
	value := o.values[name] or { return default_value }
	if value !is string || value.str() !in values {
		return error('option `${name}` of `${regexp_no_dupe_disjunctions}` must be one of: ${values.join(', ')}')
	}
	return value.str()
}

// RxnddKind is the type of a Result, in the order the results are preferred (RESULT_TYPE_ORDER).
enum RxnddKind {
	duplicate
	subset
	nested_subset
	prefix_subset
	prefix_nested_subset
	superset
	overlap
}

struct RxnddResult {
	kind        RxnddKind
	alternative int
	others      []int
	nested      int       = -1
	overlap     &refa.Nfa = unsafe { nil }
}

// reported is the node that the result is about.
fn (r &RxnddResult) reported() int {
	return if r.nested >= 0 { r.nested } else { r.alternative }
}

// RxnddRelation is a SubsetRelation.
enum RxnddRelation {
	separate
	equal
	subset
	superset
	unknown
}

// RxnddAutomaton is an alternative with its automaton; partial: it does not have all that the
// alternative matches (or it has more).
struct RxnddAutomaton {
	alternative int
	partial     bool
	// What it can start with, before anything is appended to it, and whether it accepts the empty string.
	first &refa.CharSet
	empty bool
mut:
	nfa &refa.Nfa
}

// starts_apart tells that the alternatives have no string in common because of their first
// characters, without comparing the automata: a list of keywords has thousands of pairs.
fn (x &RxnddAutomaton) starts_apart(other &RxnddAutomaton) bool {
	return !(x.empty && other.empty) && x.first.is_disjoint_with(other.first)
}

// RxnddInfo is a FilterInfo.
struct RxnddInfo {
	stared         RxMaybe
	nothing_after  RxMaybe
	exponential    bool
	with_unreached bool
}

struct RxnddFinder {
	a              &regexp_ast.Analysis
	options        RxnddOptions
	allowed_ranges []RxCharRange
	partial_usage  bool
mut:
	parser   &refa.Parser
	covering RxCovering
	tables   &refa.Tables
}

fn (mut c Checker) lint_regexp_no_dupe_disjunctions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := rxndd_options(c.rule_options(regexp_no_dupe_disjunctions))!
	allowed_ranges := rx_allowed_char_ranges([], c.rx_allowed_character_ranges_setting())!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		nodes := ast.visit_events().filter(it.enter && ast.nodes[it.node].alternatives.len > 1
			&& ast.nodes[it.node].kind in [.pattern, .group, .capturing_group, .assertion]).map(it.node)
		if nodes.len == 0 {
			continue
		}
		a := c.rx_analysis(&re)
		mut f := RxnddFinder{
			a:              a
			options:        options
			allowed_ranges: allowed_ranges
			partial_usage:  c.rx_usage_of_pattern(root, t, re.regexp_node) in [
				.partial,
				.mixed,
			]
			parser:         c.rx_parser(a)
			covering:       RxCovering{
				a: a
			}
			tables:         c.rx_tables()
		}
		for node in nodes {
			info := f.info_of(node)
			// Nothing where refa throws: an automaton with too many nodes.
			results := f.find(ast.nodes[node].alternatives, info) or { continue }
			for result in rxndd_deduplicate(f.filter(results, info), info) {
				findings << c.rxndd_report(t, &re, mut f, result, info)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (f &RxnddFinder) info_of(node int) RxnddInfo {
	stared := if f.a.effective_maximum_repetition(node) > 10 {
		RxMaybe.yes
	} else if f.partial_usage {
		RxMaybe.unknown
	} else {
		RxMaybe.no
	}
	nothing_after := if !f.has_nothing_after(node) {
		RxMaybe.no
	} else if f.partial_usage {
		RxMaybe.unknown
	} else {
		RxMaybe.yes
	}
	return RxnddInfo{
		stared:         stared
		nothing_after:  nothing_after
		exponential:    match f.options.exponential {
			'none' { false }
			'certain' { stared == .yes }
			else { stared != .no }
		}
		with_unreached: if f.options.unreachable == 'certain' {
			nothing_after == .yes
		} else {
			nothing_after != .no
		}
	}
}

// has_nothing_after ports hasNothingAfterNode.
fn (f &RxnddFinder) has_nothing_after(node int) bool {
	a := f.a
	direction := a.matching_direction(node)
	for p := node; true; p = a.parent(p) {
		if a.kind(p) in [.assertion, .pattern] {
			return true
		}
		if a.kind(p) == .alternative {
			continue
		}
		parent := a.node(a.parent(p))
		if parent.kind == .quantifier {
			if parent.max > 1 {
				return false
			}
		} else {
			last := if direction == .ltr { parent.elements.len - 1 } else { 0 }
			if parent.elements[last] != p {
				return false
			}
		}
	}
	return true
}

// find ports findDuplication.
fn (mut f RxnddFinder) find(alternatives []int, info RxnddInfo) ![]RxnddResult {
	mut results := []RxnddResult{}
	// findDuplicationAst.
	for i, alternative in alternatives {
		for other in alternatives[..i] {
			if !f.covering.is_covered(other, alternative, info.with_unreached) {
				continue
			}
			kind := if rx_is_equal_nodes(f.a, other, alternative) {
				RxnddKind.duplicate
			} else if info.with_unreached && !f.covering.is_covered(other, alternative, false) {
				RxnddKind.prefix_subset
			} else {
				RxnddKind.subset
			}
			results << RxnddResult{
				kind:        kind
				alternative: alternative
				others:      [other]
			}
		}
	}
	// findDuplicationNfa.
	mut previous := []RxnddAutomaton{}
	for alternative in alternatives {
		current := f.automaton_of(alternative)
		mut overlapping := []RxnddAutomaton{}
		for p in previous {
			if !current.starts_apart(p) && !refa.is_disjoint_with(current.nfa, p.nfa)! {
				overlapping << p
			}
		}
		if overlapping.len > 0 {
			results << f.compare(current, overlapping, info)!
		}
		previous << current
	}
	if info.with_unreached {
		results << f.find_prefixes(mut previous)!
	}
	return results
}

// compare is the body of findDuplicationNfa for an alternative and the ones it overlaps with.
fn (mut f RxnddFinder) compare(current RxnddAutomaton, overlapping []RxnddAutomaton, info RxnddInfo) ![]RxnddResult {
	alternative := current.alternative
	others_nfa := rxndd_union(overlapping)!
	others := overlapping.map(it.alternative)
	relation := rxndd_partial_relation(current.nfa, current.partial, others_nfa, overlapping.any(it.partial))
	match relation {
		.equal, .subset {
			return [RxnddResult{
				kind:        if relation == .equal && others.len == 1 {
					.duplicate
				} else {
					.subset
				}
				alternative: alternative
				others:      others
			}]
		}
		.superset {
			mut all := [alternative]
			all << others
			if f.a.can_reorder(all, [f.a.matching_direction(alternative)], false) {
				return others.map(RxnddResult{
					kind:        .subset
					alternative: it
					others:      [alternative]
				})
			}
			return [RxnddResult{
				kind:        .superset
				alternative: alternative
				others:      others
			}]
		}
		.separate, .unknown {
			nested := f.find_nested(overlapping, others_nfa, alternative, .nested_subset)!
			if nested.len > 0 {
				return nested
			}
			if !info.exponential && f.options.report != 'all' {
				return []
			}
			return [RxnddResult{
				kind:        .overlap
				alternative: alternative
				others:      others
				overlap:     refa.nfa_of_intersection(current.nfa, others_nfa)!
			}]
		}
	}
}

// find_prefixes ports findPrefixDuplicationNfa: what comes after the alternatives does not matter.
fn (mut f RxnddFinder) find_prefixes(mut alternatives []RxnddAutomaton) ![]RxnddResult {
	mut results := []RxnddResult{}
	all := refa.all_nfa(alternatives[0].nfa.maximum)
	for i in 0 .. alternatives.len {
		current := alternatives[i]
		if !current.partial {
			mut overlapping := []RxnddAutomaton{}
			for p in alternatives[..i] {
				if !refa.is_disjoint_with(current.nfa, p.nfa)! {
					overlapping << p
				}
			}
			if overlapping.len > 0 {
				others_nfa := rxndd_union(overlapping)!
				if rxndd_is_subset(others_nfa, current.nfa) {
					results << RxnddResult{
						kind:        .prefix_subset
						alternative: current.alternative
						others:      overlapping.map(it.alternative)
					}
				} else {
					results << f.find_nested(overlapping, others_nfa, current.alternative, .prefix_nested_subset)!
				}
			}
		}
		alternatives[i].nfa.append(all)!
	}
	return results
}

// automaton_of ports toNFA.
fn (mut f RxnddFinder) automaton_of(alternative int) RxnddAutomaton {
	mut nfa := refa.empty_nfa(f.parser.max_character)
	mut partial := true
	if made, is_partial := f.try_automaton_of(alternative) {
		nfa = unsafe { made }
		partial = is_partial
	}
	first, empty := nfa.first_characters()
	return RxnddAutomaton{
		alternative: alternative
		partial:     partial
		first:       first
		empty:       empty
		nfa:         nfa
	}
}

fn (mut f RxnddFinder) try_automaton_of(alternative int) !(&refa.Nfa, bool) {
	mut expression := f.parser.parse_element(alternative, refa.ParseOptions{
		backreferences: .unknown
		assertions:     .parse
	})!
	if rxndd_has(expression, false) {
		refa.transform(refa.simplify, mut expression)!
	}
	nfa := refa.nfa_of(expression.alternatives, f.parser.max_character, refa.NfaOptions{
		disable_assertions: true
		disable_unknowns:   true
	})!
	return nfa, rxndd_has(expression, true)
}

// rxndd_has ports containsAssertions and containsAssertionsOrUnknowns.
fn rxndd_has(expression &refa.Node, or_unknown bool) bool {
	return expression.some_node(fn [or_unknown] (n &refa.Node) bool {
		return n.kind == .assertion || (or_unknown && n.kind == .unknown)
	})
}

// rxndd_union ports unionAll.
fn rxndd_union(automata []RxnddAutomaton) !&refa.Nfa {
	if automata.len == 1 {
		return automata[0].nfa
	}
	mut total := automata[0].nfa.copy()!
	for other in automata[1..] {
		total.union_with(other.nfa)!
	}
	return total
}

// rxndd_is_subset ports isSubsetOf; false when it is not known.
fn rxndd_is_subset(superset &refa.Nfa, subset &refa.Nfa) bool {
	mut a := refa.dfa_of_intersection(superset, subset, rxndd_max_dfa_nodes) or { return false }
	mut b := refa.dfa_of(subset, rxndd_max_dfa_nodes) or { return false }
	a.minimize()
	b.minimize()
	return a.structurally_equal(b)
}

// rxndd_relation ports getSubsetRelation.
fn rxndd_relation(left &refa.Nfa, right &refa.Nfa) RxnddRelation {
	mut both := refa.dfa_of_intersection(left, right, rxndd_max_dfa_nodes) or { return .unknown }
	both.minimize()
	mut l := refa.dfa_of(left, rxndd_max_dfa_nodes) or { return .unknown }
	l.minimize()
	mut r := refa.dfa_of(right, rxndd_max_dfa_nodes) or { return .unknown }
	r.minimize()
	is_subset := l.structurally_equal(both)
	is_superset := r.structurally_equal(both)
	return if is_subset && is_superset {
		.equal
	} else if is_subset {
		.subset
	} else if is_superset {
		.superset
	} else {
		.separate
	}
}

// rxndd_partial_relation ports getPartialSubsetRelation.
fn rxndd_partial_relation(left &refa.Nfa, left_is_partial bool, right &refa.Nfa, right_is_partial bool) RxnddRelation {
	relation := rxndd_relation(left, right)
	if (!left_is_partial && !right_is_partial) || relation in [.separate, .unknown] {
		return relation
	}
	if left_is_partial && right_is_partial {
		return .separate
	}
	kept := if left_is_partial { RxnddRelation.superset } else { RxnddRelation.subset }
	return if relation in [.equal, kept] { kept } else { .separate }
}

// rxndd_nested_alternatives ports iterateNestedAlternatives.
fn rxndd_nested_alternatives(a &regexp_ast.Analysis, alternative int) []int {
	mut out := []int{}
	for e in a.node(alternative).elements {
		n := a.node(e)
		if n.kind in [.group, .capturing_group] {
			for inner in n.alternatives {
				if n.alternatives.len > 1 {
					out << inner
				}
				out << rxndd_nested_alternatives(a, inner)
			}
		} else if n.kind == .character_class && !n.negate {
			nested := rxndd_nested_elements(a, e)
			if nested.len > 1 {
				out << nested
			}
		}
	}
	return out
}

fn rxndd_nested_elements(a &regexp_ast.Analysis, class int) []int {
	mut out := []int{}
	for e in a.node(class).elements {
		n := a.node(e)
		match n.kind {
			.character_class_range {
				min := a.node(n.min_char).value
				max := a.node(n.max_char).value
				if min == max {
					out << e
				} else if min + 1 == max {
					out << [n.min_char, n.max_char]
				} else {
					out << [e, n.min_char, n.max_char]
				}
			}
			.class_string_disjunction {
				out << n.alternatives
			}
			.character_class {
				if n.negate {
					out << e
				} else {
					out << rxndd_nested_elements(a, e)
				}
			}
			else {
				out << e
			}
		}
	}
	return out
}

// find_nested ports tryFindNestedSubsetResult with iteratePartialAlternatives: one result or none.
fn (mut f RxnddFinder) find_nested(others []RxnddAutomaton, others_nfa &refa.Nfa, alternative int, kind RxnddKind) ![]RxnddResult {
	a := f.a
	if a.some_descendant(alternative, fn [a] (i int) bool {
		return a.kind(i) in [.assertion, .backreference]
	}) {
		return []
	}
	mut partial := RxPartialParser{
		a:      a
		parser: f.parser
	}
	mut disjoint := map[int]bool{}
	for nested in rxndd_nested_alternatives(a, alternative) {
		expression := partial.parse(alternative, nested) or { continue }
		nfa := refa.nfa_of(expression.alternatives, f.parser.max_character, refa.NfaOptions{}) or {
			continue
		}
		mut inside := false
		for p := a.parent(nested); p >= 0; p = a.parent(p) {
			if p in disjoint {
				inside = true
				break
			}
		}
		if inside {
			continue
		}
		if refa.is_disjoint_with(others_nfa, nfa)! {
			disjoint[nested] = true
			continue
		}
		if rxndd_is_subset(others_nfa, nfa) {
			mut covering := []int{}
			for other in others {
				if !refa.is_disjoint_with(other.nfa, nfa)! {
					covering << other.alternative
				}
			}
			return [RxnddResult{
				kind:        kind
				alternative: alternative
				nested:      nested
				others:      covering
			}]
		}
	}
	return []
}

// filter ports filterResults.
fn (f &RxnddFinder) filter(results []RxnddResult, info RxnddInfo) []RxnddResult {
	if f.options.report == 'all' {
		return results
	}
	interesting := f.options.report == 'interesting'
	return results.filter(match it.kind {
		.duplicate, .subset, .nested_subset { true }
		.overlap { info.exponential }
		.superset { info.exponential || (interesting && info.nothing_after == .no) }
		.prefix_subset, .prefix_nested_subset { info.with_unreached }
	})
}

// rxndd_deduplicate ports deduplicateResults: one result of each alternative.
fn rxndd_deduplicate(unsorted []RxnddResult, info RxnddInfo) []RxnddResult {
	mut seen := map[int]RxnddKind{}
	mut out := []RxnddResult{}
	for order in 0 .. int(RxnddKind.overlap) + 1 {
		for result in unsorted {
			if int(result.kind) != order {
				continue
			}
			first := seen[result.alternative] or {
				seen[result.alternative] = result.kind
				out << result
				continue
			}
			if info.exponential && first == .prefix_subset && result.kind != .prefix_subset {
				seen[result.alternative] = result.kind
				out << result
			}
		}
	}
	return out
}

fn (c &Checker) rxndd_report(t &estree.EsTree, re &RxRegExp, mut f RxnddFinder, result RxnddResult, info RxnddInfo) Finding {
	a := f.a
	ast := a.ast
	node := result.reported()
	mut data := {
		'exp':    match info.stared {
			.yes { ' This ambiguity is likely to cause exponential backtracking.' }
			.unknown { ' This ambiguity might cause exponential backtracking.' }
			.no { '' }
		}
		'cap':    if a.contains_capturing_group(node) {
			' Careful! This alternative contains capturing groups which might be difficult to remove.'
		} else {
			''
		}
		'others': rx_mention(result.others.map(rx_raw(ast, it)).join('|'))
	}
	if result.nested >= 0 {
		data['root'] = rx_mention_node(ast, result.alternative)
		data['nested'] = rxndd_mention(ast, result.nested)
	}
	if result.kind == .overlap {
		data['expr'] = rx_mention(f.source_of(result.overlap))
	}
	id := match result.kind {
		.duplicate { 'duplicate' }
		.subset { 'subset' }
		.nested_subset { 'nestedSubset' }
		.prefix_subset { 'prefixSubset' }
		.prefix_nested_subset { 'prefixNestedSubset' }
		.superset { 'superset' }
		.overlap { 'overlap' }
	}
	finding := c.rx_report(t, re, rx_node_range(ast, node), id, data)
	if result.kind in [.overlap, .superset] || a.contains_capturing_group(node) {
		return finding
	}
	suggestion := c.rxndd_suggestion(t, re, f, node) or { return finding }
	return Finding{
		...finding
		suggestions: [suggestion]
	}
}

// source_of ports faToSource.
fn (mut f RxnddFinder) source_of(nfa &refa.Nfa) string {
	node := refa.to_regex(nfa) or { return '<ERROR>' }
	return refa.to_source(node, f.a.flags, mut f.tables) or { '<ERROR>' }
}

fn rxndd_mention(ast &regexpp.Ast, node int) string {
	return if ast.nodes[node].kind in [.alternative, .string_alternative] {
		rx_mention_node(ast, node)
	} else {
		rx_mention_char(ast, node)
	}
}

// rxndd_suggestion ports getSuggestions: without the alternative or the element.
fn (c &Checker) rxndd_suggestion(t &estree.EsTree, re &RxRegExp, f &RxnddFinder, node int) ?Suggestion {
	ast := f.a.ast
	n := ast.nodes[node]
	parent := ast.nodes[n.parent]
	if n.kind == .character && parent.kind == .character_class_range {
		min := ast.nodes[parent.min_char].value
		max := ast.nodes[parent.max_char].value
		replacement := if min + 1 == max {
			rx_raw(ast, if parent.min_char == node { parent.max_char } else { parent.min_char })
		} else if parent.min_char == node {
			'${f.printed_char(min + 1)}-${rx_raw(ast, parent.max_char)}'
		} else {
			'${rx_raw(ast, parent.min_char)}-${f.printed_char(max - 1)}'
		}
		return rx_suggestion('replaceRange', {
			'range':       rx_mention_char(ast, n.parent)
			'replacement': rx_mention(replacement)
		}, c.rx_fix_replace_node(t, re, rx_node_range(ast, n.parent), replacement))
	}
	replaced, text := match n.kind {
		.alternative {
			rx_remove_alternative(ast, node)
		}
		.string_alternative {
			rx_remove_string_alternative(ast, node)
		}
		else {
			node, rx_remove_character_class_element(ast, node) or { return none }
		}
	}
	return rx_suggestion('remove', {
		'alternative': rxndd_mention(ast, node)
		'type':        if n.kind == .alternative { 'alternative' } else { 'element' }
	}, c.rx_fix_replace_node(t, re, rx_node_range(ast, replaced), text))
}

// printed_char ports printChar: the character, escaped when the setting does not allow it.
fn (f &RxnddFinder) printed_char(cp int) string {
	if rx_in_range(f.allowed_ranges, cp, cp) {
		return regexpp.utf16_to_wtf8(rx_from_code_point(u32(cp)))
	}
	return match true {
		cp == 0 { '\\0' }
		cp <= 0xff { '\\x${cp:02x}' }
		cp <= 0xffff { '\\u${cp:04x}' }
		else { '\\u{${cp:x}}' }
	}
}
