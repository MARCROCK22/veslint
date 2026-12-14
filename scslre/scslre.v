// Port of scslre 0.3.0: the quantifiers of a pattern that cause polynomial or exponential
// backtracking, or a quadratic runtime when the matching starts at every character.
module scslre

import math
import refa
import regexp_ast

pub enum ReportKind {
	// Two quantifiers that can exchange characters: `start` and `end`.
	trade
	// A quantifier that can reach itself by the loop of another one: `start` and `end`.
	self
	// A quantifier at which the matching can start at each character: `start`.
	move
}

pub struct Report {
pub:
	kind        ReportKind
	start       int
	end         int
	characters  &refa.CharSet
	exponential bool
}

@[params]
pub struct Options {
pub:
	no_trade bool
	no_self  bool
	no_move  bool
	// Where the pattern is used, what comes after it can reject.
	assume_rejecting_suffix bool
}

// Consumed is ConsumedRepeatedChar.
struct Consumed {
	consume &refa.CharSet
	assert  &refa.CharSet
}

fn (c Consumed) is_dead() bool {
	return c.assert.is_empty() && c.consume.is_empty()
}

@[heap]
struct Analyser {
	a       &regexp_ast.Analysis
	options Options
mut:
	reports  []Report
	consumed map[int]Consumed
	// What was reported, by the two nodes.
	trades map[u64]bool
	selves map[u64]bool
}

// pattern_of is the pattern: the AST is the one of a pattern or of a literal.
fn pattern_of(a &regexp_ast.Analysis) int {
	root := a.ast.root
	return if a.kind(root) == .pattern { root } else { a.node(root).pattern }
}

// analyse gives the reports in the order of the library. Its flags have no caches, so each call to
// regexp-ast-analysis has its own.
pub fn analyse(a &regexp_ast.Analysis, options Options) []Report {
	mut s := &Analyser{
		a:       a
		options: options
	}
	for e in a.ast.visit_events() {
		if !e.enter && a.kind(e.node) == .quantifier {
			s.leave_quantifier(e.node)
		}
	}
	if !a.flags.sticky && !options.no_move {
		s.moves()
	}
	return s.reports
}

fn (s &Analyser) nothing() Consumed {
	return Consumed{
		consume: s.a.env.empty()
		assert:  s.a.env.all()
	}
}

fn (s &Analyser) assertion(set &refa.CharSet) Consumed {
	return Consumed{
		consume: s.a.env.empty()
		assert:  set
	}
}

fn (s &Analyser) concat(items []Consumed) Consumed {
	if items.len == 1 {
		return items[0]
	}
	mut all := s.nothing()
	for item in items {
		all = Consumed{
			consume: all.consume.intersect(item.consume.union_with(item.assert)).union_with(item.consume.intersect(all.assert))
			assert:  all.assert.intersect(item.assert)
		}
		if all.is_dead() {
			break
		}
	}
	return all
}

fn (s &Analyser) union_of(items []Consumed) Consumed {
	if items.len == 1 {
		return items[0]
	}
	mut consume := s.a.env.empty()
	mut assert_set := s.a.env.empty()
	for item in items {
		consume = consume.union_with(item.consume)
		assert_set = assert_set.union_with(item.assert)
	}
	return Consumed{consume, assert_set}
}

// to_assert is assertConsumedRepeatedChar.
fn (c Consumed) to_assert() &refa.CharSet {
	return c.consume.union_with(c.assert)
}

// consumed_of is getConsumedRepeatedChar: the characters that the element can repeat.
fn (mut s Analyser) consumed_of(node int) Consumed {
	if known := s.consumed[node] {
		return known
	}
	result := s.consumed_uncached(node)
	s.consumed[node] = result
	return result
}

fn (mut s Analyser) consumed_of_alternatives(alternatives []int) Consumed {
	return s.union_of(alternatives.map(s.consumed_of(it)))
}

fn (mut s Analyser) consumed_uncached(node int) Consumed {
	n := s.a.node(node)
	env := s.a.env
	match n.kind {
		.alternative {
			// One element is concatenated too: the library has an iterator here, not a list.
			mut all := s.nothing()
			for element in n.elements {
				all = s.concat([all, s.consumed_of(element)])
				if all.is_dead() {
					break
				}
			}
			return all
		}
		.assertion {
			match n.assertion_kind {
				.start, .end {
					return s.assertion(if s.a.flags.multiline { env.line_term } else { env.empty() })
				}
				.word {
					word, non_word := env.word, env.word.negate()
					mut fresh := s.a.fresh()
					for direction in [regexp_ast.Direction.ltr, .rtl] {
						after := fresh.first_char_after(node, direction)
						if after.edge {
							continue
						}
						if after.char.is_subset_of(word) {
							return s.assertion(if n.negate { word } else { non_word })
						}
						if after.char.is_subset_of(non_word) {
							return s.assertion(if n.negate { non_word } else { word })
						}
					}
					return s.assertion(if n.negate { env.all() } else { env.empty() })
				}
				else {
					set := s.consumed_of_alternatives(n.alternatives).to_assert()
					return s.assertion(if n.negate { set.negate() } else { set })
				}
			}
		}
		.capturing_group, .group, .pattern {
			return s.consumed_of_alternatives(n.alternatives)
		}
		.quantifier {
			if n.max == 0 {
				return s.nothing()
			}
			inner := s.consumed_of(n.element)
			return if n.min == 0 { Consumed{inner.consume, env.all()} } else { inner }
		}
		.backreference {
			if s.a.is_empty_backreference(node) {
				return s.nothing()
			}
			inner := s.union_of(n.resolved.map(s.consumed_of(it)))
			return if s.a.is_strict_backreference(node) {
				inner
			} else {
				Consumed{inner.consume, env.all()}
			}
		}
		else {
			set := s.a.to_unicode_set(node)
			mut items := [Consumed{set.chars, env.empty()}]
			for word in set.accept.word_sets() {
				if word.len == 0 {
					items << s.nothing()
					continue
				}
				mut common := unsafe { word[0] }
				for other in word[1..] {
					common = common.intersect(other)
				}
				items << Consumed{common, env.empty()}
			}
			return s.union_of(items)
		}
	}
}

fn (mut s Analyser) operations(enter fn (int, Consumed, regexp_ast.Direction) Consumed, last int) regexp_ast.FollowOps[Consumed] {
	return regexp_ast.FollowOps[Consumed]{
		join:           fn [s] (states []Consumed, d regexp_ast.Direction) Consumed {
			return s.union_of(states)
		}
		enter:          enter
		leave:          fn [mut s] (element int, state Consumed, d regexp_ast.Direction) Consumed {
			if s.a.kind(element) in [.capturing_group, .group, .quantifier] {
				return state
			}
			return s.concat([state, s.consumed_of(element)])
		}
		continue_into:  fn (element int, state Consumed, d regexp_ast.Direction) bool {
			return !state.is_dead()
		}
		continue_after: fn [last] (element int, state Consumed, d regexp_ast.Direction) bool {
			return !state.is_dead() && element != last
		}
	}
}

fn same_state(element int, state Consumed, d regexp_ast.Direction) Consumed {
	return state
}

// vulnerable_set is getVulnerableChar.
fn (mut s Analyser) vulnerable_set(prefix Consumed, quantifier int) &refa.CharSet {
	set := s.consumed_of(quantifier).consume.intersect(prefix.to_assert())
	if set.is_empty() || s.options.assume_rejecting_suffix {
		return set
	}
	after := regexp_ast.follow_paths[Consumed](s.a, quantifier, false, s.nothing(), s.operations(same_state,
		-1), s.a.matching_direction(quantifier))
	return set.without(after.to_assert())
}

fn pair(a int, b int) u64 {
	return (u64(u32(a)) << 32) | u64(u32(b))
}

fn (mut s Analyser) report_trade(start int, end int, partner int, set &refa.CharSet, exponential bool) {
	if s.trades[pair(start, partner)] {
		return
	}
	s.trades[pair(start, partner)] = true
	if !s.options.no_trade {
		s.reports << Report{
			kind:        .trade
			start:       start
			end:         end
			characters:  set
			exponential: exponential
		}
	}
}

fn (mut s Analyser) check_quantifier(start int, end int, state Consumed) {
	if !math.is_inf(s.a.node(end).max, 1) {
		return
	}
	set := s.vulnerable_set(state, end)
	if set.is_empty() {
		return
	}
	mut quant := -1
	mut parent := -1
	if start == end {
		quant = start
		parent = s.parent_quantifier(start)
	} else if s.a.is_inside(start, end) {
		quant = start
		parent = end
	} else if s.a.is_inside(end, start) {
		quant = end
		parent = start
	}
	if quant < 0 || parent < 0 {
		s.report_trade(start, end, end, set, s.is_stared(s.a.closest_ancestor(start, end)))
		return
	}
	assertion := s.assertion_between(parent, quant)
	if assertion >= 0 {
		s.report_trade(start, end, assertion, set, false)
		return
	}
	if s.can_reach_child(parent, quant, set, .ltr) && s.can_reach_child(parent, quant, set, .rtl) {
		if !s.selves[pair(quant, parent)] {
			s.selves[pair(quant, parent)] = true
			if !s.options.no_self {
				s.reports << Report{
					kind:        .self
					start:       quant
					end:         parent
					characters:  set
					exponential: s.is_stared(parent)
				}
			}
		}
		return
	}
	s.report_trade(start, end, end, set, s.is_stared(s.a.closest_ancestor(start, end)))
}

fn (mut s Analyser) leave_quantifier(node int) {
	n := s.a.node(node)
	if !math.is_inf(n.max, 1) {
		return
	}
	first := s.consumed_of(n.element)
	if first.consume.is_empty() {
		return
	}
	direction := s.a.matching_direction(node)
	regexp_ast.follow_paths[Consumed](s.a, node, false, first, s.operations(fn [mut s, node] (element int, state Consumed, d regexp_ast.Direction) Consumed {
		if s.a.kind(element) == .quantifier {
			s.check_quantifier(node, element, state)
		}
		return state
	}, -1), direction)
	regexp_ast.follow_paths[Consumed](s.a, node, true, first, s.operations(fn [mut s, node] (element int, state Consumed, d regexp_ast.Direction) Consumed {
		if element != node && s.a.kind(element) == .quantifier {
			s.check_quantifier(node, element, state)
		}
		return state
	}, node), direction)
}

fn (mut s Analyser) moves() {
	first := Consumed{
		consume: s.a.env.all()
		assert:  s.a.env.empty()
	}
	operations := s.operations(fn [mut s] (element int, state Consumed, d regexp_ast.Direction) Consumed {
		n := s.a.node(element)
		if n.kind == .quantifier && math.is_inf(n.max, 1) {
			set := s.vulnerable_set(state, element)
			if !set.is_empty() {
				s.reports << Report{
					kind:       .move
					start:      element
					characters: set
				}
			}
		}
		return state
	}, -1)
	pattern := pattern_of(s.a)
	for alternative in s.a.node(pattern).alternatives {
		elements := s.a.node(alternative).elements
		if elements.len > 0 {
			regexp_ast.follow_paths[Consumed](s.a, elements[0], true, first, operations, .ltr)
		}
	}
}

// parent_quantifier is the closest quantifier around a node, which exists: the node reached itself.
fn (s &Analyser) parent_quantifier(node int) int {
	mut p := s.a.parent(node)
	for p >= 0 && s.a.kind(p) != .quantifier {
		p = s.a.parent(p)
	}
	return p
}

fn (s &Analyser) assertion_between(parent int, child int) int {
	mut assertion := -1
	for p := s.a.parent(child); p >= 0 && p != parent; p = s.a.parent(p) {
		if s.a.kind(p) == .assertion {
			assertion = p
		}
	}
	return assertion
}

enum Reach {
	going
	found
	stopped
}

// can_reach_child tells if the child is reached from the start of its parent by repeating the
// characters.
fn (mut s Analyser) can_reach_child(parent int, child int, repeated &refa.CharSet, direction regexp_ast.Direction) bool {
	return regexp_ast.follow_paths[Reach](s.a, parent, true, Reach.going, regexp_ast.FollowOps[Reach]{
		join:           fn (states []Reach, d regexp_ast.Direction) Reach {
			if states.all(it == .stopped) {
				return .stopped
			}
			return if states.any(it == .found) { Reach.found } else { Reach.going }
		}
		assert_paths:   fn (state Reach, d regexp_ast.Direction, assertion Reach, ad regexp_ast.Direction) Reach {
			return if assertion == .found { Reach.found } else { state }
		}
		continue_after: fn [parent] (element int, state Reach, d regexp_ast.Direction) bool {
			return element != parent && state == .going
		}
		continue_into:  fn (element int, state Reach, d regexp_ast.Direction) bool {
			return state == .going
		}
		enter:          fn [child] (element int, state Reach, d regexp_ast.Direction) Reach {
			return if element == child { Reach.found } else { state }
		}
		leave:          fn [mut s, repeated] (element int, state Reach, d regexp_ast.Direction) Reach {
			if state != .going || s.a.kind(element) in [.capturing_group, .group, .quantifier] {
				return state
			}
			return if repeated.is_subset_of(s.consumed_of(element).to_assert()) {
				Reach.going
			} else {
				Reach.stopped
			}
		}
	}, direction) == .found
}

fn (s &Analyser) is_stared(node int) bool {
	mut max := s.a.effective_maximum_repetition(node)
	n := s.a.node(node)
	if n.kind == .quantifier {
		max *= n.max
	}
	return max > 20
}
