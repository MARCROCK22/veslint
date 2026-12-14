module rules

import json2
import refa
import regexp_ast
import time

// Port of the `regexp/no-misleading-capturing-group` rule of eslint-plugin-regexp 3.3.3 with its option
// (`reportBacktrackingEnds`) and its suggestions: a capturing group that starts with a quantifier that
// never matches anything (what is before the group already did), or ends with one that can give
// characters to what comes after the group.

const regexp_no_misleading_capturing_group_messages = {
	'removeQuant':         '{{quant}} can be removed because it is already included by {{cause}}. This makes the capturing group misleading, because it actually captures less text than its pattern suggests.'
	'replaceQuant':        '{{quant}} can be replaced with {{fix}} because of {{cause}}. This makes the capturing group misleading, because it actually captures less text than its pattern suggests.'
	'suggestionRemove':    'Remove {{quant}}.'
	'suggestionReplace':   'Replace {{quant}} with {{fix}}.'
	'nonAtomic':           'The quantifier {{quant}} is not atomic for the characters {{chars}}, so it might capture fewer characters than expected. This makes the capturing group misleading, because the quantifier will capture fewer characters than its pattern suggests in some edge cases.'
	'suggestionNonAtomic': 'Make the quantifier atomic by adding {{fix}}. Careful! This is going to change the behavior of the regex in some edge cases.'
	'trading':             'The quantifier {{quant}} can exchange characters ({{chars}}) with {{other}}. This makes the capturing group misleading, because the quantifier will capture fewer characters than its pattern suggests.'
}

// rxmcg_options is the option `reportBacktrackingEnds`.
fn rxmcg_options(options []json2.Any) !bool {
	o := option_object(regexp_no_misleading_capturing_group, options, ['reportBacktrackingEnds'])!
	return 'reportBacktrackingEnds' !in o.values || o.bool_value('reportBacktrackingEnds')!
}

fn (mut c Checker) lint_regexp_no_misleading_capturing_group(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	backtracking_ends := rxmcg_options(c.rule_options(regexp_no_misleading_capturing_group))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		mut parser := c.rx_parser(a)
		for event in ast.visit_events() {
			i := event.node
			n := ast.nodes[i]
			if event.enter || n.kind != .capturing_group {
				continue
			}
			direction := a.matching_direction(i)
			mut starts := []int{}
			rxmcg_start_quantifiers(a, n.alternatives, direction, mut starts)
			for q in starts {
				dependencies := rx_can_simplify_quantifier(a, mut parser, q) or { break }
				cause := rx_join_english_list(dependencies.map(rx_mention_node(ast, it)))
				replacement, fix := c.rx_fix_simplify_quantifier(t, &re, a, q, dependencies)
				removes := ast.nodes[q].min == 0
				mut data := {
					'quant': rx_mention_node(ast, q)
				}
				if !removes {
					data['fix'] = rx_mention(replacement)
				}
				mut suggestions := []Suggestion{}
				if !removes || !a.contains_capturing_group(q) {
					if s := rx_suggestion(if removes {
						'suggestionRemove'
					} else {
						'suggestionReplace'
					},
						data.clone(), fix)
					{
						suggestions << s
					}
				}
				data['cause'] = cause
				findings << Finding{
					...c.rx_report(t, &re, rx_node_range(ast, q), if removes {
						'removeQuant'
					} else {
						'replaceQuant'
					}, data)
					suggestions: suggestions
				}
			}
			if !backtracking_ends {
				continue
			}
			mut ends := []int{}
			rxmcg_start_quantifiers(a, n.alternatives, direction.invert(), mut ends)
			for q in ends {
				quantifier := ast.nodes[q]
				if !quantifier.greedy || quantifier.min == quantifier.max {
					continue
				}
				chars := rxmcg_single_repeated_char(a, q)
				if chars.is_empty() {
					continue
				}
				for trader in rxmcg_trading_quantifiers_after(a, q, chars, direction) {
					other := ast.nodes[trader.quant]
					if a.has_descendant(i, trader.quant) || other.min < 1
						|| a.is_potentially_zero_length(other.element) {
						continue
					}
					findings << c.rx_report(t, &re, rx_node_range(ast, q), 'trading', {
						'quant': rx_mention_node(ast, q)
						'other': rx_mention_node(ast, trader.quant)
						'chars': c.rx_set_source(trader.intersection, re.flags) or { '' }
					})
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxmcg_start_quantifiers ports getStartQuantifiers: the quantifiers that the alternatives start with.
fn rxmcg_start_quantifiers(a &regexp_ast.Analysis, alternatives []int, direction regexp_ast.Direction, mut out []int) {
	for alternative in alternatives {
		list := a.node(alternative).elements
		elements := if direction == .ltr { list } else { list.reverse() }
		for e in elements {
			if a.is_empty(e) {
				continue
			}
			rxmcg_element_start_quantifiers(a, e, direction, mut out)
			break
		}
	}
}

fn rxmcg_element_start_quantifiers(a &regexp_ast.Analysis, element int, direction regexp_ast.Direction, mut out []int) {
	n := a.node(element)
	if n.kind == .group {
		rxmcg_start_quantifiers(a, n.alternatives, direction, mut out)
	} else if n.kind == .quantifier {
		out << element
		if n.max == 1 {
			rxmcg_element_start_quantifiers(a, n.element, direction, mut out)
		}
	}
}

// rxmcg_single_repeated_char ports getSingleRepeatedChar: the characters c for which the element
// matches a string of only c.
fn rxmcg_single_repeated_char(a &regexp_ast.Analysis, element int) &refa.CharSet {
	n := a.node(element)
	match n.kind {
		.alternative {
			return rxmcg_intersection(a, n.elements.map(rxmcg_single_repeated_char(a, it)))
		}
		.character, .character_class, .character_set, .expression_character_class {
			set := a.to_unicode_set(element)
			if set.accept.is_empty() {
				return set.chars
			}
			return a.env.empty().union_all(set.word_sets().map(rxmcg_intersection(a, it)))
		}
		.capturing_group, .group {
			return a.env.empty().union_all(n.alternatives.map(rxmcg_single_repeated_char(a, it)))
		}
		.quantifier {
			return if n.max == 0 { a.env.empty() } else { rxmcg_single_repeated_char(a, n.element) }
		}
		else {
			return a.env.empty()
		}
	}
}

// rxmcg_intersection is the intersection of the sets; nothing without sets.
fn rxmcg_intersection(a &regexp_ast.Analysis, sets []&refa.CharSet) &refa.CharSet {
	if sets.len == 0 {
		return a.env.empty()
	}
	mut total := sets[0]
	for set in sets[1..] {
		total = total.intersect(set)
	}
	return total
}

struct RxmcgTrader {
	quant        int
	intersection &refa.CharSet
}

@[heap]
struct RxmcgTraders {
mut:
	items []RxmcgTrader
}

// rxmcg_trading_quantifiers_after ports getTradingQuantifiersAfter.
fn rxmcg_trading_quantifiers_after(a &regexp_ast.Analysis, start int, chars &refa.CharSet, direction regexp_ast.Direction) []RxmcgTrader {
	mut results := &RxmcgTraders{}
	regexp_ast.follow_paths[&refa.CharSet](a, start, false, chars, regexp_ast.FollowOps[&refa.CharSet]{
		join:           fn [a] (states []&refa.CharSet, _ regexp_ast.Direction) &refa.CharSet {
			return a.env.empty().union_all(states)
		}
		continue_after: fn (_ int, state &refa.CharSet, _ regexp_ast.Direction) bool {
			return !state.is_empty()
		}
		continue_into:  fn [a] (element int, state &refa.CharSet, _ regexp_ast.Direction) bool {
			return a.kind(element) != .assertion && !state.is_empty()
		}
		leave:          fn [a] (element int, state &refa.CharSet, _ regexp_ast.Direction) &refa.CharSet {
			return if a.kind(element) in [.capturing_group, .group, .quantifier] {
				state
			} else {
				state.intersect(rxmcg_single_repeated_char(a, element))
			}
		}
		enter:          fn [a, mut results] (element int, state &refa.CharSet, _ regexp_ast.Direction) &refa.CharSet {
			n := a.node(element)
			if n.kind == .quantifier && n.min != n.max {
				intersection := rxmcg_single_repeated_char(a, element).intersect(state)
				if !intersection.is_empty() {
					results.items << RxmcgTrader{element, intersection}
				}
			}
			return state
		}
	}, direction)
	return results.items
}
