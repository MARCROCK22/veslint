module rules

import json2
import regexpp
import time

// Port of the `regexp/prefer-d` rule of eslint-plugin-regexp 3.3.3 with its option (`insideCharacterClass`:
// "ignore", "range" or "d") and its fix: the character classes that match the digits or all but
// them, and the digits inside another character class.

const regexp_prefer_d_messages = {
	'unexpected': "Unexpected {{type}} {{expr}}. Use '{{instead}}' instead."
}

fn rxpd_options(options []json2.Any) !string {
	o := option_object(regexp_prefer_d, options, ['insideCharacterClass'])!
	value := o.string_value('insideCharacterClass', ['ignore', 'range', 'd'])!
	return if value == '' { 'ignore' } else { value }
}

fn (mut c Checker) lint_regexp_prefer_d(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	inside := rxpd_options(c.rule_options(regexp_prefer_d))!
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
			set := a.to_unicode_set(i)
			predefined := if rx_set_is(set, a.env.digit) {
				'\\d'
			} else if rx_set_is(set, a.env.non_digit) {
				'\\D'
			} else {
				''
			}
			if predefined != '' {
				range := rx_node_range(ast, i)
				findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {
					'type':    'character class'
					'expr':    rx_mention_node(ast, i)
					'instead': predefined
				}), c.rx_fix_replace_node(t, &re, range, predefined))
				continue
			}
			if inside == 'ignore' || n.kind != .character_class {
				continue
			}
			expected := if inside == 'd' { '\\d' } else { '0-9' }
			for e in n.elements {
				if !rx_is_digits(ast, e) || rx_raw(ast, e) == expected {
					continue
				}
				range := rx_node_range(ast, e)
				findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {
					'type':    if ast.nodes[e].kind == .character_set {
						'character set'
					} else {
						'character class range'
					}
					'expr':    rx_mention_node(ast, e)
					'instead': expected
				}), c.rx_fix_replace_node(t, &re, range, expected))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rx_is_class_range tells whether the element is that range of characters.
fn rx_is_class_range(ast &regexpp.Ast, element int, min int, max int) bool {
	n := ast.nodes[element]
	return n.kind == .character_class_range && ast.nodes[n.min_char].value == min
		&& ast.nodes[n.max_char].value == max
}

// rx_is_digits ports isDigits: `\d` or `0-9`.
fn rx_is_digits(ast &regexpp.Ast, element int) bool {
	n := ast.nodes[element]
	return (n.kind == .character_set && n.set_kind == .digit && !n.negate)
		|| rx_is_class_range(ast, element, `0`, `9`)
}
