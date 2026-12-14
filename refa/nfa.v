module refa

import math

// The nondeterministic finite automata of refa. The nodes are indexes of a list; the links and the
// final nodes are in the order of insertion, as in the maps and sets of refa: what is made from an
// automaton depends on it.

// Link goes to a node by the characters of a set.
pub struct Link {
pub:
	to  int
	set &CharSet
}

// Automaton is TransitionIterable: what an NFA and a DFA have in common.
pub interface Automaton {
	maximum int
	initial int
	is_final(node int) bool
	links(node int) []Link
}

struct NfaNode {
mut:
	out map[int]&CharSet
	in  map[int]&CharSet
}

// Part is SubGraph: a piece of an automaton that is being made.
struct Part {
mut:
	initial int
	finals  map[int]bool
}

@[heap]
pub struct Nfa {
	Part
pub:
	// `maxCharacter`
	maximum int
mut:
	nodes []NfaNode
	// LimitedNodeFactory: the nodes that the operation made.
	created int
	limit   int = 10_000
}

fn (n &Nfa) is_final(node int) bool {
	return node in n.finals
}

fn (n &Nfa) links(node int) []Link {
	mut out := []Link{cap: n.nodes[node].out.len}
	for to, set in n.nodes[node].out {
		out << Link{to, set}
	}
	return out
}

// is_empty tells if no word is accepted.
pub fn (n &Nfa) is_empty() bool {
	return n.finals.len == 0
}

fn (mut n Nfa) create_node() !int {
	n.created++
	if n.created > n.limit {
		return error('The NFA is not allowed to create more than ${n.limit} nodes.')
	}
	n.nodes << NfaNode{}
	return n.nodes.len - 1
}

fn (mut n Nfa) link(from int, to int, set &CharSet) {
	if current := n.nodes[from].out[to] {
		all := current.union_with(set)
		n.nodes[from].out[to] = all
		n.nodes[to].in[from] = all
	} else {
		n.nodes[from].out[to] = unsafe { set }
		n.nodes[to].in[from] = unsafe { set }
	}
}

fn (mut n Nfa) unlink(from int, to int) {
	n.nodes[from].out.delete(to)
	n.nodes[to].in.delete(from)
}

fn (mut n Nfa) unlink_all(node int) {
	for from in n.nodes[node].in.keys() {
		n.unlink(from, node)
	}
	for to in n.nodes[node].out.keys() {
		n.unlink(node, to)
	}
}

// empty_nfa accepts nothing.
pub fn empty_nfa(maximum int) &Nfa {
	return &Nfa{
		maximum: maximum
		nodes:   [NfaNode{}]
	}
}

// all_nfa accepts every word.
pub fn all_nfa(maximum int) &Nfa {
	mut n := empty_nfa(maximum)
	n.link(0, 0, all_set(maximum))
	n.finals[0] = true
	return n
}

@[params]
pub struct NfaOptions {
pub:
	// What an assertion or an unknown does: no path goes through it, or an error.
	disable_assertions bool
	disable_unknowns   bool
	max_nodes          int = 10_000
}

// nfa_of is NFA.fromRegex of a list of alternatives.
pub fn nfa_of(alternatives []&Node, maximum int, options NfaOptions) !&Nfa {
	mut n := &Nfa{
		maximum: maximum
		limit:   options.max_nodes
	}
	n.Part = n.alternatives_part(alternatives, options)!
	return n
}

fn (mut n Nfa) empty_part() !Part {
	return Part{
		initial: n.create_node()!
	}
}

fn (mut n Nfa) alternatives_part(alternatives []&Node, options NfaOptions) !Part {
	if alternatives.len == 0 {
		return n.empty_part()!
	}
	mut base := n.concatenation_part(alternatives[0], options)!
	for a in alternatives[1..] {
		n.union_parts(mut base, n.concatenation_part(a, options)!)
	}
	return base
}

fn (mut n Nfa) concatenation_part(concat &Node, options NfaOptions) !Part {
	if concat.elements.len == 0 {
		mut base := n.empty_part()!
		base.finals[base.initial] = true
		return base
	}
	mut base := n.element_part(concat.elements[0], options)!
	for element in concat.elements[1..] {
		if base.finals.len == 0 {
			break
		}
		if element.kind == .character_class {
			n.check_maximum(element.characters)!
			if element.characters.is_empty() {
				n.make_empty(mut base)
				continue
			}
			s := n.create_node()!
			for f in base.finals.keys() {
				n.link(f, s, element.characters)
			}
			base.finals = {
				s: true
			}
		} else if element.kind in [.assertion, .unknown] {
			options.check_disabled(element)!
			n.make_empty(mut base)
		} else if element.kind != .quantifier || element.max > 0 {
			n.append_part(mut base, n.element_part(element, options)!)
		}
	}
	return base
}

fn (n &Nfa) check_maximum(set &CharSet) ! {
	if set.maximum != n.maximum {
		return error('The maximum of all character sets has to be ${n.maximum}.')
	}
}

fn (o &NfaOptions) check_disabled(element &Node) ! {
	if element.kind == .assertion && !o.disable_assertions {
		return error('Assertions are not supported yet.')
	}
	if element.kind == .unknown && !o.disable_unknowns {
		return error('Unknowns are not supported.')
	}
}

// element_part is createElement, with an empty part where the library gives null.
fn (mut n Nfa) element_part(element &Node, options NfaOptions) !Part {
	match element.kind {
		.alternation {
			return n.alternatives_part(element.alternatives, options)!
		}
		.character_class {
			n.check_maximum(element.characters)!
			if element.characters.is_empty() {
				return n.empty_part()!
			}
			initial := n.create_node()!
			final := n.create_node()!
			n.link(initial, final, element.characters)
			return Part{
				initial: initial
				finals:  {
					final: true
				}
			}
		}
		.quantifier {
			mut base := n.alternatives_part(element.alternatives, options)!
			n.quantify_part(mut base, element.min, element.max)!
			return base
		}
		else {
			options.check_disabled(element)!
			return n.empty_part()!
		}
	}
}

fn (mut n Nfa) make_empty(mut base Part) {
	n.unlink_all(base.initial)
	base.finals.clear()
}

// copy_into is factoryCopy: the nodes of an automaton as new nodes of this one.
fn (mut n Nfa) copy_into(source Automaton) !Part {
	mut copy := n.empty_part()!
	mut copies := {
		source.initial: copy.initial
	}
	mut visited := map[int]bool{}
	mut queue := [source.initial]
	for queue.len > 0 {
		node := queue.pop()
		if node in visited {
			continue
		}
		visited[node] = true
		from := copies[node]
		if source.is_final(node) {
			copy.finals[from] = true
		}
		for link in source.links(node) {
			queue << link.to
			if link.to !in copies {
				copies[link.to] = n.create_node()!
			}
			n.link(from, copies[link.to], link.set)
		}
	}
	n.normalize_part(mut copy)!
	return copy
}

// copy_part is factoryCopyOfSubGraph.
fn (mut n Nfa) copy_part(part &Part) !Part {
	return n.copy_into(&NfaView{
		Part:    *part
		maximum: n.maximum
		nfa:     n
	})!
}

// NfaView is a part of an automaton seen as one.
struct NfaView {
	Part
	maximum int
	nfa     &Nfa
}

fn (v &NfaView) is_final(node int) bool {
	return node in v.finals
}

fn (v &NfaView) links(node int) []Link {
	return v.nfa.links(node)
}

// normalize_part is baseNormalize: no link goes to the initial node.
fn (mut n Nfa) normalize_part(mut base Part) ! {
	if n.nodes[base.initial].in.len == 0 {
		return
	}
	i := n.create_node()!
	for link in n.links(base.initial) {
		n.link(i, if link.to == base.initial { i } else { link.to }, link.set)
	}
	for from in n.nodes[base.initial].in.keys() {
		n.link(from, i, n.nodes[base.initial].in[from] or { continue })
	}
	for from in n.nodes[base.initial].in.keys() {
		n.unlink(from, base.initial)
	}
	if base.initial in base.finals {
		base.finals[i] = true
	}
}

fn (mut n Nfa) append_part(mut base Part, after Part) {
	if base.finals.len == 0 {
		return
	}
	if after.finals.len == 0 {
		n.make_empty(mut base)
		return
	}
	edges := n.links(after.initial)
	for final in base.finals.keys() {
		for edge in edges {
			n.link(final, edge.to, edge.set)
		}
	}
	for edge in edges {
		n.unlink(after.initial, edge.to)
	}
	if after.initial !in after.finals {
		base.finals.clear()
	}
	for f, _ in after.finals {
		if f != after.initial {
			base.finals[f] = true
		}
	}
}

fn (mut n Nfa) union_parts(mut base Part, alternative Part) {
	for f, _ in alternative.finals {
		base.finals[if f == alternative.initial { base.initial } else { f }] = true
	}
	edges := n.links(alternative.initial)
	for edge in edges {
		n.link(base.initial, edge.to, edge.set)
	}
	for edge in edges {
		n.unlink(alternative.initial, edge.to)
	}
	n.reuse_final_states(mut base)
	n.merge_neighbours(mut base, [base.initial], true)
	n.merge_neighbours(mut base, base.finals.keys().filter(n.nodes[it].out.len == 0), false)
}

// reuse_final_states is baseOptimizationReuseFinalStates: one final node without links is enough.
fn (mut n Nfa) reuse_final_states(mut base Part) {
	if base.finals.len < 2 {
		return
	}
	mut reusable := base.finals.keys().filter(it != base.initial && n.nodes[it].out.len == 0)
	if reusable.len < 2 {
		return
	}
	main := reusable.pop()
	for remove in reusable {
		base.finals.delete(remove)
		for from, set in n.nodes[remove].in.clone() {
			// `remove` keeps its links: nothing reaches it.
			n.nodes[from].out.delete(remove)
			n.link(from, main, set)
		}
	}
}

// merge_neighbours is baseOptimizationMergePrefixes, and baseOptimizationMergeSuffixes when it does
// not go forward: the nodes that are reached from the same node by the same characters, and by
// nothing else, are one.
fn (mut n Nfa) merge_neighbours(mut base Part, start []int, forward bool) {
	mut pending := start.clone()
	for pending.len > 0 {
		node := pending.pop()
		links := if forward { &n.nodes[node].out } else { &n.nodes[node].in }
		if links.len < 2 {
			continue
		}
		mut candidates := []int{}
		for other in links.keys() {
			back := if forward { n.nodes[other].in.len } else { n.nodes[other].out.len }
			if back == 1 {
				candidates << other
			}
		}
		for candidates.len >= 2 {
			current := candidates.pop()
			current_set := n.set_between(node, current, forward)
			current_final := current in base.finals
			for i, other in candidates {
				if current_final != (other in base.finals)
					|| !current_set.equals(n.set_between(node, other, forward)) {
					continue
				}
				if forward {
					for edge in n.links(other) {
						n.link(current, edge.to, edge.set)
						n.unlink(other, edge.to)
					}
					n.unlink(node, other)
				} else {
					for from, set in n.nodes[other].in.clone() {
						n.link(from, current, set)
						n.unlink(from, other)
					}
					n.unlink(other, node)
				}
				if current_final {
					base.finals.delete(other)
				}
				// swapRemove
				last := candidates.pop()
				if i < candidates.len {
					candidates[i] = last
				}
				pending << current
				break
			}
		}
	}
}

fn (n &Nfa) set_between(node int, other int, forward bool) &CharSet {
	links := if forward { &n.nodes[node].out } else { &n.nodes[node].in }
	return unsafe { (*links)[other] }
}

fn (mut n Nfa) repeat_part(mut base Part, times f64) ! {
	if times == 0 {
		n.make_empty(mut base)
		base.finals[base.initial] = true
		return
	}
	if times == 1 || base.finals.len == 0 || (base.finals.len == 1 && base.initial in base.finals) {
		return
	}
	optional := base.initial in base.finals
	mut real := base.finals.clone()
	base.finals.delete(base.initial)
	copy := n.copy_part(base)!
	for i := times; i > 2; i-- {
		n.append_part(mut base, n.copy_part(copy)!)
		if optional {
			for f, _ in base.finals {
				real[f] = true
			}
		}
	}
	n.append_part(mut base, copy)
	if optional {
		for f, _ in base.finals {
			real[f] = true
		}
		base.finals = real.move()
	}
}

fn (mut n Nfa) plus_part(base &Part) {
	for f, _ in base.finals {
		if f != base.initial {
			for edge in n.links(base.initial) {
				n.link(f, edge.to, edge.set)
			}
		}
	}
}

fn (n &Nfa) is_plus_part(base &Part) bool {
	initial := &n.nodes[base.initial].out
	for f, _ in base.finals {
		if f == base.initial {
			continue
		}
		if n.nodes[f].out.len != initial.len {
			return false
		}
		for to, _ in n.nodes[f].out {
			if to !in initial {
				return false
			}
		}
	}
	return true
}

fn (mut n Nfa) quantify_part(mut base Part, min_times f64, max f64) ! {
	if max == 0 {
		n.make_empty(mut base)
		base.finals[base.initial] = true
		return
	}
	mut min := min_times
	if base.initial in base.finals {
		min = 0
	} else if min == 0 {
		base.finals[base.initial] = true
	}
	if max == 1 {
		return
	}
	if n.is_plus_part(base) {
		if min <= 1 {
			return
		}
		plus := n.copy_part(base)!
		for f in base.finals.keys() {
			for edge in n.links(f) {
				n.unlink(f, edge.to)
			}
		}
		n.repeat_part(mut base, min - 1)!
		n.append_part(mut base, plus)
		return
	}
	if min == max {
		n.repeat_part(mut base, min)!
	} else if !math.is_inf(max, 1) {
		mut copy := n.copy_part(base)!
		copy.finals[copy.initial] = true
		n.repeat_part(mut copy, max - min)!
		n.repeat_part(mut base, min)!
		n.append_part(mut base, copy)
	} else if min > 1 {
		copy := n.copy_part(base)!
		n.plus_part(copy)
		n.repeat_part(mut base, min - 1)!
		n.append_part(mut base, copy)
	} else {
		n.plus_part(base)
	}
}

// same_maximum is MaxCharacterError.assert.
fn same_maximum(a Automaton, b Automaton) ! {
	if a.maximum != b.maximum {
		return error('Different max character. ${a.maximum} != ${b.maximum}')
	}
}

// copy makes another automaton, with no more than 10,000 nodes.
pub fn (n &Nfa) copy() !&Nfa {
	mut copy := &Nfa{
		maximum: n.maximum
	}
	copy.Part = copy.copy_into(n)!
	return copy
}

// union_with adds the words of another automaton.
pub fn (mut n Nfa) union_with(other &Nfa) ! {
	same_maximum(n, other)!
	if voidptr(n) == voidptr(other) {
		return
	}
	n.begin()
	n.normalize_part(mut n.Part)!
	n.union_parts(mut n.Part, n.copy_into(other)!)
}

// append adds the words of another automaton after those of this one.
pub fn (mut n Nfa) append(other &Nfa) ! {
	same_maximum(n, other)!
	n.begin()
	n.normalize_part(mut n.Part)!
	n.append_part(mut n.Part, n.copy_into(other)!)
}

pub fn (mut n Nfa) quantify(min f64, max f64) ! {
	n.begin()
	n.normalize_part(mut n.Part)!
	n.quantify_part(mut n.Part, min, max)!
}

// begin is the new LimitedNodeFactory of an operation.
fn (mut n Nfa) begin() {
	n.created = 0
	n.limit = 10_000
}

// Intersection makes the nodes of the intersection of two automata when they are asked for.
struct Intersection {
	left  Automaton
	right Automaton
	// 0 is no limit
	max_nodes int
mut:
	pairs [][2]int
	ids   map[u64]int
}

fn new_intersection(left Automaton, right Automaton, max_nodes int) !Intersection {
	same_maximum(left, right)!
	return Intersection{
		left:      left
		right:     right
		max_nodes: max_nodes
		pairs:     [[left.initial, right.initial]!]
		ids:       {
			pair_key(left.initial, right.initial): 0
		}
	}
}

fn pair_key(left int, right int) u64 {
	return (u64(u32(left)) << 32) | u64(u32(right))
}

fn (x &Intersection) is_final(node int) bool {
	return x.left.is_final(x.pairs[node][0]) && x.right.is_final(x.pairs[node][1])
}

// links has the links of a node, those to the same node together.
fn (mut x Intersection) links(node int) ![]Link {
	mut out := map[int]&CharSet{}
	pair := x.pairs[node]
	right := x.right.links(pair[1])
	for l in x.left.links(pair[0]) {
		for r in right {
			set := if voidptr(l.set) == voidptr(r.set) { l.set } else { l.set.intersect(r.set) }
			if set.is_empty() {
				continue
			}
			key := pair_key(l.to, r.to)
			to := x.ids[key] or {
				if x.max_nodes > 0 && x.pairs.len > x.max_nodes {
					return error('The MapFABuilder is not allowed to create more than ${x.max_nodes} nodes.')
				}
				x.pairs << [l.to, r.to]!
				x.ids[key] = x.pairs.len - 1
				x.pairs.len - 1
			}
			if current := out[to] {
				out[to] = current.union_with(set)
			} else {
				out[to] = set
			}
		}
	}
	mut links := []Link{cap: out.len}
	for to, set in out {
		links << Link{to, set}
	}
	return links
}

// first_characters are the characters that the accepted words can start with, and whether the empty
// word is accepted: two automata without a first character in common accept no word in common but
// that one.
pub fn (n &Nfa) first_characters() (&CharSet, bool) {
	mut set := empty_set(n.maximum)
	for _, out in n.nodes[n.initial].out {
		set = set.union_with(out)
	}
	return set, n.initial in n.finals
}

// is_disjoint_with is isDisjointWith: no word is accepted by both.
pub fn is_disjoint_with(left Automaton, right Automaton) !bool {
	mut x := new_intersection(left, right, 10_000)!
	mut visited := map[int]bool{}
	mut now := [0]
	for now.len > 0 {
		mut next := []int{}
		for node in now {
			if node in visited {
				continue
			}
			visited[node] = true
			if x.is_final(node) {
				return false
			}
			for link in x.links(node)! {
				next << link.to
			}
		}
		now = unsafe { next }
	}
	return true
}

// nfa_of_intersection is NFA.fromIntersection.
pub fn nfa_of_intersection(left Automaton, right Automaton) !&Nfa {
	mut x := new_intersection(left, right, 0)!
	mut n := &Nfa{
		maximum: left.maximum
	}
	n.initial = n.create_node()!
	if x.is_final(0) {
		n.finals[0] = true
	}
	// The nodes have the same indexes in both.
	mut visited := map[int]bool{}
	mut queue := [0]
	for queue.len > 0 {
		node := queue.pop()
		if node in visited {
			continue
		}
		visited[node] = true
		links := x.links(node)!
		for n.nodes.len < x.pairs.len {
			created := n.create_node()!
			if x.is_final(created) {
				n.finals[created] = true
			}
		}
		for link in links {
			n.link(node, link.to, link.set)
			queue << link.to
		}
	}
	n.remove_unreachable()
	n.normalize_part(mut n.Part)!
	n.reuse_final_states(mut n.Part)
	return n
}

fn (mut n Nfa) remove_unreachable() {
	if n.finals.len == 0 {
		n.make_empty(mut n.Part)
		return
	}
	mut from_initial := map[int]bool{}
	mut queue := [n.initial]
	for queue.len > 0 {
		node := queue.pop()
		if node !in from_initial {
			from_initial[node] = true
			queue << n.nodes[node].out.keys()
		}
	}
	mut visited := map[int]bool{}
	mut reachable := map[int]bool{}
	queue = n.finals.keys()
	for queue.len > 0 {
		node := queue.pop()
		if node in visited {
			continue
		}
		visited[node] = true
		if node in from_initial {
			reachable[node] = true
			queue << n.nodes[node].in.keys()
		}
	}
	if n.initial !in reachable {
		n.make_empty(mut n.Part)
		return
	}
	for node, _ in reachable {
		for to in n.nodes[node].out.keys() {
			if to !in reachable {
				n.unlink_all(to)
			}
		}
		for from in n.nodes[node].in.keys() {
			if from !in reachable {
				n.unlink_all(from)
			}
		}
	}
	for f in n.finals.keys() {
		if f !in reachable {
			n.finals.delete(f)
		}
	}
}
