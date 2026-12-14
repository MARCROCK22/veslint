module rules

import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/use-ignore-case` rule of eslint-plugin-regexp 3.3.3 (it has no options), with its
// fix: the character classes that list both cases of their letters, in a pattern where the `i` flag
// changes nothing else.

const regexp_use_ignore_case_messages = {
	'unexpected': 'The character class(es) {{ classes }} can be simplified using the `i` flag.'
}

fn (mut c Checker) lint_regexp_use_ignore_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		if !re.owns_flags || !re.has_flags_string || re.flags.ignore_case
			|| c.rx_usage_of_pattern(root, t, re.regexp_node) == .partial {
			continue
		}
		v := c.rx_case_analysis(a)
		if v.is_case_variant(ast.root, true) {
			// The `i` flag would change the meaning of the pattern.
			continue
		}
		mut useless := []int{}
		mut classes := []string{}
		for event in ast.visit_events() {
			n := ast.nodes[event.node]
			if !event.enter || n.kind != .character_class {
				continue
			}
			mut elements := []int{}
			for e in n.elements {
				if ast.nodes[e].kind == .class_string_disjunction {
					elements << ast.nodes[e].alternatives
				} else {
					elements << e
				}
			}
			mut invariant := []int{}
			mut variant := []int{}
			for e in elements {
				if v.is_case_variant(e, true) {
					variant << e
				} else {
					invariant << e
				}
			}
			if variant.len == 0 {
				continue
			}
			set := refa.unicode_set_of(a.env.empty()).union_all(invariant.map(a.to_unicode_set(it)))
			// Without the elements that are useless anyway: other rules report them.
			always := rxuic_find_useless(a, variant, set)
			useless << rxuic_find_useless(v.set, variant.filter(it !in always), set)
			classes << rx_mention_node(ast, event.node)
		}
		if useless.len == 0 {
			continue
		}
		finding := c.rx_flags_report(t, re.regexp_node, re.flags_node, 'unexpected', {
			'classes': classes.join(', ')
		})
		pattern := c.rx_fix_replace_node(t, &re, RxRange{0, re.source.value.len}, rxuic_without(a,
			re.source.value, useless))
		flags := c.rx_fix_replace_flags(t, &re, rxuic_with_i(re.flags_string), false)
		findings << rx_with_fix(finding, c.rx_fix_merged([pattern, flags]))
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn rxuic_order(kind regexpp.NodeKind) int {
	return match kind {
		.character { 1 }
		.character_class_range { 2 }
		.character_set { 3 }
		.character_class { 4 }
		.expression_character_class { 5 }
		.class_string_disjunction { 6 }
		else { 7 }
	}
}

// rxuic_find_useless ports findUseless: the elements that the others (and `other`) include.
fn rxuic_find_useless(a &regexp_ast.Analysis, elements []int, other &refa.UnicodeSet) []int {
	mut useless := []int{}
	for order in 1 .. 8 {
		for e in elements.reverse() {
			if rxuic_order(a.kind(e)) != order {
				continue
			}
			set := a.to_unicode_set(e)
			if set.is_subset_of(other)
				|| set.is_subset_of(other.union_all(elements.filter(it != e && it !in useless).map(a.to_unicode_set(it)))) {
				useless << e
			}
		}
	}
	return useless
}

// rxuic_without ports removeAll: the pattern without the elements.
fn rxuic_without(a &regexp_ast.Analysis, pattern []u16, nodes []int) string {
	mut removed := []bool{len: pattern.len}
	for node in nodes {
		n := a.node(node)
		mut min := n.start
		mut max := n.end
		if n.kind == .string_alternative {
			p := a.node(n.parent)
			if p.alternatives.all(it in nodes) {
				min = p.start
				max = p.end
			} else if p.alternatives[0] == node {
				max++
			} else {
				min--
			}
		}
		for i in min .. max {
			removed[i] = true
		}
	}
	mut out := []u16{}
	for i, unit in pattern {
		if !removed[i] {
			out << unit
		}
	}
	return regexpp.utf16_to_wtf8(out)
}

// rxuic_with_i ports getIgnoreCaseFlagsString.
fn rxuic_with_i(flags string) string {
	if flags.contains('i') {
		return flags
	}
	for i in 0 .. flags.len {
		if flags[i] > `i` {
			return flags[..i] + 'i' + flags[i..]
		}
	}
	return flags + 'i'
}
