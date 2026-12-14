module rules

import time

// Port of the `regexp/no-useless-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no options), with
// its fix and its suggestion: `{1}`, and the quantifiers of elements that consume no characters.

const regexp_no_useless_quantifier_messages = {
	'constOne':          'Unexpected useless quantifier.'
	'empty':             "Unexpected useless quantifier. The quantified element doesn't consume or assert characters."
	'emptyQuestionMark': 'Unexpected useless quantifier. The quantified element can already accept the empty string, so this quantifier is redundant.'
	'zeroLength':        "Unexpected useless quantifier. The quantified element doesn't consume characters."
	'remove':            "Remove the '{{quant}}' quantifier."
}

fn (mut c Checker) lint_regexp_no_useless_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			id := if n.min == 1 && n.max == 1 {
				'constOne'
			} else if a.is_empty(n.element) {
				'empty'
			} else if n.min == 0 && n.max == 1 && n.greedy && a.is_potentially_empty(n.element) {
				'emptyQuestionMark'
			} else if n.min >= 1 && a.is_zero_length(n.element) {
				'zeroLength'
			} else {
				continue
			}
			range := rx_node_range(ast, i)
			report := c.rx_report(t, &re, range, id, {})
			text := rx_raw(ast, n.element)
			if !rx_can_unwrapped(ast, i, text) {
				findings << report
				continue
			}
			fix := c.rx_fix_replace_node(t, &re, range, text)
			if id == 'constOne' {
				findings << rx_with_fix(report, fix)
				continue
			}
			mut suggestions := []Suggestion{}
			if s := rx_suggestion('remove', {
				'quant': ast.slice(ast.nodes[n.element].end, n.end)
			}, fix)
			{
				suggestions << s
			}
			findings << Finding{
				...report
				suggestions: suggestions
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
