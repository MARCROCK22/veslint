module rules

import json2
import math
import refa
import regexp_ast
import scslre
import time

// Port of the `regexp/no-super-linear-move` rule of eslint-plugin-regexp 3.3.3 with its options (`report`,
// `ignoreSticky` and `ignorePartial`): the quantifiers that make the search of a pattern quadratic,
// found by scslre and by the quantifiers that a match can start with.

const regexp_no_super_linear_move_messages = {
	'unexpected': 'Any attack string {{attack}} plus some rejecting suffix will cause quadratic runtime because of this quantifier.'
}

struct RxslmOptions {
	uncertain      bool
	ignore_sticky  bool = true
	ignore_partial bool = true
}

fn rxslm_options(options []json2.Any) !RxslmOptions {
	o := option_object(regexp_no_super_linear_move, options, ['report', 'ignoreSticky', 'ignorePartial'])!
	return RxslmOptions{
		uncertain:      o.string_value('report', ['certain', 'potential'])! == 'potential'
		ignore_sticky:  'ignoreSticky' !in o.values || o.bool_value('ignoreSticky')!
		ignore_partial: 'ignorePartial' !in o.values || o.bool_value('ignorePartial')!
	}
}

fn (mut c Checker) lint_regexp_no_super_linear_move(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := rxslm_options(c.rule_options(regexp_no_super_linear_move))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		if options.ignore_sticky && re.flags.sticky {
			continue
		}
		usage := c.rx_usage_of_pattern(root, t, re.regexp_node)
		if options.ignore_partial && usage == .partial {
			continue
		}
		suffix := options.uncertain && usage != .whole
		// The libraries read the pattern without its `y` flag.
		mut tables := c.rx_tables()
		mut search := regexp_ast.new_analysis(ast, refa.Flags{
			...re.flags.refa_flags()
			sticky: false
		}, mut tables)
		mut quantifiers := map[int]string{}
		rxslm_simple_reports(mut search, suffix, mut tables, mut quantifiers)
		for report in scslre.analyse(search,
			no_trade:                true
			no_self:                 true
			assume_rejecting_suffix: suffix
		) {
			if report.start !in quantifiers {
				quantifiers[report.start] = c.rx_attack(report.characters, re.flags)
			}
		}
		for q, attack in quantifiers {
			findings << c.rx_report(t, &re, rx_node_range(ast, q), 'unexpected', {
				'attack': attack
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxslm_simple_reports ports getSimpleReports: the quantifiers with their attack strings.
fn rxslm_simple_reports(mut a regexp_ast.Analysis, suffix bool, mut tables refa.Tables, mut out map[int]string) {
	mut reachable := []int{}
	rxslm_reachable(a, a.ast.root, mut reachable)
	mut parser := refa.new_parser(a.ast, a.flags, mut tables)
	for q in reachable {
		n := a.node(q)
		if !math.is_inf(n.max, 1) || a.kind(n.element) in [.assertion, .backreference] {
			continue
		}
		mut e := parser.parse_element(n.element, assertions: .parse, backreferences: .disable) or {
			continue
		}
		refa.transform(refa.simplify, mut e) or { continue }
		refa.transform([.inline, .remove_dead_branches, .replace_assertions], mut e) or { continue }
		if e.alternatives.len == 0 || !e.some_node(fn (n &refa.Node) bool {
			return n.kind == .character_class
		}) {
			continue
		}
		if !suffix {
			after := a.first_consumed_char_after(q, a.matching_direction(q))
			if after.empty && after.look.char.is_all() {
				continue
			}
		}
		source := refa.to_source_without_flags(refa.new_quantifier(1, math.inf(1), false,
			e.alternatives), mut tables) or { continue }
		if q !in out {
			out[q] = '/${source}/${if a.flags.ignore_case { 'i' } else { '' }}'
		}
	}
}

// rxslm_reachable ports findReachableQuantifiers: the quantifiers that a match can start with.
fn rxslm_reachable(a &regexp_ast.Analysis, node int, mut out []int) {
	n := a.node(node)
	match n.kind {
		.capturing_group, .group, .pattern, .assertion {
			for alternative in n.alternatives {
				rxslm_reachable(a, alternative, mut out)
			}
		}
		.quantifier {
			out << node
		}
		.alternative {
			elements := if a.matching_direction(node) == .ltr {
				n.elements
			} else {
				n.elements.reverse()
			}
			for element in elements {
				rxslm_reachable(a, element, mut out)
				if !a.is_potentially_empty(element) {
					break
				}
			}
		}
		else {}
	}
}
