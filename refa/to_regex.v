module refa

import math

// toRegex of refa: an expression that accepts the words of an automaton, by state elimination.

const union_transformers = [Transformer.union_characters, .factor_out, .move_up_empty, .inline]
const full_optimize_transformers = [Transformer.inline, .union_characters, .factor_out, .move_up_empty,
	.nested_quantifiers, .merge_with_quantifier]

// The transitions are elements or concatenations.
struct RegexNode {
mut:
	out map[int]&Node
	in  map[int]&Node
}

struct Eliminator {
	max_nodes int = 10_000
mut:
	nodes   []RegexNode
	final   int
	left    map[int]bool
	created int
	context TransformContext
}

fn (mut e Eliminator) count() ! {
	e.created++
	if e.created > e.max_nodes {
		return error('The toRegex operation is not allowed to create more than ${e.max_nodes} nodes.')
	}
}

fn (mut e Eliminator) concat_of(elements []&Node) !&Node {
	e.count()!
	return new_concatenation(elements)
}

fn (mut e Eliminator) quantifier_of(alternatives []&Node, min f64, max f64) !&Node {
	e.count()!
	return new_quantifier(min, max, false, alternatives)
}

fn (mut e Eliminator) copy(t &Node) !&Node {
	e.count()!
	mut alternatives := []&Node{cap: t.alternatives.len}
	for a in t.alternatives {
		alternatives << e.copy(a)!
	}
	mut elements := []&Node{cap: t.elements.len}
	for a in t.elements {
		elements << e.copy(a)!
	}
	return &Node{
		...*t
		alternatives: alternatives
		elements:     elements
		lazy:         false
	}
}

fn (mut e Eliminator) create_node() int {
	e.nodes << RegexNode{}
	return e.nodes.len - 1
}

fn (mut e Eliminator) link(from int, to int, transition &Node) {
	e.nodes[from].out[to] = unsafe { transition }
	e.nodes[to].in[from] = unsafe { transition }
}

fn (mut e Eliminator) unlink(from int, to int) ?&Node {
	t := e.nodes[from].out[to] or { return none }
	e.nodes[from].out.delete(to)
	e.nodes[to].in.delete(from)
	return t
}

// depth_first is DFS: the nodes that are reached from one, in the order of their first visit.
fn depth_first(root int, next fn (node int) ![]int) ![]int {
	mut visited := map[int]bool{}
	mut lists := [][]int{}
	mut at := []int{}
	mut order := []int{}
	mut node := root
	for {
		visited[node] = true
		order << node
		lists << next(node)!
		at << 0
		mut found := false
		for lists.len > 0 && !found {
			list := lists.last()
			for at.last() < list.len {
				node = list[at.last()]
				at[at.len - 1]++
				if node !in visited {
					found = true
					break
				}
			}
			if !found {
				lists.pop()
				at.pop()
			}
		}
		if !found {
			return order
		}
	}
	return order
}

fn compare_links(a Link, b Link) int {
	len := math.min(a.set.ranges.len, b.set.ranges.len)
	for i in 0 .. len {
		x, y := a.set.ranges[i], b.set.ranges[i]
		if x.min != y.min {
			return x.min - y.min
		}
		if x.max != y.max {
			return x.max - y.max
		}
	}
	return a.set.ranges.len - b.set.ranges.len
}

fn sorted_links(source Automaton, node int) []Link {
	mut links := source.links(node)
	stable_sort(mut links, compare_links)
	return links
}

// to_regex gives an expression for the words of an automaton; it fails when it needs too many nodes.
pub fn to_regex(source Automaton) !&Node {
	mut e := &Eliminator{}
	mut expression := e.expression_of(source)!
	transform(full_optimize_transformers, mut expression)!
	return expression
}

fn (mut e Eliminator) expression_of(source Automaton) !&Node {
	if !e.create_nodes(source)! {
		e.count()!
		return new_expression([])
	}
	e.eliminate()!
	if e.nodes[e.final].in.len != 1 {
		return error('State elimination failed.')
	}
	t := e.nodes[e.final].in[0] or { return error('State elimination failed.') }
	e.count()!
	return match t.kind {
		.alternation { new_expression(t.alternatives) }
		.concatenation { new_expression([t]) }
		else { new_expression([e.concat_of([t])!]) }
	}
}

// create_nodes is createNodeList: node 0 is the initial one. It is false when nothing is accepted.
fn (mut e Eliminator) create_nodes(source Automaton) !bool {
	initial := e.create_node()
	start := e.create_node()
	e.link(initial, start, e.concat_of([])!)
	mut names := {
		source.initial: start
	}
	mut finals := map[int]bool{}
	mut maximum := -1
	order := depth_first(source.initial, fn [source] (node int) ![]int {
		return sorted_links(source, node).map(it.to)
	})!
	for node in order {
		if node !in names {
			names[node] = e.create_node()
		}
		from := names[node]
		if source.is_final(node) {
			finals[from] = true
		}
		for link in sorted_links(source, node) {
			if link.to !in names {
				names[link.to] = e.create_node()
			}
			if maximum < 0 {
				maximum = link.set.maximum
			}
			e.count()!
			e.link(from, names[link.to], new_character_class(link.set))
		}
	}
	if finals.len == 0 {
		return false
	}
	e.final = e.create_node()
	for f, _ in finals {
		e.link(f, e.final, e.concat_of([])!)
	}
	e.context = TransformContext{
		maximum: if maximum < 0 { 0 } else { maximum }
	}
	mut alive := map[int]bool{}
	for node in depth_first(e.final, fn [e] (node int) ![]int {
		return e.nodes[node].in.keys()
	})! {
		alive[node] = true
	}
	dead := depth_first(initial, fn [e] (node int) ![]int {
		return e.nodes[node].out.keys()
	})!.filter(it !in alive)
	for node in dead {
		for to in e.nodes[node].out.keys() {
			e.unlink(node, to)
		}
		for from in e.nodes[node].in.keys() {
			e.unlink(from, node)
		}
	}
	return true
}

fn unwrap_transition(t &Node) &Node {
	if t.kind == .concatenation && t.elements.len == 1 {
		return unwrap_transition(t.elements[0])
	}
	if t.kind == .alternation && t.alternatives.len == 1 {
		return unwrap_transition(t.alternatives[0])
	}
	return unsafe { t }
}

// concat_elements are the elements that a transition adds to a concatenation.
fn concat_elements(t &Node) []&Node {
	return if t.kind == .concatenation { t.elements } else { [unsafe { t }] }
}

fn (mut e Eliminator) concat(a &Node, b &Node) !&Node {
	if a.kind == .concatenation && a.elements.len == 0 {
		return unsafe { b }
	}
	if a.kind != .concatenation {
		if b.kind != .concatenation {
			e.count()!
		} else if b.elements.len == 0 {
			return unsafe { a }
		}
	}
	mut elements := concat_elements(a).clone()
	elements << concat_elements(b)
	mut result := new_concatenation(elements)
	e.context.apply([.merge_with_quantifier], mut result)
	return unwrap_transition(result)
}

fn (mut e Eliminator) to_concatenation(a &Node) !&Node {
	if a.kind == .concatenation {
		return unsafe { a }
	}
	if a.kind == .alternation && a.alternatives.len == 1 {
		return a.alternatives[0]
	}
	return e.concat_of([unsafe { a }])!
}

fn (mut e Eliminator) union_of(a &Node, b &Node) !&Node {
	if a.kind == .character_class && b.kind == .character_class {
		mut result := unsafe { a }
		result.characters = a.characters.union_with(b.characters)
		return result
	}
	mut alternatives := []&Node{}
	if a.kind == .alternation {
		if a.alternatives.len == 0 {
			return unsafe { b }
		}
		alternatives << a.alternatives
		if b.kind == .alternation {
			if b.alternatives.len == 0 {
				return unsafe { a }
			}
			alternatives << b.alternatives
		} else {
			alternatives << e.to_concatenation(b)!
		}
	} else if b.kind == .alternation {
		if b.alternatives.len == 0 {
			return unsafe { a }
		}
		alternatives << b.alternatives
		alternatives << e.to_concatenation(a)!
	} else {
		alternatives << e.to_concatenation(a)!
		alternatives << e.to_concatenation(b)!
		e.count()!
	}
	mut result := new_alternation(alternatives)
	e.context.apply(union_transformers, mut result)
	return unwrap_transition(result)
}

// repeat is star (min 0) and plus (min 1).
fn (mut e Eliminator) repeat(a &Node, min f64) !&Node {
	mut alternatives := []&Node{}
	match a.kind {
		.quantifier {
			if a.max == 0 {
				return e.concat_of([])!
			}
			if a.min == 0 || a.min == 1 {
				mut result := unsafe { a }
				if min == 0 {
					result.min = 0
				}
				result.max = math.inf(1)
				return result
			}
			alternatives = [e.to_concatenation(a)!]
		}
		.alternation {
			alternatives = unsafe { a.alternatives }
		}
		.concatenation {
			if a.elements.len == 0 {
				return unsafe { a }
			}
			alternatives = [unsafe { a }]
		}
		else {
			alternatives = [e.to_concatenation(a)!]
		}
	}

	mut result := e.quantifier_of(alternatives, min, math.inf(1))!
	e.context.apply([.nested_quantifiers], mut result)
	return unwrap_transition(result)
}

fn (mut e Eliminator) link_with_union(from int, to int, transition &Node) ! {
	if current := e.unlink(from, to) {
		e.link(from, to, e.union_of(current, transition)!)
	} else {
		e.link(from, to, transition)
	}
}

// remove_reflexive is removeTrivialReflexiveTransition.
fn (mut e Eliminator) remove_reflexive(state int) ! {
	ins, outs := e.nodes[state].in.len, e.nodes[state].out.len
	if state !in e.nodes[state].out || (ins != 2 && outs != 2) {
		return
	}
	t := e.unlink(state, state) or { return }
	in_state := e.nodes[state].in.keys()[0] or { return }
	out_state := e.nodes[state].out.keys()[0] or { return }
	in_t := e.nodes[state].in[in_state] or { return }
	out_t := e.nodes[state].out[out_state] or { return }
	if ins == 2 && in_t.structurally_equal(t) {
		e.link(in_state, state, e.repeat(t, 1)!)
	} else if outs == 2 {
		e.link(state, out_state, if t.structurally_equal(out_t) {
			e.repeat(t, 1)!
		} else {
			e.concat(e.repeat(t, 0)!, out_t)!
		})
	} else {
		e.link(in_state, state, e.concat(in_t, e.repeat(t, 0)!)!)
	}
}

fn (mut e Eliminator) trivial_operations(states []int) ! {
	mut pending := states.clone()
	for pending.len > 0 {
		mut next := map[int]bool{}
		for state in pending {
			if state !in e.left {
				continue
			}
			e.remove_reflexive(state)!
			// removeTrivialConcat
			if e.nodes[state].in.len == 1 && e.nodes[state].out.len == 1 {
				in_state := e.nodes[state].in.keys()[0]
				out_state := e.nodes[state].out.keys()[0]
				in_t := e.unlink(in_state, state) or { continue }
				out_t := e.unlink(state, out_state) or { continue }
				e.link_with_union(in_state, out_state, e.concat(in_t, out_t)!)!
				e.left.delete(state)
				next[in_state] = true
				next[out_state] = true
			}
		}
		pending = next.keys()
	}
}

fn (mut e Eliminator) remove_state(state int) ![]int {
	mut affected := map[int]bool{}
	for n in e.nodes[state].in.keys() {
		affected[n] = true
	}
	for n in e.nodes[state].out.keys() {
		affected[n] = true
	}
	affected.delete(state)
	mut star := unsafe { &Node(nil) }
	if t := e.unlink(state, state) {
		star = e.repeat(t, 0)!
	}
	ins := e.nodes[state].in.clone()
	outs := e.nodes[state].out.clone()
	for in_state, in_t in ins {
		for out_state, out_t in outs {
			before := e.copy(in_t)!
			mut after := unsafe { &Node(nil) }
			if star != unsafe { nil } {
				middle := e.copy(star)!
				after = e.concat(middle, e.copy(out_t)!)!
			} else {
				after = e.copy(out_t)!
			}
			e.link_with_union(in_state, out_state, e.concat(before, after)!)!
		}
	}
	for in_state, _ in ins {
		e.unlink(in_state, state)
	}
	for out_state, _ in outs {
		e.unlink(state, out_state)
	}
	e.left.delete(state)
	return affected.keys()
}

fn (mut e Eliminator) eliminate() ! {
	for node in depth_first(0, fn [e] (node int) ![]int {
		return e.nodes[node].out.keys()
	})! {
		if node != 0 && node != e.final {
			e.left[node] = true
		}
	}
	e.trivial_operations(e.left.keys())!
	for e.left.len > 0 {
		mut picked := -1
		mut least := i64(max_i64)
		for state, _ in e.left {
			ins, outs := i64(e.nodes[state].in.len), i64(e.nodes[state].out.len)
			cost := if state in e.nodes[state].out {
				(ins - 1) * (outs - 1) * 3
			} else {
				ins * outs * 2
			}
			if cost < least {
				picked = state
				least = cost
			}
		}
		e.trivial_operations(e.remove_state(picked)!)!
	}
}
