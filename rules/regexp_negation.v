module rules

import regexp_ast
import regexpp
import time

// Port of the `regexp/negation` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its fix: a
// negated character class of one element that can be negated itself (`[^\d]` is `\D`).

const regexp_negation_messages = {
	'unexpected': "Unexpected negated character class. Use '{{negatedCharSet}}' instead."
}

fn (mut c Checker) lint_regexp_negation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind != .character_class { continue }
			if !n.negate || n.elements.len != 1 {
				continue
			}
			element := n.elements[0]
			e := ast.nodes[element]
			if e.kind == .character_set {
				if e.set_kind == .property && e.strings {
					continue
				}
				if re.flags.ignore_case && !re.flags.unicode_sets && e.set_kind == .property {
					// With the `i` flag and no `v` flag the negated property is another set:
					// https://github.com/ota-meshi/eslint-plugin-regexp/issues/557
					negated := c.rx_analysis_of_changed(ast, a.flags, element, fn (mut n regexpp.Node) {
						n.negate = !n.negate
					})
					if !a.to_unicode_set(i).equals(negated.to_unicode_set(element)) {
						continue
					}
				}
			} else if e.kind !in [.character_class, .expression_character_class] || !e.negate {
				continue
			}
			text := rxneg_text(a, element)
			range := rx_node_range(ast, i)
			findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {
				'negatedCharSet': text
			}), c.rx_fix_replace_node(t, &re, range, text))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxneg_text ports getNegationText.
fn rxneg_text(a &regexp_ast.Analysis, element int) string {
	n := a.node(element)
	raw := rx_raw(a.ast, element)
	if n.kind == .character_set {
		kind := raw[1..2]
		return '\\' + if kind.to_lower() == kind { kind.to_upper() } else { kind.to_lower() } + raw[2..]
	}
	if n.kind == .character_class {
		return '[${n.elements.map(rx_raw(a.ast, it)).join('')}]'
	}
	return '[${raw[2..raw.len - 1]}]'
}
