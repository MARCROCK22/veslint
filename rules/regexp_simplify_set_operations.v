module rules

import estree
import regexp_ast
import regexpp
import time

// Port of the `regexp/simplify-set-operations` rule of eslint-plugin-regexp 3.3.3 (it has no options), with
// its fix: the operations of the `v` flag that De Morgan's laws make simpler, the intersections that are
// a subtraction and the other way round.

const regexp_simplify_set_operations_messages = {
	'toNegationOfDisjunction': "This {{target}} can be converted to the negation of a disjunction using De Morgan's laws."
	'toNegationOfConjunction': "This character class can be converted to the negation of a conjunction using De Morgan's laws."
	'toSubtraction':           'This expression can be converted to the subtraction.'
	'toIntersection':          'This expression can be converted to the intersection.'
}

fn (mut c Checker) lint_regexp_simplify_set_operations(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			if n.kind !in [.character_class, .expression_character_class] { continue }
			if !re.flags.unicode_sets {
				continue
			}
			if n.kind == .character_class {
				// [^\w[^a]] -> [\w&&a]
				if n.elements.len > 1 && n.elements.all(rxsso_is_negate(a, it)) {
					text := '[${if n.negate { '' } else { '^' }}${n.elements.map(rxsso_text_to_not(ast, it)).join('&&')}]'
					if finding := c.rxsso_report(t, &re, a, i, i, 'toNegationOfConjunction', {}, text) {
						findings << finding
					}
				}
				continue
			}
			if finding := c.rxsso_to_negation_of_disjunction(t, &re, a, i) {
				findings << finding
				continue
			}
			if finding := c.rxsso_to_subtraction(t, &re, a, i) {
				findings << finding
				continue
			}
			mut operand := n.expression
			mut has_right := false
			for ast.nodes[operand].kind in [.class_intersection, .class_subtraction] {
				if finding := c.rxsso_to_intersection(t, &re, a, operand, has_right, i) {
					findings << finding
				}
				has_right = true
				operand = ast.nodes[operand].left
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxsso_is_negate ports isNegate.
fn rxsso_is_negate(a &regexp_ast.Analysis, node int) bool {
	n := a.node(node)
	return n.negate && (n.kind in [.character_class, .expression_character_class]
		|| (n.kind == .character_set && !(n.set_kind == .property && n.strings)))
}

// rxsso_text_to_not ports getRawTextToNot: the text of a negated element without the negation.
fn rxsso_text_to_not(ast &regexpp.Ast, node int) string {
	raw := rx_raw(ast, node)
	if ast.nodes[node].kind in [.character_class, .expression_character_class] {
		return '[' + raw[2..]
	}
	return '\\' + raw[1..2].to_lower() + raw[2..]
}

// rxsso_operands ports collectIntersectionOperands.
fn rxsso_operands(a &regexp_ast.Analysis, expression int) []int {
	mut operands := []int{}
	mut operand := expression
	for a.kind(operand) == .class_intersection {
		operands << a.node(operand).right
		operand = a.node(operand).left
	}
	operands << operand
	return operands.reverse()
}

// rxsso_report ports reportWhenFixedIsCompatible: none when the new text does not match the same.
fn (mut c Checker) rxsso_report(t &estree.EsTree, re &RxRegExp, a &regexp_ast.Analysis, report int, target int, id string, data map[string]string, text string) ?Finding {
	units := regexpp.to_utf16(text)
	ast := regexpp.parse_pattern(units, 0, units.len, regexpp.PatternFlags{
		unicode:      re.flags.unicode
		unicode_sets: re.flags.unicode_sets
	}, regexpp.Options{}) or { return none }
	alternatives := ast.nodes[ast.root].alternatives
	if alternatives.len != 1 || ast.nodes[alternatives[0]].elements.len != 1 {
		return none
	}
	element := ast.nodes[alternatives[0]].elements[0]
	mut tables := c.rx_tables()
	converted := regexp_ast.new_analysis(&ast, a.flags, mut tables)
	if !converted.is_character_element(element)
		|| !a.to_unicode_set(target).equals(converted.to_unicode_set(element)) {
		return none
	}
	return rx_with_fix(c.rx_report(t, re, rx_node_range(a.ast, report), id, data), c.rx_fix_replace_node(t,
		re, rx_node_range(a.ast, target), text))
}

// rxsso_to_negation_of_disjunction ports toNegationOfDisjunction: [[^a]&&[^b]] is [^ab].
fn (mut c Checker) rxsso_to_negation_of_disjunction(t &estree.EsTree, re &RxRegExp, a &regexp_ast.Analysis, class int) ?Finding {
	n := a.node(class)
	if a.kind(n.expression) != .class_intersection {
		return none
	}
	operands := rxsso_operands(a, n.expression)
	negated := operands.filter(rxsso_is_negate(a, it))
	fixed := negated.map(rxsso_text_to_not(a.ast, it)).join('')
	if negated.len == operands.len {
		return c.rxsso_report(t, re, a, class, class, 'toNegationOfDisjunction', {
			'target': 'character class'
		}, '[${if n.negate { '' } else { '^' }}${fixed}]')
	}
	if negated.len < 2 {
		return none
	}
	mut texts := ['[^${fixed}]']
	texts << operands.filter(it !in negated).map(rx_raw(a.ast, it))
	return c.rxsso_report(t, re, a, a.parent(negated.last()), class, 'toNegationOfDisjunction', {
		'target': 'expression'
	}, '[${if n.negate { '^' } else { '' }}${texts.join('&&')}]')
}

// rxsso_to_subtraction ports toSubtraction: [a&&[^b]] is [a--b].
fn (mut c Checker) rxsso_to_subtraction(t &estree.EsTree, re &RxRegExp, a &regexp_ast.Analysis, class int) ?Finding {
	n := a.node(class)
	if a.kind(n.expression) != .class_intersection {
		return none
	}
	operands := rxsso_operands(a, n.expression)
	negated := operands.filter(rxsso_is_negate(a, it))
	if negated.len == 0 {
		return none
	}
	others := operands.filter(it != negated[0])
	mut left := others.map(rx_raw(a.ast, it)).join('&&')
	if others.len >= 2 {
		left = '[${left}]'
	}
	return c.rxsso_report(t, re, a, n.expression, class, 'toSubtraction', {}, '[${if n.negate {
		'^'
	} else {
		''
	}}${left}--${rxsso_text_to_not(a.ast, negated[0])}]')
}

// rxsso_to_intersection ports toIntersection: [a--[^b]] is [a&&b].
fn (mut c Checker) rxsso_to_intersection(t &estree.EsTree, re &RxRegExp, a &regexp_ast.Analysis, expression int, has_right bool, class int) ?Finding {
	e := a.node(expression)
	if e.kind != .class_subtraction || !rxsso_is_negate(a, e.right) {
		return none
	}
	ast := a.ast
	mut left := rx_raw(ast, e.left)
	if a.kind(e.left) == .class_subtraction {
		left = '[${left}]'
	}
	mut text := '${left}&&${rxsso_text_to_not(ast, e.right)}'
	if has_right {
		text = '[${text}]'
	}
	n := a.node(class)
	return c.rxsso_report(t, re, a, expression, class, 'toIntersection', {}, ast.slice(n.start, e.start) +
		text + ast.slice(e.end, n.end))
}
