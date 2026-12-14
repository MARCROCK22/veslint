module rules

import json2
import regexp_ast
import regexpp
import time

// Port of the `regexp/sort-character-class-elements` rule of eslint-plugin-regexp 3.3.3 with its option
// (`order`) and its fix: the elements of a character class in order.

const regexp_sort_character_class_elements_messages = {
	'sortElements': 'Expected character class elements to be in ascending order. {{next}} should be before {{prev}}.'
}

// The kinds of elements in the default order.
const rxscc_default_order = ['\\s', '\\w', '\\d', '\\p', '*', '\\q', '[]']

// rxscc_options is the option `order`.
fn rxscc_options(options []json2.Any) ![]string {
	o := option_object(regexp_sort_character_class_elements, options, ['order'])!
	if 'order' !in o.values {
		return rxscc_default_order
	}
	order := o.string_list('order')!
	for kind in order {
		if kind !in rxscc_default_order {
			return error('option `order` of `${regexp_sort_character_class_elements}` must have only: ${rxscc_default_order.join(', ')}')
		}
	}
	return order
}

fn (mut c Checker) lint_regexp_sort_character_class_elements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	option := rxscc_options(c.rule_options(regexp_sort_character_class_elements))!
	mut order := map[string]int{}
	order['*'] = max_int
	for k, kind in option {
		order[kind] = k + 1
	}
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
			for k in 1 .. n.elements.len {
				next := n.elements[k]
				mut target := -1
				for j := k - 1; j >= 0; j-- {
					if c.rxscc_is_valid_order(a, n.elements[j], next, order) {
						break
					}
					target = n.elements[j]
				}
				if target < 0 {
					continue
				}
				finding := c.rx_report(t, &re, rx_node_range(ast, next), 'sortElements', {
					'next': rx_mention_node(ast, next)
					'prev': rx_mention_node(ast, target)
				})
				next_range := c.rx_replace_range(t, &re.source, rx_node_range(ast, next))
				target_range := c.rx_replace_range(t, &re.source, rx_node_range(ast, target))
				to := target_range or {
					findings << finding
					continue
				}
				from := next_range or {
					findings << finding
					continue
				}
				text := rxscc_escape(ast, next, target)
				insertion := if to.head != 0 {
					// Before the second half of a character.
					rx_replace_fix(to, text + rx_raw(ast, target))
				} else {
					fix_replace_range(to.start, to.start, rx_escape(to.kind, text))
				}
				findings << rx_with_fix(finding, c.rx_fix_merged([?Fix(insertion), ?Fix(rx_replace_fix(from, ''))]))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn rxscc_kind(n &regexpp.Node) string {
	return match n.kind {
		.character_set {
			match n.set_kind {
				.word { '\\w' }
				.digit { '\\d' }
				.space { '\\s' }
				else { '\\p' }
			}
		}
		.class_string_disjunction { '\\q' }
		.character_class, .expression_character_class { '[]' }
		else { '*' }
	}
}

// rxscc_smallest ports getLexicographicallySmallestFromElement.
fn (mut c Checker) rxscc_smallest(a &regexp_ast.Analysis, element int) []int {
	n := a.node(element)
	set := if n.kind == .character_set && n.negate {
		c.rx_analysis_of_changed(a.ast, a.flags, element, fn (mut n regexpp.Node) {
			n.negate = false
		}).to_unicode_set(element)
	} else {
		a.to_unicode_set(element)
	}
	return rx_lexicographically_smallest(set) or { []int{} }
}

fn (mut c Checker) rxscc_is_valid_order(a &regexp_ast.Analysis, prev int, next int, order map[string]int) bool {
	p := a.node(prev)
	n := a.node(next)
	prev_kind := rxscc_kind(p)
	next_kind := rxscc_kind(n)
	prev_order := order[prev_kind] or { order['*'] }
	next_order := order[next_kind] or { order['*'] }
	if prev_order != next_order {
		return prev_order < next_order
	}
	if prev_kind != next_kind {
		return rxscc_default_order.index(prev_kind) < rxscc_default_order.index(next_kind)
	}
	if prev_kind == '\\p' && p.set_kind == .property && n.set_kind == .property {
		if p.key != n.key {
			return p.key < n.key
		}
		if p.value_str != '' {
			return n.value_str != '' && p.value_str <= n.value_str
		}
		return true
	}
	return rx_compare_words(c.rxscc_smallest(a, prev), c.rxscc_smallest(a, next)) <= 0
}

// rxscc_escape ports escapeRaw: the text of the element to write it before the target.
fn rxscc_escape(ast &regexpp.Ast, element int, target int) string {
	mut raw := rx_raw(ast, element)
	elements := ast.nodes[ast.nodes[target].parent].elements
	index := elements.index(target)
	if raw.starts_with('-') {
		if index > 0 && ast.nodes[elements[index - 1]].kind in [.character, .character_set] {
			// It would be a range.
			raw = '\\' + raw
		}
	} else if raw.starts_with('^') && index == 0 {
		// It would negate the class.
		raw = '\\' + raw
	}
	if rx_raw(ast, target).starts_with('-')
		&& ast.nodes[element].kind in [.character, .character_set] {
		raw += '\\'
	}
	return raw
}
