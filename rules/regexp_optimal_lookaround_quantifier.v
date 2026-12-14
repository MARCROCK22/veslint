module rules

import regexp_ast
import time

// Port of the `regexp/optimal-lookaround-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its suggestion: a quantifier at the end of a lookahead, or at the start of a
// lookbehind, that can match more than its minimum.

const regexp_optimal_lookaround_quantifier_messages = {
	'remove':         'The quantified expression {{expr}} at the {{endOrStart}} of the expression tree should only be matched a constant number of times. The expression can be removed without affecting the lookaround.'
	'replacedWith':   'The quantified expression {{expr}} at the {{endOrStart}} of the expression tree should only be matched a constant number of times. The expression can be replaced with {{replacer}} without affecting the lookaround.'
	'suggestRemove':  'Remove the expression.'
	'suggestReplace': 'Replace the expression with {{replacer}}.'
}

fn (mut c Checker) lint_regexp_optimal_lookaround_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind != .assertion { continue }
			if !a.is_lookaround(i) {
				continue
			}
			ahead := n.assertion_kind == .lookahead
			mut quantifiers := []int{}
			rxolq_invalid_quantifiers(a, n.alternatives, ahead, mut quantifiers)
			for q in quantifiers {
				quantifier := ast.nodes[q]
				element := rx_raw(ast, quantifier.element)
				min := rx_js_number(quantifier.min)
				text := if quantifier.min == 0 {
					''
				} else if quantifier.min == 1 {
					element
				} else {
					'${element}{${min}}'
				}
				replacer := if quantifier.min == 0 {
					''
				} else if quantifier.min == 1 {
					"'${element}' (no quantifier)"
				} else {
					"'${text}'"
				}
				range := rx_node_range(ast, q)
				mut suggestions := []Suggestion{}
				if s := rx_suggestion(if quantifier.min == 0 {
					'suggestRemove'
				} else {
					'suggestReplace'
				}, {
					'replacer': replacer
				}, c.rx_fix_replace_node(t, &re, range, text))
				{
					suggestions << s
				}
				findings << Finding{
					...c.rx_report(t, &re, range, if quantifier.min == 0 {
						'remove'
					} else {
						'replacedWith'
					}, {
						'expr':       rx_mention_node(ast, q)
						'endOrStart': if ahead { 'end' } else { 'start' }
						'replacer':   replacer
					})
					suggestions: suggestions
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxolq_invalid_quantifiers ports extractInvalidQuantifiers.
fn rxolq_invalid_quantifiers(a &regexp_ast.Analysis, alternatives []int, ahead bool, mut out []int) {
	for alternative in alternatives {
		elements := a.node(alternative).elements
		if elements.len == 0 {
			continue
		}
		last := if ahead { elements.last() } else { elements[0] }
		n := a.node(last)
		if n.kind == .quantifier {
			// What a group inside it captures would change.
			if n.min != n.max && !a.contains_capturing_group(n.element) {
				out << last
			}
		} else if n.kind == .group {
			rxolq_invalid_quantifiers(a, n.alternatives, ahead, mut out)
		}
	}
}
