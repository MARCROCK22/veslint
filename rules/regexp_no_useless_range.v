module rules

import regexpp
import time

// Port of the `regexp/no-useless-range` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix: a character class range of one character or of two that follow each other.

const regexp_no_useless_range_messages = {
	'unexpected': 'Unexpected unnecessary character ranges. The hyphen is unnecessary.'
}

fn (mut c Checker) lint_regexp_no_useless_range(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if !event.enter || n.kind != .character_class_range {
				continue
			}
			min := ast.nodes[n.min_char].value
			max := ast.nodes[n.max_char].value
			if min != max && min + 1 != max {
				continue
			}
			range := rx_node_range(ast, event.node)
			mut finding := c.rx_report(t, &re, range, 'unexpected', {})
			if text := rxnur_replacement(ast, event.node) {
				finding = rx_with_fix(finding, c.rx_fix_replace_node(t, &re, range, text))
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnur_replacement is the text of the fix: the characters of the range; none after an incomplete
// escape sequence.
fn rxnur_replacement(ast &regexpp.Ast, range int) ?string {
	n := ast.nodes[range]
	parent := ast.nodes[n.parent]
	before := rx_slice(ast, n.parent, 0, n.start - parent.start)
	after := rx_slice(ast, n.parent, n.end - parent.start, parent.end - parent.start)
	if rx_test('\\\\(?:x[\\dA-Fa-f]?|u[\\dA-Fa-f]{0,3})?$', before) {
		return none
	}
	mut text := rx_raw(ast, n.min_char)
	if ast.nodes[n.min_char].value < ast.nodes[n.max_char].value {
		max_raw := rx_raw(ast, n.max_char)
		// This `-` might be read as a range operator now: /[,--b]/ -> /[,\-b]/
		text += if max_raw == '-' { '\\-' } else { max_raw }
	}
	if after.starts_with('-') {
		// So might the next one: /[a-a-z]/ -> /[a\-z]/
		text += '\\'
	}
	return text
}
