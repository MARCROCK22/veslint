module rules

import time

// Port of the `regexp/no-useless-two-nums-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its fix: a quantifier `{n,m}` with the same two numbers.

const regexp_no_useless_two_nums_quantifier_messages = {
	'unexpected': "Unexpected quantifier '{{expr}}'."
}

fn (mut c Checker) lint_regexp_no_useless_two_nums_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	regexps := c.rx_regexps(root, abs_path)
	t := c.es_tree(root, abs_path) or { return findings }
	for re in regexps {
		if re.kind !in [.literal, .source] {
			continue
		}
		stats.checked++
		ast := &re.ast
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if !event.enter || n.kind != .quantifier || n.min != n.max {
				continue
			}
			start, end := rx_quantifier_offsets(ast, event.node)
			text := rx_slice(ast, event.node, start, end)
			if !text.starts_with('{') || !text.contains(',') || text.ends_with(',}') {
				// Not /^\{\d+,\d+\}$/.
				continue
			}
			findings << rx_with_fix(c.rx_report(t, &re, RxRange{n.start + start, n.start + end},
				'unexpected', {
					'expr': text
				}), c.rx_fix_replace_quant(t, &re, event.node, '{${js_number_to_string(n.min)}}',
				none))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
