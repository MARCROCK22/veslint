module rules

import estree
import regexp_ast
import regexpp
import time

// Port of the `regexp/no-useless-set-operand` rule of eslint-plugin-regexp 3.3.3 (it has no options), with
// its fix: the intersections and the subtractions of the `v` flag that are one of their operands or
// nothing, and the elements of an operand that do not change the result.

const regexp_no_useless_set_operand_messages = {
	'intersectionDisjoint': "'{{left}}' and '{{right}}' are disjoint, so the result of the intersection is always going to be the empty set."
	'intersectionSubset':   "'{{sub}}' is a subset of '{{super}}', so the result of the intersection is always going to be '{{sub}}'."
	'intersectionRemove':   "'{{expr}}' can be removed without changing the result of the intersection."
	'subtractionDisjoint':  "'{{left}}' and '{{right}}' are disjoint, so the subtraction doesn't do anything."
	'subtractionSubset':    "'{{left}}' is a subset of '{{right}}', so the result of the subtraction is always going to be the empty set."
	'subtractionRemove':    "'{{expr}}' can be removed without changing the result of the subtraction."
}

fn (mut c Checker) lint_regexp_no_useless_set_operand(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind !in [.class_intersection, .class_subtraction] { continue }
			if !re.flags.unicode_sets {
				continue
			}
			range := rx_node_range(ast, i)
			left := a.to_unicode_set(n.left)
			right := a.to_unicode_set(n.right)
			left_raw := rx_raw(ast, n.left)
			right_raw := rx_raw(ast, n.right)
			sides := {
				'left':  left_raw
				'right': right_raw
			}
			is_intersection := n.kind == .class_intersection
			if left.is_disjoint_with(right) {
				if is_intersection {
					findings << rx_with_fix(c.rx_report(t, &re, range, 'intersectionDisjoint', sides),
						c.rxuso_fix_remove(t, &re, i))
				} else {
					findings << rx_with_fix(c.rx_report(t, &re, range, 'subtractionDisjoint', sides),
						c.rx_fix_replace_node(t, &re, range, left_raw))
				}
				continue
			}
			if left.is_subset_of(right) {
				if is_intersection {
					findings << rx_with_fix(c.rx_report(t, &re, range, 'intersectionSubset', {
						'sub':   left_raw
						'super': right_raw
					}), c.rx_fix_replace_node(t, &re, range, left_raw))
				} else {
					findings << rx_with_fix(c.rx_report(t, &re, range, 'subtractionSubset', sides),
						c.rxuso_fix_remove(t, &re, i))
				}
				continue
			}
			if is_intersection && right.is_subset_of(left) {
				findings << rx_with_fix(c.rx_report(t, &re, range, 'intersectionSubset', {
					'sub':   right_raw
					'super': left_raw
				}), c.rx_fix_replace_node(t, &re, range, right_raw))
				continue
			}
			mut remove := rxuso_flat_elements(a, n.right).filter(left.is_disjoint_with(a.to_unicode_set(it)))
			if is_intersection {
				remove << rxuso_flat_elements(a, n.left).filter(right.is_disjoint_with(a.to_unicode_set(it)))
			}
			for e in remove {
				// The rule uses this message for the intersections too.
				findings << rx_with_fix(c.rx_report(t, &re, rx_node_range(ast, e), 'subtractionRemove', {
					'expr': rx_raw(ast, e)
				}), c.rx_fix_replace_node(t, &re, range, rxuso_remove_descendant(ast, i, e)))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxuso_fix_remove ports fixRemoveExpression: the expression matches nothing.
fn (c &Checker) rxuso_fix_remove(t &estree.EsTree, re &RxRegExp, expression int) ?Fix {
	parent := re.ast.nodes[expression].parent
	p := re.ast.nodes[parent]
	if p.kind == .expression_character_class {
		return c.rx_fix_replace_node(t, re, rx_node_range(&re.ast, parent), if p.negate {
			'[^]'
		} else {
			'[]'
		})
	}
	return c.rx_fix_replace_node(t, re, rx_node_range(&re.ast, expression), '[]')
}

// rxuso_flat_elements ports getFlatElements.
fn rxuso_flat_elements(a &regexp_ast.Analysis, node int) []int {
	n := a.node(node)
	if n.kind == .class_string_disjunction {
		return n.alternatives
	}
	if n.kind != .character_class {
		return []
	}
	mut nested := []int{}
	for element in n.elements {
		e := a.node(element)
		if e.kind == .class_string_disjunction {
			nested << e.alternatives
			continue
		}
		if e.kind == .character_class && !e.negate {
			nested << e.elements
		}
		nested << element
	}
	return nested
}

// rxuso_remove_descendant ports removeDescendant: the text of the node without one of its elements.
fn rxuso_remove_descendant(ast &regexpp.Ast, root int, element int) string {
	e := ast.nodes[element]
	mut start := e.start
	mut end := e.end
	if e.kind == .string_alternative {
		p := ast.nodes[e.parent]
		if p.alternatives.len == 1 {
			start = p.start
			end = p.end
		} else if p.alternatives.last() == element {
			start--
		} else {
			end++
		}
	}
	return ast.slice(ast.nodes[root].start, start) + ast.slice(end, ast.nodes[root].end)
}
