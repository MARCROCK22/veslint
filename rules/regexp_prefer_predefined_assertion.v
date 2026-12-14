module rules

import estree
import regexp_ast
import time

// Port of the `regexp/prefer-predefined-assertion` rule of eslint-plugin-regexp 3.3.3 (it has no options),
// with its fix: the lookarounds that are the same as `\b`, `\B`, `^` or `$`.

const regexp_prefer_predefined_assertion_messages = {
	'replace': "This lookaround assertion can be replaced with {{kind}} ('{{expr}}')."
}

fn (mut c Checker) lint_regexp_prefer_predefined_assertion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		mut a := c.rx_analysis(&re)
		for event in ast.visit_events() {
			if !event.enter { continue }
			i := event.node
			n := ast.nodes[i]
			if n.kind != .assertion { continue }
			if !a.is_lookaround(i) {
				continue
			}
			chars := rxppa_characters(a, i)
			if chars < 0 {
				continue
			}
			set_node := ast.nodes[chars]
			if set_node.kind == .character_set && set_node.set_kind == .word {
				if finding := c.rxppa_word(t, &re, mut a, i, set_node.negate) {
					findings << finding
				}
				continue
			}
			if set_node.kind == .character_set && set_node.set_kind == .any {
				if finding := c.rxppa_edge(t, &re, i, !re.flags.dot_all) {
					findings << finding
				}
				continue
			}
			set := a.to_unicode_set(chars)
			if !set.accept.is_empty() {
				continue
			}
			finding := if set.chars.is_all() {
				c.rxppa_edge(t, &re, i, false) or { continue }
			} else if set.chars.equals(a.env.word) {
				c.rxppa_word(t, &re, mut a, i, false) or { continue }
			} else if set.chars.equals(a.env.non_word) {
				c.rxppa_word(t, &re, mut a, i, true) or { continue }
			} else {
				continue
			}
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxppa_characters ports getCharacters: the only element of the lookaround when it is a set of
// characters, else -1.
fn rxppa_characters(a &regexp_ast.Analysis, lookaround int) int {
	alternatives := a.node(lookaround).alternatives
	if alternatives.len != 1 || a.node(alternatives[0]).elements.len != 1 {
		return -1
	}
	first := a.node(alternatives[0]).elements[0]
	return if a.kind(first) in [.character_set, .character_class, .expression_character_class] {
		first
	} else {
		-1
	}
}

fn (c &Checker) rxppa_report(t &estree.EsTree, re &RxRegExp, node int, kind string, replacement string) Finding {
	range := rx_node_range(&re.ast, node)
	return rx_with_fix(c.rx_report(t, re, range, 'replace', {
		'kind': kind
		'expr': replacement
	}), c.rx_fix_replace_node(t, re, range, replacement))
}

// rxppa_word ports replaceWordAssertion.
fn (c &Checker) rxppa_word(t &estree.EsTree, re &RxRegExp, mut a regexp_ast.Analysis, node int, word_negated bool) ?Finding {
	n := a.node(node)
	direction := regexp_ast.direction_of_assertion(n.assertion_kind)
	mut lookaround_negated := n.negate
	if word_negated {
		// `(?!\W)` is `(?=\w|$)`: they are the same only when there is always a next character.
		if a.first_char_after(node, direction).edge {
			return none
		}
		lookaround_negated = !lookaround_negated
	}
	before := a.first_char_after(node, direction.invert())
	if before.edge {
		return none
	}
	other_negated := if before.char.is_subset_of(a.env.word) {
		false
	} else if before.char.is_subset_of(a.env.non_word) {
		true
	} else {
		return none
	}
	if lookaround_negated == other_negated {
		return c.rxppa_report(t, re, node, 'a negated word boundary assertion', '\\B')
	}
	return c.rxppa_report(t, re, node, 'a word boundary assertion', '\\b')
}

// rxppa_edge ports replaceEdgeAssertion.
fn (c &Checker) rxppa_edge(t &estree.EsTree, re &RxRegExp, node int, line_assertion bool) ?Finding {
	n := re.ast.nodes[node]
	if !n.negate || re.flags.multiline != line_assertion {
		return none
	}
	return c.rxppa_report(t, re, node, 'an edge assertion', if n.assertion_kind == .lookahead {
		'$'
	} else {
		'^'
	})
}
