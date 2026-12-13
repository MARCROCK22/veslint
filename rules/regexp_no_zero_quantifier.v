module rules

import time

// Port of the `regexp/no-zero-quantifier` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// suggestion: a quantifier whose maximum is zero.

const regexp_no_zero_quantifier_messages = {
	'unexpected':         'Unexpected zero quantifier. The quantifier and its quantified element can be removed without affecting the pattern.'
	'withCapturingGroup': 'Unexpected zero quantifier. The quantifier and its quantified element do not affecting the pattern. Try to remove the elements but be careful because it contains at least one capturing group.'
	'remove':             'Remove this zero quantifier.'
}

fn (mut c Checker) lint_regexp_no_zero_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.max != 0 {
				continue
			}
			range := rx_node_range(ast, i)
			if a.contains_capturing_group(i) {
				findings << c.rx_report(t, &re, range, 'withCapturingGroup', {})
				continue
			}
			mut suggestions := []Suggestion{}
			if ast.raw16(ast.root) == ast.raw16(i) {
				suggestions << rx_suggestion('remove', {}, c.rx_fix_replace_node(t, &re, range, '(?:)')) or { Suggestion{} }
			} else if rx_can_unwrapped(ast, i, '') {
				suggestions << rx_suggestion('remove', {}, c.rx_fix_replace_node(t, &re, range, '')) or { Suggestion{} }
			}
			findings << Finding{
				...c.rx_report(t, &re, range, 'unexpected', {})
				suggestions: suggestions.filter(it.message_id != '')
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
