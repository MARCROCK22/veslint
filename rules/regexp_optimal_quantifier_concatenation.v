module rules

import json2
import refa
import regexp_ast
import regexpp
import time

// Port of the `regexp/optimal-quantifier-concatenation` rule of eslint-plugin-regexp 3.3.3 with its
// option (`capturingGroups`) and its fix: quantifiers next to each other that can be one, or that can
// repeat less.

const regexp_optimal_quantifier_concatenation_messages = {
	'combine':       '{{left}} and {{right}} can be combined into one quantifier {{fix}}.{{cap}}'
	'removeLeft':    '{{left}} can be removed because it is already included by {{right}}.{{cap}}'
	'removeRight':   '{{right}} can be removed because it is already included by {{left}}.{{cap}}'
	'replace':       '{{left}} and {{right}} can be replaced with {{fix}}.{{cap}}'
	'nestedRemove':  '{{nested}} can be removed because of {{dominate}}.{{cap}}'
	'nestedReplace': '{{nested}} can be replaced with {{fix}} because of {{dominate}}.{{cap}}'
	'removeQuant':   '{{quant}} can be removed because it is already included by {{cause}}.{{cap}}'
	'replaceQuant':  '{{quant}} can be replaced with {{fix}} because of {{cause}}.{{cap}}'
}

// rxoqc_options is the option `capturingGroups`: whether what involves capturing groups is reported.
fn rxoqc_options(options []json2.Any) !bool {
	o := option_object(regexp_optimal_quantifier_concatenation, options, ['capturingGroups'])!
	value := o.values['capturingGroups'] or { return true }
	if value !is string || value.str() !in ['ignore', 'report'] {
		return error('option `capturingGroups` of `${regexp_optimal_quantifier_concatenation}` must be one of: ignore, report')
	}
	return value.str() == 'report'
}

// RxoqcReplacement is a Replacement: of both elements, or of `nested` (not -1) because of
// `dominate`.
struct RxoqcReplacement {
	id       string
	raw      string
	nested   int = -1
	dominate int = -1
}

// RxoqcSingle is a SingleConsumedChar: the characters of an element of one character. complete:
// the element matches nothing else.
struct RxoqcSingle {
	chars    &refa.CharSet
	complete bool
}

// RxoqcRepeated is an element with a constant quantifier, or without one.
struct RxoqcRepeated {
	element int
	min     f64
}

fn (mut c Checker) lint_regexp_optimal_quantifier_concatenation(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	with_groups := rxoqc_options(c.rule_options(regexp_optimal_quantifier_concatenation))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for re in c.rx_parsed_regexps(root, abs_path) {
		stats.checked++
		ast := &re.ast
		a := c.rx_analysis(&re)
		mut parser := c.rx_parser(a)
		mut simplified := []int{}
		for event in ast.visit_events() {
			i := event.node
			n := ast.nodes[i]
			if event.enter && n.kind == .quantifier {
				dependencies := rx_can_simplify_quantifier(a, mut parser, i) or { continue }
				stack := rxoqc_group_stack(a, i)
				crosses := dependencies.any(rxoqc_group_stack(a, it) != stack)
				removes := n.min == 0 && a.contains_capturing_group(i)
				if (crosses || removes) && !with_groups {
					continue
				}
				simplified << i
				simplified << dependencies
				replacement, fix := c.rx_fix_simplify_quantifier(t, &re, a, i, dependencies)
				mut data := {
					'quant': rx_mention_node(ast, i)
					'cause': rx_join_english_list(dependencies.map(rx_mention_node(ast, it)))
					'cap':   if removes {
						' This cannot be fixed automatically because it removes a capturing group.'
					} else if crosses {
						' This cannot be fixed automatically because it involves a capturing group.'
					} else {
						''
					}
				}
				if n.min > 0 {
					data['fix'] = rx_mention(replacement)
				}
				finding := c.rx_report(t, &re, rx_node_range(ast, i), if n.min == 0 {
					'removeQuant'
				} else {
					'replaceQuant'
				}, data)
				findings << if crosses || removes { finding } else { rx_with_fix(finding, fix) }
				continue
			}
			if event.enter || n.kind != .alternative {
				continue
			}
			for k in 0 .. n.elements.len - 1 {
				left := n.elements[k]
				right := n.elements[k + 1]
				if simplified.any(a.has_descendant(it, left) || a.has_descendant(it, right)) {
					continue
				}
				r := rxoqc_replacement(a, left, right) or { continue }
				involves := a.contains_capturing_group(left) || a.contains_capturing_group(right)
				if involves && !with_groups {
					continue
				}
				cap := if involves {
					' This cannot be fixed automatically because it might change or remove a capturing group.'
				} else {
					''
				}
				l := ast.nodes[left]
				m := ast.nodes[right]
				if r.nested < 0 {
					finding := c.rx_report(t, &re, RxRange{l.start, m.end}, r.id, {
						'left':  rx_mention_node(ast, left)
						'right': rx_mention_node(ast, right)
						'fix':   rx_mention(r.raw)
						'cap':   cap
					})
					findings << if involves {
						finding
					} else {
						rx_with_fix(finding, c.rx_fix_replace_node(t, &re,
							rx_node_range(ast, i), ast.slice(n.start, l.start) + r.raw + ast.slice(m.end, n.end)))
					}
					continue
				}
				range := rx_node_range(ast, r.nested)
				finding := c.rx_report(t, &re, range, r.id, {
					'nested':   rx_mention_node(ast, r.nested)
					'dominate': rx_mention_node(ast, r.dominate)
					'fix':      rx_mention(r.raw)
					'cap':      cap
				})
				findings << if involves {
					finding
				} else {
					rx_with_fix(finding, c.rx_fix_replace_node(t, &re, range, r.raw))
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxoqc_group_stack ports getCapturingGroupStack: the capturing groups an element is in.
fn rxoqc_group_stack(a &regexp_ast.Analysis, element int) []int {
	mut out := []int{}
	for p := a.parent(element); p >= 0; p = a.parent(p) {
		if a.kind(p) == .capturing_group {
			out << p
		}
	}
	return out
}

// rxoqc_single ports getSingleConsumedChar.
fn rxoqc_single(a &regexp_ast.Analysis, element int) RxoqcSingle {
	n := a.node(element)
	match n.kind {
		.alternative {
			if n.elements.len == 1 {
				return rxoqc_single(a, n.elements[0])
			}
		}
		.character, .character_set, .character_class, .expression_character_class {
			set := a.to_unicode_set(element)
			return RxoqcSingle{set.chars, set.accept.is_empty()}
		}
		.group, .capturing_group {
			singles := n.alternatives.map(rxoqc_single(a, it))
			return RxoqcSingle{
				chars:    a.env.empty().union_all(singles.map(it.chars))
				complete: singles.all(it.complete)
			}
		}
		else {}
	}
	return RxoqcSingle{a.env.empty(), false}
}

// rxoqc_quantize ports quantize; none where quantToString throws.
fn rxoqc_quantize(a &regexp_ast.Analysis, element int, min f64, max f64, greedy bool) ?string {
	if min == 0 && max == 0 {
		return ''
	}
	raw := rx_raw(a.ast, element)
	if min == 1 && max == 1 {
		return raw
	}
	return raw + rx_quant_to_string(RxQuant{
		min:        min
		max:        max
		greedy:     greedy
		has_greedy: true
	})?
}

fn rxoqc_is_group_or_character(a &regexp_ast.Analysis, element int) bool {
	return a.kind(element) in [.group, .capturing_group, .character, .character_class, .character_set,
		.expression_character_class]
}

// rxoqc_replacement ports getReplacement.
fn rxoqc_replacement(a &regexp_ast.Analysis, left int, right int) ?RxoqcReplacement {
	l := a.node(left)
	r := a.node(right)
	if l.kind == .quantifier && r.kind == .quantifier {
		if result := rxoqc_of_quantifiers(a, left, right) {
			if !rxoqc_ignores(a, left, right, result) {
				return result
			}
		}
	}
	if l.kind == .quantifier {
		if result := rxoqc_of_repeated(a, left, right) {
			if !rxoqc_ignores(a, left, right, result) {
				return result
			}
		}
	}
	if r.kind == .quantifier {
		if result := rxoqc_of_repeated(a, right, left) {
			if !rxoqc_ignores(a, left, right, result) {
				return result
			}
		}
	}
	if l.kind == .quantifier && regexpp.quantifier_is_infinite(l.max) {
		for nested in rxoqc_nested_quantifiers(a, right, true) {
			if result := rxoqc_of_nested(a, left, nested) {
				return result
			}
		}
	}
	if r.kind == .quantifier && regexpp.quantifier_is_infinite(r.max) {
		for nested in rxoqc_nested_quantifiers(a, left, false) {
			if result := rxoqc_of_nested(a, right, nested) {
				return result
			}
		}
	}
	return none
}

// rxoqc_ignores ports ignoreReplacement: the replacement of an optional element is not shorter.
fn rxoqc_ignores(a &regexp_ast.Analysis, left int, right int, result RxoqcReplacement) bool {
	l := a.node(left)
	r := a.node(right)
	if l.end - l.start + r.end - r.start > regexpp.wtf8_to_utf16(result.raw).len {
		return false
	}
	return (l.kind == .quantifier && rxoqc_is_group_or_character(a, right) && l.min == 0 && l.max == 1)
		|| (r.kind == .quantifier && rxoqc_is_group_or_character(a, left) && r.min == 0 && r.max == 1)
}

// rxoqc_of_quantifiers ports getQuantifiersReplacement.
fn rxoqc_of_quantifiers(a &regexp_ast.Analysis, left int, right int) ?RxoqcReplacement {
	l := a.node(left)
	r := a.node(right)
	if l.min == l.max || r.min == r.max || l.greedy != r.greedy {
		return none
	}
	l_single := rxoqc_single(a, l.element)
	r_single := rxoqc_single(a, r.element)
	l_possible := if l_single.complete { l_single.chars } else { a.consumed_chars(l.element).chars }
	r_possible := if r_single.complete { r_single.chars } else { a.consumed_chars(r.element).chars }
	mut l_min, mut l_max := l.min, l.max
	mut r_min, mut r_max := r.min, r.max
	if l_single.complete && r_single.complete && l_single.chars.equals(r_single.chars) {
		l_min += r.min
		l_max += r.max
		r_min = 0
		r_max = 0
	} else if regexpp.quantifier_is_infinite(r.max) && r_single.chars.is_superset_of(l_possible) {
		l_max = l.min
	} else if regexpp.quantifier_is_infinite(l.max) && l_single.chars.is_superset_of(r_possible) {
		r_max = r.min
	} else {
		return none
	}
	return RxoqcReplacement{
		id:  if l_max == 0 && r.max == r_max && r.min == r_min {
			'removeLeft'
		} else if r_max == 0 && l.max == l_max && l.min == l_min {
			'removeRight'
		} else {
			'replace'
		}
		raw: rxoqc_quantize(a, l.element, l_min, l_max, l.greedy)? +
			rxoqc_quantize(a, r.element, r_min, r_max, l.greedy)?
	}
}

// rxoqc_repeated ports asRepeatedElement.
fn rxoqc_repeated(a &regexp_ast.Analysis, element int) ?RxoqcRepeated {
	n := a.node(element)
	if n.kind == .quantifier {
		if n.min == n.max && n.min > 0 && rxoqc_is_group_or_character(a, n.element) {
			return RxoqcRepeated{n.element, n.min}
		}
	} else if rxoqc_is_group_or_character(a, element) {
		return RxoqcRepeated{element, 1}
	}
	return none
}

// rxoqc_of_repeated ports getQuantifierRepeatedElementReplacement.
fn rxoqc_of_repeated(a &regexp_ast.Analysis, quantifier int, other int) ?RxoqcReplacement {
	repeated := rxoqc_repeated(a, other)?
	q := a.node(quantifier)
	x := rxoqc_single(a, q.element)
	y := rxoqc_single(a, repeated.element)
	if !x.complete || !y.complete || !x.chars.equals(y.chars) {
		return none
	}
	return RxoqcReplacement{
		id:  'combine'
		raw: rx_raw(a.ast, q.element) + rx_quant_to_string(RxQuant{
			min:        q.min + repeated.min
			max:        q.max + repeated.min
			greedy:     q.greedy
			has_greedy: true
		})?
	}
}

// rxoqc_of_nested ports getNestedReplacement.
fn rxoqc_of_nested(a &regexp_ast.Analysis, dominate int, nested int) ?RxoqcReplacement {
	d := a.node(dominate)
	n := a.node(nested)
	if d.greedy != n.greedy || !regexpp.quantifier_is_infinite(d.max) || n.min == n.max {
		return none
	}
	single := rxoqc_single(a, d.element)
	if single.chars.is_empty() || !single.chars.is_superset_of(a.consumed_chars(n.element).chars) {
		return none
	}
	return RxoqcReplacement{
		id:       if n.min == 0 { 'nestedRemove' } else { 'nestedReplace' }
		raw:      rxoqc_quantize(a, n.element, n.min, n.min, n.greedy)?
		nested:   nested
		dominate: dominate
	}
}

// rxoqc_nested_quantifiers ports nestedQuantifiers: the quantifiers that an element starts or ends
// with.
fn rxoqc_nested_quantifiers(a &regexp_ast.Analysis, root int, start bool) []int {
	n := a.node(root)
	mut out := []int{}
	match n.kind {
		.alternative {
			if n.elements.len > 0 {
				out << rxoqc_nested_quantifiers(a, if start {
					n.elements[0]
				} else {
					n.elements.last()
				},
					start)
			}
		}
		.capturing_group, .group {
			for alternative in n.alternatives {
				out << rxoqc_nested_quantifiers(a, alternative, start)
			}
		}
		.quantifier {
			out << root
			if n.max == 1 {
				out << rxoqc_nested_quantifiers(a, n.element, start)
			}
		}
		else {}
	}
	return out
}
