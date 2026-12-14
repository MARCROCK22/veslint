module rules

import estree
import regexp_ast
import time

// Port of the `regexp/no-contradiction-with-assertion` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its suggestions: the alternatives and the quantifiers that an assertion beside them
// makes impossible to enter, or impossible to skip.

const regexp_no_contradiction_with_assertion_messages = {
	'alternative':           'The alternative {{ alt }} can never be entered because it contradicts with the assertion {{ assertion }}. Either change the alternative or assertion to resolve the contradiction.'
	'cannotEnterQuantifier': 'The quantifier {{ quant }} can never be entered because its element contradicts with the assertion {{ assertion }}. Change or remove the quantifier or change the assertion to resolve the contradiction.'
	'alwaysEnterQuantifier': 'The quantifier {{ quant }} is always entered despite having a minimum of 0. This is because the assertion {{ assertion }} contradicts with the element(s) after the quantifier. Either set the minimum to 1 ({{ newQuant }}) or change the assertion.'
	'removeQuantifier':      'Remove the quantifier.'
	'changeQuantifier':      'Change the quantifier to {{ newQuant }}.'
}

fn (mut c Checker) lint_regexp_no_contradiction_with_assertion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		mut a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter || ast.nodes[event.node].kind != .assertion {
				continue
			}
			for direction in [regexp_ast.Direction.ltr, .rtl] {
				if rxcwa_is_trivial(mut a, event.node, direction) {
					continue
				}
				mut finder := RxcwaFinder{
					c:         c
					t:         t
					re:        &re
					a:         a
					assertion: event.node
					look:      a.first_consumed_char(event.node, direction).to_look()
					direction: direction
				}
				for element in rxcwa_next_elements(a, event.node, direction) {
					if finder.find(element) {
						break
					}
				}
				findings << finder.findings
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxcwa_is_trivial ports isTrivialAssertion.
fn rxcwa_is_trivial(mut a regexp_ast.Analysis, assertion int, direction regexp_ast.Direction) bool {
	n := a.node(assertion)
	if n.assertion_kind != .word && regexp_ast.direction_of_assertion(n.assertion_kind) != direction {
		// It asserts nothing in this direction.
		return true
	}
	if a.is_lookaround(assertion) && n.alternatives.any(a.is_potentially_empty(it)) {
		return true
	}
	look := a.first_consumed_char(assertion, direction).to_look()
	if look.char.is_empty() || look.char.is_all() {
		return true
	}
	after := a.first_char_after(assertion, direction)
	return !after.edge && ((look.exact && look.char.is_superset_of(after.char))
		|| look.char.is_disjoint_with(after.char))
}

// rxcwa_next_elements ports getNextElements: the elements that come after the assertion, up to the
// first one that consumes characters.
fn rxcwa_next_elements(a &regexp_ast.Analysis, start int, direction regexp_ast.Direction) []int {
	mut out := []int{}
	mut element := start
	for {
		parent := a.parent(element)
		p := a.node(parent)
		if p.kind == .quantifier {
			if p.max != 1 {
				return out
			}
			element = parent
			continue
		}
		if p.kind != .alternative {
			return out
		}
		step := if direction == .ltr { 1 } else { -1 }
		for i := p.elements.index(element) + step; i >= 0 && i < p.elements.len; i += step {
			out << p.elements[i]
			if !a.is_zero_length(p.elements[i]) {
				return out
			}
		}
		g := a.node(p.parent)
		if g.alternatives.len == 1 && (g.kind in [.group, .capturing_group]
			|| (g.kind == .assertion
				&& regexp_ast.direction_of_assertion(g.assertion_kind) != direction)) {
			element = p.parent
			continue
		}
		return out
	}
	return out
}

struct RxcwaFinder {
	c         &Checker
	t         &estree.EsTree
	re        &RxRegExp
	assertion int
	look      regexp_ast.FirstLookChar
	direction regexp_ast.Direction
mut:
	a        &regexp_ast.Analysis
	findings []Finding
}

// find ports tryFindContradictionIn.
fn (mut f RxcwaFinder) find(element int) bool {
	n := f.a.node(element)
	if n.kind == .quantifier && f.contradicts_quantifier(element) {
		return true
	}
	if n.kind in [.capturing_group, .group] {
		mut some := false
		for alternative in n.alternatives {
			if f.find_in_alternative(alternative) {
				some = true
			}
		}
		return some
	}
	if n.kind == .quantifier && n.max == 1 {
		return f.find(n.element)
	}
	if f.a.is_lookaround(element)
		&& regexp_ast.direction_of_assertion(n.assertion_kind) == f.direction {
		// What comes after it can be anything: its contradictions are reported, and it goes on.
		for alternative in n.alternatives {
			f.find_in_alternative(alternative)
		}
	}
	return false
}

// find_in_alternative ports tryFindContradictionInAlternative.
fn (mut f RxcwaFinder) find_in_alternative(alternative int) bool {
	if f.contradicts_alternative(alternative) {
		return true
	}
	if f.direction == .rtl {
		// The rule starts after the last element, so it looks at none.
		return false
	}
	for element in f.a.node(alternative).elements {
		if f.find(element) {
			return true
		}
		if !f.a.is_zero_length(element) {
			break
		}
	}
	return false
}

fn rxcwa_disjoint(x regexp_ast.FirstLookChar, y regexp_ast.FirstLookChar) bool {
	return !(x.edge && y.edge) && x.char.is_disjoint_with(y.char)
}

fn (mut f RxcwaFinder) contradicts_alternative(alternative int) bool {
	consumed := rx_first_consumed_char_plus_after(mut f.a, alternative, f.direction)
	if !rxcwa_disjoint(f.look, consumed.to_look()) {
		return false
	}
	ast := f.a.ast
	f.findings << f.c.rx_report(f.t, f.re, rx_node_range(ast, alternative), 'alternative', {
		'assertion': rx_mention_node(ast, f.assertion)
		'alt':       rx_mention_node(ast, alternative)
	})
	return true
}

fn (mut f RxcwaFinder) contradicts_quantifier(quant int) bool {
	ast := f.a.ast
	n := f.a.node(quant)
	if n.max == 0 || n.min != 0 {
		return false
	}
	range := rx_node_range(ast, quant)
	look := f.a.first_consumed_char(n.element, f.direction).to_look()
	if rxcwa_disjoint(f.look, look) {
		mut suggestions := []Suggestion{}
		if s := rx_suggestion('removeQuantifier', {}, f.c.rx_fix_replace_node(f.t, f.re, range, '')) {
			suggestions << s
		}
		f.findings << Finding{
			...f.c.rx_report(f.t, f.re, range, 'cannotEnterQuantifier', {
				'assertion': rx_mention_node(ast, f.assertion)
				'quant':     rx_mention_node(ast, quant)
			})
			suggestions: suggestions
		}
		return true
	}
	if rxcwa_disjoint(f.look, f.a.first_char_after(quant, f.direction)) {
		data := {
			'newQuant': rx_quant_to_string(RxQuant{
				min:        1
				max:        n.max
				greedy:     n.greedy
				has_greedy: true
			}) or { '' }
		}
		mut suggestions := []Suggestion{}
		if s := rx_suggestion('changeQuantifier', data, f.c.rx_fix_replace_quant(f.t, f.re, quant, '', RxQuant{
			min: 1
			max: n.max
		}))
		{
			suggestions << s
		}
		f.findings << Finding{
			...f.c.rx_report(f.t, f.re, range, 'alwaysEnterQuantifier', {
				'assertion': rx_mention_node(ast, f.assertion)
				'quant':     rx_mention_node(ast, quant)
				'newQuant':  data['newQuant']
			})
			suggestions: suggestions
		}
		return true
	}
	return false
}
