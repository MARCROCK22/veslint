module scslre

import math
import refa
import regexp_ast

// Fixer makes the source of the pattern without the problem of a report, when it knows how.
struct Fixer {
	a &regexp_ast.Analysis
mut:
	tables &refa.Tables
}

// fix is the source of the whole pattern after the fix of a report, none without one. Where the library
// throws (too many nodes) there is none either.
pub fn fix(a &regexp_ast.Analysis, report Report, mut tables refa.Tables) ?string {
	mut f := Fixer{
		a:      a
		tables: tables
	}
	return match report.kind {
		.move { none }
		.self { f.fix_self(report.start, report.end) }
		.trade { f.fix_trade(report.start, report.end) }
	}
}

fn (f &Fixer) replace(nodes []int, replacement string) string {
	mut start := max_int
	mut end := -1
	for i in nodes {
		start = math.min(start, f.a.node(i).start)
		end = math.max(end, f.a.node(i).end)
	}
	ast := f.a.ast
	pattern := ast.nodes[ast.nodes[ast.root].pattern]
	return ast.slice(pattern.start, start) + replacement + ast.slice(end, pattern.end)
}

fn quant_to_string(min f64, max f64, greedy bool) string {
	infinite := math.is_inf(max, 1)
	text := if min == 0 && max == 1 {
		'?'
	} else if min == 0 && infinite {
		'*'
	} else if min == 1 && infinite {
		'+'
	} else if min == max {
		return if min == 1 { '' } else { '{${i64(min)}}' }
	} else if infinite {
		'{${i64(min)},}'
	} else {
		'{${i64(min)},${i64(max)}}'
	}
	return if greedy { text } else { '${text}?' }
}

fn joined(direction regexp_ast.Direction, parts []string) string {
	return if direction == .ltr { parts.join('') } else { parts.reverse().join('') }
}

fn (f &Fixer) raw(node int) string {
	return f.a.ast.raw(node)
}

fn (f &Fixer) quantified(element int, min f64) string {
	return if min == 0 {
		''
	} else if min == 1 {
		f.raw(element)
	} else {
		'${f.raw(element)}{${i64(min)}}'
	}
}

fn (f &Fixer) fix_self(quant int, parent int) ?string {
	q, p := f.a.node(quant), f.a.node(parent)
	if q.greedy != p.greedy {
		return none
	}
	group := f.a.node(f.a.parent(q.parent))
	if f.a.node(q.parent).elements.len != 1 || group.kind != .group || group.parent != parent {
		return none
	}
	a, b, c, d := q.min, q.max, p.min, p.max
	if group.alternatives.len == 1 {
		condition := if math.is_inf(b, 1) && c == 0 {
			a <= 1
		} else {
			c == d || b * c + 1 >= a * (c + 1)
		}
		if condition {
			return f.replace([parent], f.raw(q.element) + quant_to_string(a * c, b * d, q.greedy))
		}
	}
	if math.is_inf(d, 1) {
		if a == 1 || (a == 0 && c == 0) {
			return f.replace([quant], f.raw(q.element))
		}
		if a == 0 {
			return f.replace([quant], f.raw(q.element) + quant_to_string(0, 1, q.greedy))
		}
	}
	return none
}

fn (mut f Fixer) fix_trade(start int, end int) ?string {
	if f.a.contains_capturing_group(start) || f.a.contains_capturing_group(end) {
		return none
	}
	parent := f.a.parent(start)
	if parent != f.a.parent(end) {
		return none
	}
	direction := f.a.matching_direction(start)
	if (direction == .ltr) != (f.a.node(start).start < f.a.node(end).start) {
		return none
	}
	elements := f.a.node(parent).elements
	x, y := elements.index(start), elements.index(end)
	between := elements#[math.min(x, y) + 1..math.max(x, y)]
	if between.len == 0 {
		return f.neighbours(direction, start, end)
	}
	if between.len == 1 {
		if f.a.kind(between[0]) == .quantifier {
			return f.quantifier_between(direction, start, end, between[0])
		}
		if f.a.is_character_element(between[0]) {
			return f.character_between(direction, start, end, between[0])
		}
	}
	return none
}

fn (f &Fixer) is_character_quantifier(node int) bool {
	return f.a.kind(node) == .quantifier && f.a.is_character_element(f.a.node(node).element)
}

fn (f &Fixer) equal_elements(x int, y int) bool {
	a, b := f.a.node(x).element, f.a.node(y).element
	return f.raw(a) == f.raw(b) || (f.is_character_quantifier(x) && f.is_character_quantifier(y)
		&& f.a.to_unicode_set(a).equals(f.a.to_unicode_set(b)))
}

fn (mut f Fixer) neighbours(direction regexp_ast.Direction, start int, end int) ?string {
	s, e := f.a.node(start), f.a.node(end)
	if f.equal_elements(start, end) {
		return f.replace([start, end], f.raw(s.element) +
			quant_to_string(s.min + e.min, math.inf(1), s.greedy || e.greedy))
	}
	if change := f.character_neighbours(direction, start, end) {
		return f.replace([change.which], change.replacement)
	}
	return none
}

struct Change {
	which       int
	replacement string
}

// character_neighbours is neighboringSingleCharQuantifiers.
fn (mut f Fixer) character_neighbours(direction regexp_ast.Direction, start int, end int) ?Change {
	if !f.is_character_quantifier(start) || !f.is_character_quantifier(end) {
		return none
	}
	e := f.a.node(end)
	start_set := f.a.to_unicode_set(f.a.node(start).element)
	end_set := f.a.to_unicode_set(e.element)
	if !start_set.accept.is_empty() || !end_set.accept.is_empty() {
		return none
	}
	x, y := start_set.chars, end_set.chars
	reduced := if x.is_subset_of(y) {
		start
	} else if y.is_subset_of(x) {
		end
	} else {
		-1
	}
	if reduced >= 0 {
		n := f.a.node(reduced)
		return Change{reduced, f.quantified(n.element, n.min)}
	}
	unique := refa.set_to_source(y.without(x), f.a.flags, mut f.tables) or { return none }
	after_unique := f.raw(e.element) + quant_to_string(math.max(0.0, e.min - 1), math.inf(1),
		e.greedy)
	if e.min == 0 {
		lazy := if e.greedy { '' } else { '?' }
		return Change{end, '(?:${joined(direction, [unique, after_unique])})?${lazy}'}
	}
	common := refa.set_to_source(y.intersect(x), f.a.flags, mut f.tables) or { return none }
	after_common := f.quantified(e.element, e.min - 1)
	return Change{end, '(?:${joined(direction, [unique, after_unique])}|${joined(direction, [
		common,
		after_common,
	])})'}
}

fn (mut f Fixer) quantifier_between(direction regexp_ast.Direction, start int, end int, between int) ?string {
	s, e, b := f.a.node(start), f.a.node(end), f.a.node(between)
	if b.max == 0 || b.min != 0 || f.a.is_potentially_zero_length(s.element)
		|| f.a.is_potentially_zero_length(e.element) || f.a.is_potentially_zero_length(b.element) {
		return none
	}
	mut fresh := f.a.fresh()
	start_first := fresh.first_consumed_char(s.element, direction).char
	end_first := fresh.first_consumed_char(e.element, direction).char
	between_first := fresh.first_consumed_char(b.element, direction).char
	if !start_first.is_disjoint_with(between_first) || !end_first.is_disjoint_with(between_first) {
		return none
	}
	middle := f.raw(b.element) + quant_to_string(1, b.max, b.greedy)
	lazy := if b.greedy { '' } else { '?' }
	alone := f.a.node(s.parent).elements.len == 3
	without_start := '(?:${joined(direction, [middle, f.raw(end)])})?${lazy}'
	without_end := '(?:${joined(direction, [f.raw(start), middle])})?${lazy}'
	grouped := fn [alone, b] (alternatives []string) string {
		list := if b.greedy { alternatives } else { alternatives.reverse() }
		return if alone { list.join('|') } else { '(?:${list.join('|')})' }
	}
	if f.equal_elements(start, end) {
		if e.min == 0 {
			return f.replace([between, end], without_start)
		}
		if s.min == 0 {
			if f.a.contains_capturing_group(between) {
				return f.replace([start, between], without_end)
			}
			rest := joined(direction, [middle, f.raw(end)])
			return f.replace([start, between, end], grouped([
				joined(direction, [
					f.raw(s.element) + quant_to_string(1, s.max, s.greedy),
					'(?:${rest})?${lazy}',
				]),
				rest,
			]))
		}
	}
	change := f.character_neighbours(direction, start, end) or { return none }
	if change.replacement == '' {
		return if change.which == start {
			f.replace([start, between], without_end)
		} else {
			f.replace([between, end], without_start)
		}
	}
	return f.replace([start, between, end], grouped([
		joined(direction, [f.raw(start), middle, f.raw(end)]),
		joined(direction, [
			if change.which == start { change.replacement } else { f.raw(start) },
			if change.which == end { change.replacement } else { f.raw(end) },
		]),
	]))
}

fn (mut f Fixer) character_between(direction regexp_ast.Direction, start int, end int, between int) ?string {
	s, e := f.a.node(start), f.a.node(end)
	if f.raw(s.element) == f.raw(e.element) && f.raw(s.element) == f.raw(between) {
		return f.replace([start, between, end], f.raw(s.element) +
			quant_to_string(s.min + e.min + 1, math.inf(1), s.greedy || e.greedy))
	}
	if !f.is_character_quantifier(start) || !f.is_character_quantifier(end) || !s.greedy
		|| !e.greedy {
		return none
	}
	sets := [s.element, between, e.element].map(f.a.to_unicode_set(it))
	if sets.any(!it.accept.is_empty()) {
		return none
	}
	mut elements := [
		refa.new_quantifier(s.min, math.inf(1), false, [
			refa.new_concatenation([refa.new_character_class(sets[0].chars)]),
		]),
		refa.new_character_class(sets[1].chars),
		refa.new_quantifier(e.min, math.inf(1), false, [
			refa.new_concatenation([refa.new_character_class(sets[2].chars)]),
		]),
	]
	if direction == .rtl {
		elements = elements.reverse()
	}
	nfa := refa.nfa_of([refa.new_concatenation(elements)], sets[0].chars.maximum) or { return none }
	mut dfa := refa.dfa_of(nfa, 10_000) or { return none }
	dfa.minimize()
	regex := refa.to_regex(dfa) or { return none }
	source := refa.to_source(regex, f.a.flags, mut f.tables) or { return none }
	return f.replace([start, between, end], if regex.alternatives.len > 1 {
		'(?:${source})'
	} else {
		source
	})
}
