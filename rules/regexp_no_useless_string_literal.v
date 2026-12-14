module rules

import regexpp
import time

// Port of the `regexp/no-useless-string-literal` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its fix: an alternative of one character in a string disjunction (`\q{a|bc}`).

const regexp_no_useless_string_literal_messages = {
	'unexpected': 'Unexpected string disjunction of single character.'
}

fn (mut c Checker) lint_regexp_no_useless_string_literal(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if !event.enter || n.kind != .string_alternative || n.elements.len != 1 {
				continue
			}
			findings << rx_with_fix(c.rx_report(t, &re, rx_node_range(ast, event.node), 'unexpected',
				{}), c.rx_fix_replace_node(t, &re, rx_node_range(ast, n.parent), rxnusl_replacement(ast,
				event.node)))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxnusl_replacement is the text of the fix: the character out of the string disjunction, escaped
// where the characters around it would give it another meaning.
fn rxnusl_replacement(ast &regexpp.Ast, alternative int) string {
	disjunction := ast.nodes[alternative].parent
	d := ast.nodes[disjunction]
	parent := ast.nodes[d.parent]
	raw := rx_raw(ast, alternative)
	double := raw.len == 1 && rx_reserved_double_punctuators.contains(raw)
	// isNeedEscapeForAdjacentPreviousCharacter: [A&&\q{&}] and [\q{^|ab}].
	previous := (double && d.start > 0 && ast.source[d.start - 1] == u16(raw[0]))
		|| (raw == '^' && parent.kind == .character_class && parent.start == d.start - 1)
	others := d.alternatives.filter(it != alternative).map(rx_raw(ast, it)).join('|')
	if others == '' {
		// isNeedEscapeForAdjacentNextCharacter: [\q{&}&&A].
		next := double && d.end < ast.source.len && ast.source[d.end] == u16(raw[0])
		return if previous || next { '\\${raw}' } else { raw }
	}
	if parent.kind in [.class_intersection, .class_subtraction] {
		return '[${if raw == '^' { '\\' } else { '' }}${raw}\\q{${others}}]'
	}
	return '${if previous { '\\' } else { '' }}${raw}\\q{${others}}'
}
