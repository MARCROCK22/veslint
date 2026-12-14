module rules

import json2
import regexpp
import time

// Port of the `regexp/prefer-quantifier` rule of eslint-plugin-regexp 3.3.3 with its option (allows: the
// texts that may be repeated) and its fix: a character or a character set written several times in a
// row (digits, two equal letters and up to three equal symbols are allowed).

const regexp_prefer_quantifier_messages = {
	'unexpected': "Unexpected consecutive same {{type}}. Use '{{quantifier}}' instead."
}

// rxpq_options is `allows`.
fn rxpq_options(options []json2.Any) ![]string {
	return option_object(regexp_prefer_quantifier, options, ['allows'])!.string_list('allows')!
}

fn (mut c Checker) lint_regexp_prefer_quantifier(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allows := rxpq_options(c.rule_options(regexp_prefer_quantifier))!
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
			if !event.enter || ast.nodes[event.node].kind != .alternative {
				continue
			}
			elements := ast.nodes[event.node].elements
			mut start := 0
			for start < elements.len {
				first := ast.nodes[elements[start]]
				mut end := start + 1
				for end < elements.len && rxpq_equal(first, ast.nodes[elements[end]]) {
					end++
				}
				range := RxRange{first.start, ast.nodes[elements[end - 1]].end}
				count := end - start
				start = end
				if count < 2 || rxpq_is_valid(ast, first, range, count, allows) {
					continue
				}
				quantifier := '{${count}}'
				findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {
					'type':       if first.kind == .character {
						'characters'
					} else if first.set_kind == .any {
						'any characters'
					} else {
						'character class escapes'
					}
					'quantifier': quantifier
				}), c.rx_fix_replace_node(t, &re, range, rx_raw(ast, elements[end - count]) +
					quantifier))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxpq_equal ports CharBuffer#equalChar: two characters, or two character sets, that are the same.
fn rxpq_equal(a regexpp.Node, b regexpp.Node) bool {
	if a.kind != b.kind {
		return false
	}
	if a.kind == .character {
		return a.value == b.value
	}
	if a.kind != .character_set || a.set_kind != b.set_kind {
		return false
	}
	return match a.set_kind {
		.any {
			true
		}
		.property {
			a.key == b.key && a.has_value == b.has_value && a.value_str == b.value_str
				&& a.negate == b.negate
		}
		else {
			a.negate == b.negate
		}
	}
}

// rxpq_is_valid ports CharBuffer#isValid of two characters or more.
fn rxpq_is_valid(ast &regexpp.Ast, first regexpp.Node, range RxRange, count int, allows []string) bool {
	if regexpp.utf16_to_wtf8(ast.source[range.start..range.end]) in allows {
		return true
	}
	if first.kind != .character {
		return false
	}
	return rx_is_digit(first.value) || (rx_is_letter(first.value) && count <= 2)
		|| (rx_is_symbol(first.value) && count <= 3)
}
