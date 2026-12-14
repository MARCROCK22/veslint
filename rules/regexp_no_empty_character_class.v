module rules

import time

// Port of the `regexp/no-empty-character-class` rule of eslint-plugin-regexp 3.3.3 (it has no options): a
// character class that matches no characters.

const regexp_no_empty_character_class_messages = {
	'empty':          'This character class matches no characters because it is empty.'
	'cannotMatchAny': 'This character class cannot match any characters.'
}

fn (mut c Checker) lint_regexp_no_empty_character_class(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind !in [.character_class, .expression_character_class] { continue }
			if a.matches_no_characters(i) {
				id := if n.kind == .character_class && n.elements.len == 0 {
					'empty'
				} else {
					'cannotMatchAny'
				}
				findings << c.rx_report(t, &re, rx_node_range(ast, i), id, {})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
