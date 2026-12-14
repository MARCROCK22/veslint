module rules

import estree
import regexpp
import time

// Port of the `regexp/prefer-plus-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its fix: a quantifier written `{1,}` instead of `+`.

const regexp_prefer_plus_quantifier_messages = {
	'unexpected': "Unexpected quantifier '{{expr}}'. Use '+' instead."
}

fn (mut c Checker) lint_regexp_prefer_plus_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if event.enter && n.kind == .quantifier && n.min == 1
				&& regexpp.quantifier_is_infinite(n.max) {
				findings << c.rx_quantifier_finding(t, &re, event.node, '+') or { continue }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rx_quantifier_finding is the report of prefer-plus-quantifier, prefer-star-quantifier and
// prefer-question-quantifier: a quantifier that is not written as `expected`; none when it is.
fn (c &Checker) rx_quantifier_finding(t &estree.EsTree, re &RxRegExp, q int, expected string) ?Finding {
	start, end := rx_quantifier_offsets(&re.ast, q)
	text := rx_slice(&re.ast, q, start, end)
	if text == expected {
		return none
	}
	base := re.ast.nodes[q].start
	return rx_with_fix(c.rx_report(t, re, RxRange{base + start, base + end}, 'unexpected', {
		'expr': text
	}), c.rx_fix_replace_quant(t, re, q, expected, none))
}
