module rules

import time

// Port of the `regexp/no-empty-lookarounds-assertion` rule of eslint-plugin-regexp 3.3.3 (it has no
// options): a lookahead or lookbehind that can match the empty string.

const regexp_no_empty_lookarounds_assertion_messages = {
	'unexpected': 'Unexpected empty {{kind}}. It will trivially {{result}} all inputs.'
}

fn (mut c Checker) lint_regexp_no_empty_lookarounds_assertion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind != .assertion { continue }
			if a.is_lookaround(i) && n.alternatives.any(a.is_potentially_empty(it)) {
				findings << c.rx_report(t, &re, rx_node_range(ast, i), 'unexpected', {
					'kind':   n.assertion_kind.str()
					'result': if n.negate { 'reject' } else { 'accept' }
				})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
