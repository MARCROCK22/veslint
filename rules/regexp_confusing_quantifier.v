module rules

import time

// Port of the `regexp/confusing-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no options): a
// quantifier whose minimum is not zero, of an element that can match the empty string.

const regexp_confusing_quantifier_messages = {
	'confusing': 'This quantifier is confusing because its minimum is {{min}} but it can match the empty string. Maybe replace it with `{{proposal}}` to reflect that it can match the empty string?'
}

fn (mut c Checker) lint_regexp_confusing_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind != .quantifier { continue }
			if n.min == 0 || !a.is_potentially_empty(n.element) {
				continue
			}
			start, end := rx_quantifier_offsets(ast, i)
			findings << c.rx_report(t, &re, RxRange{n.start + start, n.start + end}, 'confusing', {
				'min':      rx_js_number(n.min)
				'proposal': rx_quant_to_string(RxQuant{
					max:        n.max
					greedy:     n.greedy
					has_greedy: true
				}) or { '' }
			})
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
