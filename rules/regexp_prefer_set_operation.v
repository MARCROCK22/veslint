module rules

import regexp_ast
import regexpp
import time

// Port of the `regexp/prefer-set-operation` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix: with the `v` flag, a lookaround of one character beside a character (`(?!a)\w` is
// `[\w--a]`).

const regexp_prefer_set_operation_messages = {
	'unexpected': "This lookaround can be combined with '{{char}}' using a set operation."
}

fn (mut c Checker) lint_regexp_prefer_set_operation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind != .alternative { continue }
			if !re.flags.unicode_sets {
				continue
			}
			for k in 1 .. n.elements.len {
				x := n.elements[k - 1]
				y := n.elements[k]
				mut pairs := [][]int{}
				if a.is_character_element(x) && rxpso_is_char_lookaround(a, y, true) {
					pairs << [x, y]
				}
				if rxpso_is_char_lookaround(a, x, false) && a.is_character_element(y) {
					pairs << [y, x]
				}
				for pair in pairs {
					element := pair[0]
					assertion := pair[1]
					asserted := ast.nodes[ast.nodes[assertion].alternatives[0]].elements[0]
					if a.has_strings(asserted) {
						continue
					}
					operation := if ast.nodes[assertion].negate { '--' } else { '&&' }
					replacement := '[${rxpso_escape(rx_raw(ast, element))}${operation}${rxpso_escape(rx_raw(ast, asserted))}]'
					mut text := ''
					for e in n.elements {
						if e == element {
							text += replacement
						} else if e != assertion {
							text += rx_raw(ast, e)
						}
					}
					findings << rx_with_fix(c.rx_report(t, &re, rx_node_range(ast, assertion), 'unexpected', {
						'char': rx_raw(ast, element)
					}), c.rx_fix_replace_node(t, &re, rx_node_range(ast, i), text))
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxpso_is_char_lookaround ports isCharLookaround, of a lookbehind or of a lookahead.
fn rxpso_is_char_lookaround(a &regexp_ast.Analysis, node int, behind bool) bool {
	n := a.node(node)
	if n.kind != .assertion || n.assertion_kind != (if behind {
		regexpp.AssertionKind.lookbehind
	} else {
		regexpp.AssertionKind.lookahead
	}) || n.alternatives.len != 1 {
		return false
	}
	elements := a.node(n.alternatives[0]).elements
	return elements.len == 1 && a.is_character_element(elements[0])
}

// rxpso_escape ports escapeRaw: the characters with a meaning in a class and not outside.
fn rxpso_escape(raw string) string {
	return if raw in ['&', '-', '^'] { '\\' + raw } else { raw }
}
