module rules

import time

// Port of the `regexp/prefer-unicode-codepoint-escapes` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its fix: with the `u` or `v` flag, a character written as the two unicode escapes of
// its surrogate pair (`\ud83d\udc4d` instead of `\u{1f44d}`).

const regexp_prefer_unicode_codepoint_escapes_messages = {
	'disallowSurrogatePair': 'Use Unicode codepoint escapes instead of Unicode escapes using surrogate pairs.'
}

fn (mut c Checker) lint_regexp_prefer_unicode_codepoint_escapes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if !re.flags.unicode && !re.flags.unicode_sets {
			continue
		}
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if !event.enter || n.kind != .character || n.value < 0x10000 {
				continue
			}
			raw := rx_raw(ast, event.node)
			if raw.len != 12 || !rx_is_unicode_escape(raw[..6]) || !rx_is_unicode_escape(raw[6..]) {
				continue
			}
			hex := n.value.hex()
			text := if raw.contains_any('ABCDEF') { hex.to_upper() } else { hex }
			range := rx_node_range(ast, event.node)
			findings << rx_with_fix(c.rx_report(t, &re, range, 'disallowSurrogatePair', {}),
				c.rx_fix_replace_node(t, &re, range, '\\u{${text}}'))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
