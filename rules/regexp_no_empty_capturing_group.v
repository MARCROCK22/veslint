module rules

import time

// Port of the `regexp/no-empty-capturing-group` rule of eslint-plugin-regexp 3.3.3 (it has no options): a
// capturing group that consumes no characters.

const regexp_no_empty_capturing_group_messages = {
	'unexpected': 'Unexpected capture empty.'
}

fn (mut c Checker) lint_regexp_no_empty_capturing_group(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind != .capturing_group { continue }
			if a.is_zero_length(i) {
				findings << c.rx_report(t, &re, rx_node_range(ast, i), 'unexpected', {})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
