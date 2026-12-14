module rules

import time

// Port of the `regexp/prefer-named-capture-group` rule of eslint-plugin-regexp 3.3.3 (it has no
// options): a capturing group without a name.

const regexp_prefer_named_capture_group_messages = {
	'required': 'Capture group {{group}} should be converted to a named or non-capturing group.'
}

fn (mut c Checker) lint_regexp_prefer_named_capture_group(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if event.enter && n.kind == .capturing_group && !n.has_name {
				findings << c.rx_report(t, &re, rx_node_range(ast, event.node), 'required', {
					'group': rx_mention_node(ast, event.node)
				})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
