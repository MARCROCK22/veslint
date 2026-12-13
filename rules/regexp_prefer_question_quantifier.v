module rules

import time

// Port of the `regexp/prefer-question-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its fixes: a quantifier written `{0,1}` instead of `?`, and a group whose last
// alternative is empty (`(?:a|)`), which can be quantified with `?`.

const regexp_prefer_question_quantifier_messages = {
	'unexpected':      "Unexpected quantifier '{{expr}}'. Use '?' instead."
	'unexpectedGroup': "Unexpected group {{expr}}. Use '{{instead}}' instead."
}

fn (mut c Checker) lint_regexp_prefer_question_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if !event.enter {
				continue
			}
			if n.kind == .quantifier && n.min == 0 && n.max == 1 {
				findings << c.rx_quantifier_finding(t, &re, event.node, '?') or { continue }
				continue
			}
			if n.kind != .group || ast.nodes[n.alternatives[n.alternatives.len - 1]].elements.len > 0 {
				continue
			}
			// The last alternative is empty: the ones before it, without the empty ones at their end.
			mut count := n.alternatives.len - 1
			for count > 0 && ast.nodes[n.alternatives[count - 1]].elements.len == 0 {
				count--
			}
			if count == 0 {
				continue
			}
			instead := '(?:${n.alternatives[..count].map(rx_raw(ast, it)).join('|')})?'
			mut reported := event.node
			parent := ast.nodes[n.parent]
			if parent.kind == .quantifier {
				if !parent.greedy || parent.min != 0 || parent.max != 1 {
					continue
				}
				reported = n.parent
			}
			range := rx_node_range(ast, reported)
			findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpectedGroup', {
				'expr':    rx_mention_node(ast, reported)
				'instead': instead
			}), c.rx_fix_replace_node(t, &re, range, instead))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
