module rules

import time

// Port of the `regexp/no-potentially-useless-backreference` rule of eslint-plugin-regexp 3.3.3 (it has no
// options): a backreference that some paths reach without going through its group.

const regexp_no_potentially_useless_backreference_messages = {
	'potentiallyUselessBackreference': 'Some paths leading to the backreference do not go through the referenced capturing group or the captured text might be reset before reaching the backreference.'
}

fn (mut c Checker) lint_regexp_no_potentially_useless_backreference(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if !a.is_empty_backreference(i) && !a.is_strict_backreference(i) {
				findings << c.rx_report(t, &re, rx_node_range(ast, i), 'potentiallyUselessBackreference', {})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
