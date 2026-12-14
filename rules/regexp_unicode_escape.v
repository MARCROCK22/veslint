module rules

import json2
import time

// Port of the `regexp/unicode-escape` rule of eslint-plugin-regexp 3.3.3 with its option
// ("unicodeCodePointEscape", the default, or "unicodeEscape") and its fix: with the `u` or `v` flag, a
// character of the Basic Multilingual Plane written as the other kind of escape.

const regexp_unicode_escape_messages = {
	'expectedUnicodeCodePointEscape': "Expected unicode code point escape ('{{unicodeCodePointEscape}}'), but unicode escape ('{{unicodeEscape}}') is used."
	'expectedUnicodeEscape':          "Expected unicode escape ('{{unicodeEscape}}'), but unicode code point escape ('{{unicodeCodePointEscape}}') is used."
}

// rxue_options is the option: true for "unicodeCodePointEscape".
fn rxue_options(options []json2.Any) !bool {
	return vue_enum_option(regexp_unicode_escape, options, ['unicodeCodePointEscape', 'unicodeEscape'],
		'unicodeCodePointEscape')! == 'unicodeCodePointEscape'
}

fn (mut c Checker) lint_regexp_unicode_escape(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	prefer_code_point := rxue_options(c.rule_options(regexp_unicode_escape))!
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
			if !event.enter || n.kind != .character || n.value >= 0x10000 {
				continue
			}
			raw := rx_raw(ast, event.node)
			kind := rx_escape_sequence_kind(raw)
			if kind != (if prefer_code_point { RxEscapeKind.unicode } else { .unicode_code_point }) {
				continue
			}
			hex := n.value.hex()
			range := rx_node_range(ast, event.node)
			if prefer_code_point {
				escape := '\\u{${hex}}'
				findings << rx_with_fix(c.rx_report(t, &re, range, 'expectedUnicodeCodePointEscape',
					{
						'unicodeCodePointEscape': escape
						'unicodeEscape':          raw
					}), c.rx_fix_replace_node(t, &re, range, escape))
			} else {
				escape := '\\u${'0'.repeat(4 - hex.len)}${hex}'
				findings << rx_with_fix(c.rx_report(t, &re, range, 'expectedUnicodeEscape', {
					'unicodeEscape':          escape
					'unicodeCodePointEscape': raw
				}), c.rx_fix_replace_node(t, &re, range, escape))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
