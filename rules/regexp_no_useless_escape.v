module rules

import regexpp
import time

// Port of the `regexp/no-useless-escape` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix (none for a character that might begin an escape sequence: `u x k p P`, and `q` in a character
// class): a character escaped without need, in a character class or out of it.

const regexp_no_useless_escape_messages = {
	'unnecessary': 'Unnecessary escape character: \\{{character}}.'
}

// The characters REGEX_ESCAPES, REGEX_CHAR_CLASS_ESCAPES and REGEX_CLASS_SET_CHAR_CLASS_ESCAPE allow to
// escape.
const rxnue_escapes = '\\/^.$*+?[]{}|()'
const rxnue_class_escapes = '\\]-'
const rxnue_class_set_escapes = '\\/[]{}|()-'

fn (mut c Checker) lint_regexp_no_useless_escape(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		pattern := re.source.value
		// The character classes the current node is in, the innermost last.
		mut classes := []int{}
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if n.kind in [.character_class, .expression_character_class] {
				if event.enter {
					classes << event.node
				} else {
					classes.pop()
				}
				continue
			}
			if !event.enter || n.kind != .character || n.end - n.start < 2
				|| pattern[n.start] != `\\` {
				continue
			}
			units := pattern[n.start + 1..n.end]
			if units != rx_from_code_point(u32(n.value)) {
				continue
			}
			ch := regexpp.utf16_to_wtf8(units)
			allowed := if classes.len == 0 {
				rxnue_escapes
			} else if re.flags.unicode_sets {
				rxnue_class_set_escapes
			} else {
				rxnue_class_escapes
			}
			if allowed.contains(ch)
				|| (classes.len > 0 && rxnue_needed_in_class(&re, classes[classes.len - 1], n, ch))
				|| !rx_can_unwrapped(ast, event.node, ch) {
				continue
			}
			mut finding := c.rx_report(t, &re, RxRange{n.start, n.start + 1}, 'unnecessary', {
				'character': ch
			})
			if ch !in ['u', 'x', 'k', 'p', 'P'] && !(classes.len > 0 && ch == 'q') {
				finding = rx_with_fix(finding, c.rx_fix_replace_node(t, &re, rx_node_range(ast,
					event.node), ch))
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnue_needed_in_class tells whether an escape of a character class is needed for what is around it:
// a `^` at its start, or, with the `v` flag, one of the two characters of a
// ClassSetReservedDoublePunctuator.
fn rxnue_needed_in_class(re &RxRegExp, class int, n regexpp.Node, ch string) bool {
	cc := re.ast.nodes[class]
	if ch == '^' && cc.start + 1 == n.start {
		return true
	}
	if !re.flags.unicode_sets || ch.len != 1 || !rx_reserved_double_punctuators.contains(ch) {
		return false
	}
	pattern := re.source.value
	if n.end < pattern.len && pattern[n.end] == u16(ch[0]) {
		return true
	}
	previous := n.start - 1
	if previous < 0 || pattern[previous] != u16(ch[0]) {
		return false
	}
	// [&\&]: the second character. A `^` is one only after the start of the class: [^\^] is not.
	return ch != '^' || cc.start + 1 + (if cc.negate { 1 } else { 0 }) <= previous
}
