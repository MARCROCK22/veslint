module rules

import regexpp
import time

// Port of the `regexp/prefer-star-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its fix: a quantifier written `{0,}` instead of `*`.

const regexp_prefer_star_quantifier_messages = {
	'unexpected': "Unexpected quantifier '{{expr}}'. Use '*' instead."
}

fn (mut c Checker) lint_regexp_prefer_star_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if event.enter && n.kind == .quantifier && n.min == 0
				&& regexpp.quantifier_is_infinite(n.max) {
				findings << c.rx_quantifier_finding(t, &re, event.node, '*') or { continue }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
