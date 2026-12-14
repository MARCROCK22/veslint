module rules

import estree
import math
import refa
import regexp_ast

// The shared code of the `regexp/*` rules that tells whether a quantifier can be simplified, ported
// from utils/regexp-ast/simplify-quantifier.ts and utils/fix-simplify-quantifier.ts of
// eslint-plugin-regexp 3.3.3: the quantifiers before it already match all that its element matches
// (`a*a?` is `a*`).

// rx_parser is getParser: refa's parser of the pattern.
fn (mut c Checker) rx_parser(a &regexp_ast.Analysis) &refa.Parser {
	mut tables := c.rx_tables()
	return refa.new_parser(a.ast, a.flags, mut tables)
}

// RxMaybe is a MaybeBool.
enum RxMaybe {
	no
	yes
	unknown
}

// rx_simplify_max_depth is how deep the search of the quantifiers before an element goes: with an
// empty alternative inside a repeated group it never ends (ESLint's stack overflows there).
const rx_simplify_max_depth = 500

struct RxSimplify {
	a          &regexp_ast.Analysis
	quantifier int
	direction  regexp_ast.Direction
mut:
	parser &refa.Parser
	depth  int
}

fn rx_contains_assertions(a &regexp_ast.Analysis, node int) bool {
	return a.some_descendant(node, fn [a] (i int) bool {
		return a.kind(i) == .assertion
	})
}

// rx_can_simplify_quantifier ports canSimplifyQuantifier: the quantifiers that make it unnecessary
// to match more than its minimum, or none.
fn rx_can_simplify_quantifier(a &regexp_ast.Analysis, mut parser refa.Parser, quantifier int) ?[]int {
	n := a.node(quantifier)
	if n.min == n.max || a.is_zero_length(quantifier) || rx_contains_assertions(a, quantifier) {
		return none
	}
	mut s := RxSimplify{
		a:          a
		quantifier: quantifier
		direction:  a.matching_direction(quantifier)
		parser:     parser
	}
	preceding := s.preceding_quantifiers(quantifier)?
	return s.can_absorb(preceding)
}

fn (mut s RxSimplify) can_absorb(initial []int) ?[]int {
	preceding := s.remove_target(initial, s.quantifier)?
	mut dependencies := preceding.clone()
	element := s.a.node(s.quantifier).element
	mut fast := []int{}
	for q in preceding {
		match s.absorbs_fast(q, element) {
			.no { return none }
			.unknown { fast << q }
			.yes {}
		}
	}
	mut formal := []int{}
	for q in fast {
		match s.absorbs_formal(q, element) {
			.no { return none }
			.unknown { formal << q }
			.yes {}
		}
	}
	for q in formal {
		parts := s.split_into_tails(q)?
		dependencies << s.can_absorb(parts)?
	}
	return dependencies
}

// absorbs_fast ports canAbsorbElementFast.
fn (s &RxSimplify) absorbs_fast(quantifier int, element int) RxMaybe {
	a := s.a
	q := a.node(quantifier)
	if !q.greedy || !rx_is_non_finite(a, quantifier) {
		return .no
	}
	q_char := a.consumed_chars(q.element)
	e_char := a.consumed_chars(element)
	if q_char.chars.is_disjoint_with(e_char.chars)
		|| (e_char.exact && !e_char.chars.without(q_char.chars).is_empty()) {
		return .no
	}
	if rx_contains_assertions(a, quantifier) || rx_contains_assertions(a, element) {
		return .unknown
	}
	if a.kind(q.element) in [.character, .character_class, .character_set] {
		if !math.is_inf(q.max, 1) {
			return .no
		}
		if q_char.exact && q_char.chars.is_superset_of(e_char.chars) {
			return .yes
		}
	}
	return .unknown
}

// rx_is_non_finite ports isNonFinite.
fn rx_is_non_finite(a &regexp_ast.Analysis, node int) bool {
	return a.some_descendant_into(node, fn [a] (i int) bool {
		n := a.node(i)
		return n.kind == .quantifier && math.is_inf(n.max, 1) && !a.is_zero_length(n.element)
	}, fn [a] (i int) bool {
		return a.kind(i) != .assertion
	})
}

fn (mut s RxSimplify) to_nfa(element int) !&refa.Nfa {
	expression := s.parser.parse_element(element,
		max_nodes:      1000
		assertions:     .throw
		backreferences: .throw
	)!
	return refa.nfa_of(expression.alternatives, s.parser.max_character, max_nodes: 1000)!
}

// absorbs_formal ports canAbsorbElementFormal: `q` and `qe?` accept the same.
fn (mut s RxSimplify) absorbs_formal(quantifier int, element int) RxMaybe {
	if rx_contains_assertions(s.a, quantifier) || rx_contains_assertions(s.a, element) {
		return .unknown
	}
	equal := s.same_with_element(quantifier, element) or { return .unknown }
	return if equal { .yes } else { .no }
}

fn (mut s RxSimplify) same_with_element(quantifier int, element int) !bool {
	mut q := s.to_nfa(quantifier)!
	mut q_dfa := refa.dfa_of(q, 1000)!
	mut e := s.to_nfa(element)!
	e.quantify(0, 1)!
	q.append(e)!
	mut both := refa.dfa_of(q, 1000)!
	q_dfa.minimize()
	both.minimize()
	return q_dfa.structurally_equal(both)
}

// split_into_tails ports splitQuantifierIntoTails.
fn (mut s RxSimplify) split_into_tails(quantifier int) ?[]int {
	if s.a.is_potentially_zero_length(quantifier) {
		return none
	}
	return s.tail_quantifiers(s.a.node(quantifier).element)
}

// remove_target ports removeTargetQuantifier: the quantifiers around the target are split.
fn (mut s RxSimplify) remove_target(quantifiers []int, target int) ?[]int {
	s.depth++
	defer {
		s.depth--
	}
	if s.depth > rx_simplify_max_depth {
		return none
	}
	mut result := []int{}
	for q in quantifiers {
		if s.a.has_descendant(q, target) {
			inner := s.split_into_tails(q)?
			result << s.remove_target(inner, target)?
		} else {
			result << q
		}
	}
	return result
}

// rx_union_quantifiers ports unionQuantifiers (the sets are all known): none without quantifiers.
fn rx_union_quantifiers(sets [][]int) ?[]int {
	mut result := []int{}
	for set in sets {
		for q in set {
			if q !in result {
				result << q
			}
		}
	}
	if result.len == 0 {
		return none
	}
	return result
}

// tail_quantifiers ports getTailQuantifiers: the quantifiers that an element can end with.
fn (mut s RxSimplify) tail_quantifiers(element int) ?[]int {
	s.depth++
	defer {
		s.depth--
	}
	if s.depth > rx_simplify_max_depth {
		return none
	}
	n := s.a.node(element)
	match n.kind {
		.quantifier {
			return [element]
		}
		.group, .capturing_group {
			mut sets := [][]int{}
			for alternative in n.alternatives {
				sets << s.tail_quantifiers(alternative)?
			}
			return rx_union_quantifiers(sets)
		}
		.alternative {
			elements := if s.direction == .ltr { n.elements.reverse() } else { n.elements }
			for e in elements {
				if s.a.is_empty(e) {
					continue
				}
				if s.a.kind(e) == .quantifier {
					return [e]
				}
				return none
			}
			if s.a.kind(n.parent) in [.pattern, .assertion] {
				return none
			}
			return s.preceding_quantifiers(n.parent)
		}
		else {
			return none
		}
	}
}

// has_continuation ports hasContinuation: something comes after the element.
fn (s &RxSimplify) has_continuation(element int) bool {
	a := s.a
	mut node := element
	for {
		parent := a.parent(node)
		p := a.node(parent)
		if p.kind == .quantifier {
			if p.max > 1 {
				return true
			}
			node = parent
			continue
		}
		if p.kind != .alternative {
			return true
		}
		index := p.elements.index(node)
		following := if a.matching_direction(node) == .ltr {
			p.elements[index + 1..]
		} else {
			p.elements[..index]
		}
		if following.any(!a.is_empty(it)) {
			return true
		}
		g := a.node(p.parent)
		if g.kind == .pattern || (g.kind == .assertion && g.assertion_kind == .lookahead) {
			return false
		}
		node = p.parent
	}
	return true
}

// preceding_quantifiers ports getPrecedingQuantifiers: the quantifiers that end just before the
// element, on every path.
fn (mut s RxSimplify) preceding_quantifiers(element int) ?[]int {
	s.depth++
	defer {
		s.depth--
	}
	if s.depth > rx_simplify_max_depth {
		return none
	}
	a := s.a
	parent := a.parent(element)
	p := a.node(parent)
	if p.kind == .quantifier {
		if p.max == 0 {
			return none
		}
		if p.max == 1 {
			return s.preceding_quantifiers(parent)
		}
		before := s.preceding_quantifiers(parent)?
		return rx_union_quantifiers([before, s.tail_quantifiers(p.element)?])
	}
	if p.kind != .alternative {
		return none
	}
	step := if s.direction == .ltr { -1 } else { 1 }
	for i := p.elements.index(element) + step; i >= 0 && i < p.elements.len; i += step {
		if a.is_empty(p.elements[i]) {
			continue
		}
		return s.tail_quantifiers(p.elements[i])
	}
	g := a.node(p.parent)
	if g.kind == .pattern {
		return none
	}
	if g.kind == .assertion && (g.assertion_kind != .lookahead || g.negate
		|| s.has_continuation(p.parent)) {
		return none
	}
	return s.preceding_quantifiers(p.parent)
}

// rx_fix_simplify_quantifier ports fixSimplifyQuantifier: what the quantifier is replaced with, and
// the fix, which covers the dependencies too.
fn (c &Checker) rx_fix_simplify_quantifier(t &estree.EsTree, re &RxRegExp, a &regexp_ast.Analysis, quantifier int, dependencies []int) (string, ?Fix) {
	mut ancestor := quantifier
	for d in dependencies {
		ancestor = a.closest_ancestor(ancestor, d)
	}
	ast := a.ast
	q := a.node(quantifier)
	element := rx_raw(ast, q.element)
	replacement := if q.min == 0 {
		''
	} else if q.min == 1 {
		element
	} else {
		element + rx_quant_to_string(RxQuant{
			min:        q.min
			max:        q.min
			greedy:     true
			has_greedy: true
		}) or { '' }
	}
	n := a.node(ancestor)
	text := ast.slice(n.start, q.start) + replacement + ast.slice(q.end, n.end)
	return replacement, c.rx_fix_replace_node(t, re, rx_node_range(ast, ancestor), text)
}
