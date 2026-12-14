module rules

import time

// Port of the `regexp/no-useless-lazy` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix: a lazy quantifier of a constant number of times, or one whose element never matches what
// comes after it.

const regexp_no_useless_lazy_messages = {
	'constant':   'Unexpected non-greedy constant quantifier.'
	'possessive': "Unexpected non-greedy constant quantifier. The quantifier is effectively possessive, so it doesn't matter whether it is greedy or not."
}

fn (mut c Checker) lint_regexp_no_useless_lazy(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		mut a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind != .quantifier { continue }
			if n.greedy {
				continue
			}
			mut id := 'constant'
			if n.min != n.max {
				direction := a.matching_direction(i)
				first := a.first_consumed_char(n.element, direction)
				if first.empty || !first.char.is_disjoint_with(a.first_char_after(i, direction).char) {
					continue
				}
				id = 'possessive'
			}
			range := RxRange{n.end - 1, n.end}
			findings << rx_with_fix(c.rx_report(t, &re, range, id, {}), c.rx_fix_remove_range(t, &re,
				range))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
