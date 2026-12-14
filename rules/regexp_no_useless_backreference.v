module rules

import regexp_ast
import time

// Port of the `regexp/no-useless-backreference` rule of eslint-plugin-regexp 3.3.3 (it has no options): a
// backreference that always matches the empty string.

const regexp_no_useless_backreference_messages = {
	'nested':                 'Backreference {{ bref }} will be ignored. It references group {{ group }}{{ otherGroups }} from within that group.'
	'forward':                'Backreference {{ bref }} will be ignored. It references group {{ group }}{{ otherGroups }} which appears later in the pattern.'
	'backward':               'Backreference {{ bref }} will be ignored. It references group {{ group }}{{ otherGroups }} which appears before in the same lookbehind.'
	'disjunctive':            'Backreference {{ bref }} will be ignored. It references group {{ group }}{{ otherGroups }} which is in another alternative.'
	'intoNegativeLookaround': 'Backreference {{ bref }} will be ignored. It references group {{ group }}{{ otherGroups }} which is in a negative lookaround.'
	'empty':                  'Backreference {{ bref }} will be ignored. It references group {{ group }}{{ otherGroups }} which always captures zero characters.'
}

fn (mut c Checker) lint_regexp_no_useless_backreference(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind != .backreference { continue }
			mut ids := []string{}
			for group in n.resolved {
				ids << rxubr_message_id(a, i, group)
			}
			if ids.len == 0 || '' in ids {
				continue
			}
			// The groups in other alternatives are named only when all are.
			all := []int{len: ids.len, init: index}
			same := all.filter(ids[it] != 'disjunctive')
			problems := if same.len > 0 { same } else { all }
			findings << c.rx_report(t, &re, rx_node_range(ast, i), ids[problems[0]], {
				'bref':        rx_mention_node(ast, i)
				'group':       rx_mention_node(ast, n.resolved[problems[0]])
				'otherGroups': match problems.len {
					1 { '' }
					2 { ' and another group' }
					else { ' and other ${problems.len - 1} groups' }
				}
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxubr_message_id ports getUselessMessageId; '' when the backreference is useful.
fn rxubr_message_id(a &regexp_ast.Analysis, back int, group int) string {
	closest := a.closest_ancestor(back, group)
	if closest == group {
		return 'nested'
	}
	if a.kind(closest) != .alternative {
		return 'disjunctive'
	}
	for p := a.parent(group); p >= 0 && p != closest; p = a.parent(p) {
		if a.is_lookaround(p) && a.node(p).negate {
			return 'intoNegativeLookaround'
		}
	}
	direction := a.matching_direction(closest)
	b := a.node(back)
	g := a.node(group)
	if direction == .ltr && b.end <= g.start {
		return 'forward'
	}
	if direction == .rtl && g.end <= b.start {
		return 'backward'
	}
	return if a.is_zero_length(group) { 'empty' } else { '' }
}
