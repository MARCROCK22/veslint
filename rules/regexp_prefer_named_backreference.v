module rules

import time

// Port of the `regexp/prefer-named-backreference` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its fix: a backreference by number to a named capturing group.

const regexp_prefer_named_backreference_messages = {
	'unexpected': 'Unexpected unnamed backreference.'
}

fn (mut c Checker) lint_regexp_prefer_named_backreference(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if !event.enter || n.kind != .backreference || n.ambiguous || n.resolved.len == 0 {
				continue
			}
			name := ast.nodes[n.resolved[0]].name
			if name == '' || rx_raw(ast, event.node).starts_with('\\k<') {
				continue
			}
			range := rx_node_range(ast, event.node)
			findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {}), c.rx_fix_replace_node(t,
				&re, range, '\\k<${name}>'))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
