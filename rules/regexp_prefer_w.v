module rules

import time

// Port of the `regexp/prefer-w` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its fix: the
// character classes that match what `\w` or `\W` match, and the ones that have all its parts.

const regexp_prefer_w_messages = {
	'unexpected': "Unexpected {{type}} {{expr}}. Use '{{instead}}' instead."
}

fn (mut c Checker) lint_regexp_prefer_w(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			set := a.to_unicode_set(i)
			predefined := if rx_set_is(set, a.env.word) {
				'\\w'
			} else if rx_set_is(set, a.env.non_word) {
				'\\W'
			} else {
				''
			}
			range := rx_node_range(ast, i)
			if predefined != '' {
				findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {
					'type':    'character class'
					'expr':    rx_mention_node(ast, i)
					'instead': predefined
				}), c.rx_fix_replace_node(t, &re, range, predefined))
				continue
			}
			mut lower := false
			mut capital := false
			mut digit := false
			mut underscore := false
			mut unexpected := []int{}
			for e in n.elements {
				if rx_is_class_range(ast, e, `a`, `z`) {
					lower = true
					capital = capital || re.flags.ignore_case
				} else if rx_is_class_range(ast, e, `A`, `Z`) {
					capital = true
					lower = lower || re.flags.ignore_case
				} else if rx_is_digits(ast, e) {
					digit = true
				} else if ast.nodes[e].kind == .character && ast.nodes[e].value == `_` {
					underscore = true
				} else {
					continue
				}
				unexpected << e
			}
			if !lower || !capital || !digit || !underscore {
				continue
			}
			mut fixes := []?Fix{}
			for k, e in unexpected {
				fixes << c.rx_fix_replace_node(t, &re, rx_node_range(ast, e), if k == 0 {
					'\\w'
				} else {
					''
				})
			}
			findings << rx_with_fix(c.rx_report(t, &re, range, 'unexpected', {
				'type':    'character class ranges'
				'expr':    "'[${unexpected.map(rx_raw(ast, it)).join('')}]'"
				'instead': '\\w'
			}), c.rx_fix_merged(fixes))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
