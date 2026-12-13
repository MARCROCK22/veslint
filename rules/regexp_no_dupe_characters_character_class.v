module rules

import estree
import regexpp
import time

// Port of the `regexp/no-dupe-characters-character-class` rule of eslint-plugin-regexp 3.3.3 (it has no
// options), with its fix: the elements of a character class that other elements already include, and the
// ranges that overlap.

const regexp_no_dupe_characters_character_class_messages = {
	'duplicate':           'Unexpected duplicate {{duplicate}}.'
	'duplicateNonObvious': 'Unexpected duplicate. {{duplicate}} is a duplicate of {{element}}.'
	'subset':              '{{subsetElement}} is already included in {{element}}.'
	'subsetOfMany':        '{{subsetElement}} is already included by the elements {{elements}}.'
	'overlap':             "Unexpected overlap of {{elementA}} and {{elementB}} was found '{{overlap}}'."
}

fn (mut c Checker) lint_regexp_no_dupe_characters_character_class(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			// The first element of each kind that matches the same characters (groupElements).
			mut characters := []int{}
			mut ranges := []int{}
			mut others := []int{}
			mut seen := map[string]int{}
			mut subsets := map[int]bool{}
			for e in n.elements {
				kind := ast.nodes[e].kind
				key := match kind {
					.character { 'c${a.to_char_set(e).ranges[0].min}' }
					.character_class_range {
						'r' + a.to_char_set(e).ranges.map('${it.min}-${it.max}').join(',')
					}
					else { 'o' + rx_raw(ast, e) }
				}
				if key in seen {
					first := seen[key]
					if ast.raw16(first) == ast.raw16(e) {
						findings << c.rxdcc_report(t, &re, e, 'duplicate', {
							'duplicate': rx_mention_char(ast, e)
						})
					} else {
						findings << c.rxdcc_report(t, &re, e, 'duplicateNonObvious', {
							'duplicate': rx_mention_char(ast, e)
							'element':   rx_mention_char(ast, first)
						})
					}
					subsets[e] = true
					continue
				}
				seen[key] = e
				if kind == .character {
					characters << e
				} else if kind == .character_class_range {
					ranges << e
				} else {
					others << e
				}
			}
			mut sets := ranges.clone()
			sets << others
			// Keep track of the elements that are a subset of another: they count no more.
			for ch in characters {
				for other in sets {
					if a.to_unicode_set(other).chars.has(ast.nodes[ch].value) {
						findings << c.rxdcc_report(t, &re, ch, 'subset', rxdcc_subset_data(ast, ch, other))
						subsets[ch] = true
						break
					}
				}
			}
			for element in sets {
				for other in sets {
					if element == other || subsets[other] {
						continue
					}
					if a.to_unicode_set(element).is_subset_of(a.to_unicode_set(other)) {
						findings << c.rxdcc_report(t, &re, element, 'subset', rxdcc_subset_data(ast, element, other))
						subsets[element] = true
						break
					}
				}
			}
			total := a.to_unicode_set_of(characters.filter(!subsets[it]))
			for element in sets {
				if subsets[element] {
					continue
				}
				set := a.to_unicode_set(element)
				total_others := total.union_all(sets.filter(!subsets[it] && it != element).map(a.to_unicode_set(it)))
				if !set.is_subset_of(total_others) {
					continue
				}
				superset := n.elements.filter(!subsets[it] && it != element
					&& !a.to_unicode_set(it).is_disjoint_with(set))
				findings << c.rxdcc_report(t, &re, element, 'subsetOfMany', {
					'subsetElement': rx_mention_char(ast, element)
					'elements':      "'${superset.map(rx_raw(ast, it)).join('')}' (${superset.map(rx_mention_char(ast, it)).join(', ')})"
				})
				subsets[element] = true
			}
			for k, range in ranges {
				if subsets[range] {
					continue
				}
				min := ast.nodes[ast.nodes[range].min_char].value
				max := ast.nodes[ast.nodes[range].max_char].value
				for other in sets[k + 1..] {
					if subsets[other] {
						continue
					}
					common := a.to_unicode_set(range).intersect(a.to_unicode_set(other))
					if common.is_empty() {
						continue
					}
					// Only the ranges at the ends of the range: /[A-Z[^\WQ]]/ is not a mistake.
					interest := a.env.char_set_of(common.chars.ranges.filter((it.min <= min && min <= it.max)
						|| (it.min <= max && max <= it.max)))
					if !interest.is_empty() {
						findings << c.rx_report(t, &re, rx_node_range(ast, range), 'overlap', {
							'elementA': rx_mention_char(ast, range)
							'elementB': rx_mention_char(ast, other)
							'overlap':  c.rx_set_source(interest, re.flags) or { '' }
						})
						break
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn rxdcc_subset_data(ast &regexpp.Ast, subset int, element int) map[string]string {
	return {
		'subsetElement': rx_mention_char(ast, subset)
		'element':       rx_mention_char(ast, element)
	}
}

// rxdcc_report is a report of an element, with fixRemoveCharacterClassElement.
fn (c &Checker) rxdcc_report(t &estree.EsTree, re &RxRegExp, element int, id string, data map[string]string) Finding {
	range := rx_node_range(&re.ast, element)
	finding := c.rx_report(t, re, range, id, data)
	text := rx_remove_character_class_element(&re.ast, element) or { return finding }
	return rx_with_fix(finding, c.rx_fix_replace_node(t, re, range, text))
}
