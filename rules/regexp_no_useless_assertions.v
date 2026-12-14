module rules

import estree
import regexp_ast
import time

// Port of the `regexp/no-useless-assertions` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its suggestions: assertions that always accept or always reject because of the characters
// around them.

const regexp_no_useless_assertions_messages = {
	'alwaysRejectByChar':                                  '{{assertion}} will always reject because it is {{followedOrPreceded}} by a character.'
	'alwaysAcceptByChar':                                  '{{assertion}} will always accept because it is never {{followedOrPreceded}} by a character.'
	'alwaysRejectByNonLineTerminator':                     '{{assertion}} will always reject because it is {{followedOrPreceded}} by a non-line-terminator character.'
	'alwaysAcceptByLineTerminator':                        '{{assertion}} will always accept because it is {{followedOrPreceded}} by a line-terminator character.'
	'alwaysAcceptByLineTerminatorOrEdge':                  '{{assertion}} will always accept because it is {{followedOrPreceded}} by a line-terminator character or the {{startOrEnd}} of the input string.'
	'alwaysAcceptOrRejectFollowedByWord':                  '{{assertion}} will always {{acceptOrReject}} because it is preceded by a non-word character and followed by a word character.'
	'alwaysAcceptOrRejectFollowedByNonWord':               '{{assertion}} will always {{acceptOrReject}} because it is preceded by a non-word character and followed by a non-word character.'
	'alwaysAcceptOrRejectPrecededByWordFollowedByNonWord': '{{assertion}} will always {{acceptOrReject}} because it is preceded by a word character and followed by a non-word character.'
	'alwaysAcceptOrRejectPrecededByWordFollowedByWord':    '{{assertion}} will always {{acceptOrReject}} because it is preceded by a word character and followed by a word character.'
	'alwaysForLookaround':                                 'The {{kind}} {{assertion}} will always {{acceptOrReject}}.'
	'alwaysForNegativeLookaround':                         'The negative {{kind}} {{assertion}} will always {{acceptOrReject}}.'
	'acceptSuggestion':                                    'Remove the assertion. (Replace with empty string.)'
	'rejectSuggestion':                                    'Remove branch of the assertion. (Replace with empty set.)'
}

struct RxnuaVerdict {
	assertion int
	id        string
	accept    bool
	data      map[string]string
}

struct RxnuaVerifier {
mut:
	a        &regexp_ast.Analysis
	reported map[int]bool
	verdicts []RxnuaVerdict
	// Whether the assertions next to an assertion are looked at too, the second time.
	reordering bool
}

fn (mut c Checker) lint_regexp_no_useless_assertions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		assertions := ast.visit_events().filter(it.enter && ast.nodes[it.node].kind == .assertion).map(it.node)
		if assertions.len == 0 {
			continue
		}
		mut v := RxnuaVerifier{
			a: c.rx_analysis(&re)
		}
		for assertion in assertions {
			v.verify(assertion)
		}
		v.reordering = true
		for assertion in assertions {
			if assertion !in v.reported {
				v.verify(assertion)
			}
		}
		for verdict in v.verdicts {
			mut data := {
				'assertion':      rx_mention_node(ast, verdict.assertion)
				'acceptOrReject': if verdict.accept { 'accept' } else { 'reject' }
			}
			for key, value in verdict.data {
				data[key] = value
			}
			finding := c.rx_report(t, &re, rx_node_range(ast, verdict.assertion), verdict.id, data)
			suggestion := c.rxnua_suggestion(t, &re, v.a, verdict) or {
				findings << finding
				continue
			}
			findings << Finding{
				...finding
				suggestions: [suggestion]
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnua_suggestion replaces the assertion with the empty string or with the empty set.
fn (c &Checker) rxnua_suggestion(t &estree.EsTree, re &RxRegExp, a &regexp_ast.Analysis, verdict RxnuaVerdict) ?Suggestion {
	parent := a.parent(verdict.assertion)
	quantified := a.kind(parent) == .quantifier
	mut node := if quantified { parent } else { verdict.assertion }
	mut text := ''
	if !verdict.accept && !(quantified && a.node(parent).min == 0) {
		node, text = rxnua_remove_alternative(a, a.parent(node))
	}
	return rx_suggestion(if verdict.accept { 'acceptSuggestion' } else { 'rejectSuggestion' }, map[string]string{},
		c.rx_fix_replace_node(t, re, rx_node_range(a.ast, node), text))
}

// rxnua_remove_alternative ports removeAlternative: the node to replace and its text, so that the
// alternative can never match.
fn rxnua_remove_alternative(a &regexp_ast.Analysis, alternative int) (int, string) {
	parent := a.parent(alternative)
	p := a.node(parent)
	n := a.node(alternative)
	if p.alternatives.len > 1 {
		return rx_remove_alternative(a.ast, alternative)
	}
	if p.kind == .pattern {
		return parent, '[]'
	}
	if p.kind == .capturing_group {
		return parent, rx_slice(a.ast, parent, 0, n.start - p.start) + '[]' +
			rx_slice(a.ast, parent, n.end - p.start, p.end - p.start)
	}
	// A group or a lookaround.
	outer := a.node(p.parent)
	quantified := outer.kind == .quantifier
	if p.kind == .assertion && p.negate {
		return if quantified { p.parent } else { parent }, ''
	}
	if quantified {
		if outer.min == 0 {
			return p.parent, ''
		}
		return rxnua_remove_alternative(a, outer.parent)
	}
	return rxnua_remove_alternative(a, p.parent)
}

fn (mut v RxnuaVerifier) report(assertion int, id string, accept bool, data map[string]string) {
	v.reported[assertion] = true
	v.verdicts << RxnuaVerdict{assertion, id, accept, data}
}

// char_after is getFirstCharAfter, or the function of createReorderingGetFirstCharAfter: the
// assertions behind the assertion tell about the next character too.
fn (mut v RxnuaVerifier) char_after(assertion int, direction regexp_ast.Direction) regexp_ast.FirstLookChar {
	mut result := v.a.first_char_after(assertion, direction)
	parent := v.a.node(v.a.parent(assertion))
	if !v.reordering || parent.kind != .alternative {
		return result
	}
	step := if direction == .ltr { -1 } else { 1 }
	for i := parent.elements.index(assertion) + step; i >= 0 && i < parent.elements.len; i += step {
		other := parent.elements[i]
		if !v.a.is_zero_length(other) || v.has_reported(other) {
			break
		}
		look := v.a.first_consumed_char(other, direction).to_look()
		chars := result.char.intersect(look.char)
		result = regexp_ast.FirstLookChar{
			char:  chars
			exact: (result.exact && look.exact) || chars.is_empty()
			edge:  result.edge && look.edge
		}
	}
	return result
}

// has_reported ports hasForbidden.
fn (v &RxnuaVerifier) has_reported(element int) bool {
	for assertion, _ in v.reported {
		if assertion == element || v.a.has_descendant(element, assertion) {
			return true
		}
	}
	return false
}

fn (mut v RxnuaVerifier) verify(assertion int) {
	match v.a.node(assertion).assertion_kind {
		.start, .end { v.verify_edge(assertion) }
		.word { v.verify_word_boundary(assertion) }
		.lookahead, .lookbehind { v.verify_lookaround(assertion) }
	}
}

fn (mut v RxnuaVerifier) verify_edge(assertion int) {
	kind := v.a.node(assertion).assertion_kind
	next := v.char_after(assertion, regexp_ast.direction_of_assertion(kind))
	line_terminator := v.a.env.line_term
	data := {
		'followedOrPreceded': if kind == .end { 'followed' } else { 'preceded' }
	}
	if next.edge {
		if !v.a.flags.multiline {
			if next.char.is_empty() {
				v.report(assertion, 'alwaysAcceptByChar', true, data)
			}
		} else if next.char.is_subset_of(line_terminator) {
			v.report(assertion, 'alwaysAcceptByLineTerminatorOrEdge', true, {
				'followedOrPreceded': data['followedOrPreceded']
				'startOrEnd':         kind.str()
			})
		}
	} else if !v.a.flags.multiline {
		v.report(assertion, 'alwaysRejectByChar', false, data)
	} else if next.char.is_disjoint_with(line_terminator) {
		v.report(assertion, 'alwaysRejectByNonLineTerminator', false, data)
	} else if next.char.is_subset_of(line_terminator) {
		v.report(assertion, 'alwaysAcceptByLineTerminator', true, data)
	}
}

fn (mut v RxnuaVerifier) verify_word_boundary(assertion int) {
	word := v.a.env.word
	next := v.char_after(assertion, .ltr)
	prev := v.char_after(assertion, .rtl)
	next_is_word := next.char.is_subset_of(word) && !next.edge
	prev_is_word := prev.char.is_subset_of(word) && !prev.edge
	next_is_non_word := next.char.is_disjoint_with(word)
	prev_is_non_word := prev.char.is_disjoint_with(word)
	accept := !v.a.node(assertion).negate
	none_data := map[string]string{}
	if prev_is_non_word {
		if next_is_word {
			v.report(assertion, 'alwaysAcceptOrRejectFollowedByWord', accept, none_data)
		}
		if next_is_non_word {
			v.report(assertion, 'alwaysAcceptOrRejectFollowedByNonWord', !accept, none_data)
		}
	}
	if prev_is_word {
		if next_is_non_word {
			v.report(assertion, 'alwaysAcceptOrRejectPrecededByWordFollowedByNonWord', accept, none_data)
		}
		if next_is_word {
			v.report(assertion, 'alwaysAcceptOrRejectPrecededByWordFollowedByWord', !accept, none_data)
		}
	}
}

fn (mut v RxnuaVerifier) verify_lookaround(assertion int) {
	n := v.a.node(assertion)
	if n.alternatives.any(v.a.is_potentially_empty(it)) {
		// It always accepts; regexp/no-empty-lookarounds-assertion reports it.
		return
	}
	direction := regexp_ast.direction_of_assertion(n.assertion_kind)
	after := v.char_after(assertion, direction)
	first := v.a.first_consumed_char_of(n.alternatives, direction).to_look()
	id := if n.negate { 'alwaysForNegativeLookaround' } else { 'alwaysForLookaround' }
	data := {
		'kind': n.assertion_kind.str()
	}
	if after.char.is_disjoint_with(first.char) && !(after.edge && first.edge) {
		v.report(assertion, id, n.negate, data)
	}
	// Only exact when what follows can be nothing else than what the assertion accepts.
	if first.exact && (first.edge || !after.edge) && after.char.is_subset_of(first.char)
		&& rxnua_is_single_character(v.a, assertion, direction) {
		v.report(assertion, id, !n.negate, data)
	}
}

// rxnua_is_single_character ports isSingleCharacterAssertion: the assertion checks one character at
// most.
fn rxnua_is_single_character(a &regexp_ast.Analysis, assertion int, direction regexp_ast.Direction) bool {
	n := a.node(assertion)
	match n.assertion_kind {
		.word { return false }
		.start { return direction == .rtl }
		.end { return direction == .ltr }
		else {}
	}
	if regexp_ast.direction_of_assertion(n.assertion_kind) != direction {
		return false
	}
	for alternative in n.alternatives {
		if !rx_contains_assertions(a, alternative) {
			range := a.length_range(alternative)
			if range.min != 1 || range.max != 1 {
				return false
			}
			continue
		}
		mut consumed := false
		mut asserted := false
		elements := a.node(alternative).elements
		for e in if direction == .ltr { elements } else { elements.reverse() } {
			is_assertion := a.kind(e) == .assertion
			if consumed {
				if is_assertion && rxnua_is_single_character(a, e, direction.invert()) {
					continue
				}
				return false
			}
			if is_assertion && rxnua_is_single_character(a, e, direction) {
				asserted = true
				continue
			}
			if rx_contains_assertions(a, e) {
				return false
			}
			range := a.length_range(e)
			if range.max == 0 {
				continue
			}
			if range.min != 1 || range.max != 1 {
				return false
			}
			consumed = true
		}
		if !consumed && !asserted {
			return false
		}
	}
	return true
}
