module refa

// The deterministic finite automata of refa.

struct DfaLink {
	range CharRange
	to    int
}

@[heap]
pub struct Dfa {
pub:
	maximum int
mut:
	initial int
	finals  map[int]bool
	// The links of a node are in the order of the characters; those next to each other go to
	// different nodes.
	nodes [][]DfaLink
}

fn (d &Dfa) is_final(node int) bool {
	return node in d.finals
}

// links is CharMap.invert: in the order of the first characters.
fn (d &Dfa) links(node int) []Link {
	mut ranges := map[int][]CharRange{}
	for link in d.nodes[node] {
		ranges[link.to] << link.range
	}
	mut out := []Link{cap: ranges.len}
	for to, list in ranges {
		out << Link{to, &CharSet{
			maximum: d.maximum
			ranges:  list
		}}
	}
	return out
}

fn merged_links(links []DfaLink) []DfaLink {
	mut out := []DfaLink{cap: links.len}
	for link in links {
		if out.len > 0 && out.last().to == link.to && out.last().range.max + 1 == link.range.min {
			out[out.len - 1] = DfaLink{CharRange{out.last().range.min, link.range.max}, link.to}
		} else {
			out << link
		}
	}
	return out
}

// dfa_of is DFA.fromFA.
pub fn dfa_of(source Automaton, max_nodes int) !&Dfa {
	mut links := map[int][]Link{}
	return deterministic(source.initial, source.maximum, max_nodes, fn [source, mut links] (node int) ![]Link {
		return links[node] or {
			list := source.links(node)
			links[node] = list
			list
		}
	}, fn [source] (node int) bool {
		return source.is_final(node)
	})!
}

// dfa_of_intersection is DFA.fromIntersection of two NFAs.
pub fn dfa_of_intersection(left Automaton, right Automaton, max_nodes int) !&Dfa {
	mut x := new_intersection(left, right, 0)!
	mut all := [][]Link{}
	mut visited := map[int]bool{}
	mut queue := [0]
	for queue.len > 0 {
		node := queue.pop()
		if node in visited {
			continue
		}
		visited[node] = true
		links := x.links(node)!
		for all.len < x.pairs.len {
			all << []Link{}
		}
		all[node] = links
		queue << links.map(it.to)
	}
	finals := []bool{len: x.pairs.len, init: x.is_final(index)}
	return deterministic(0, left.maximum, max_nodes, fn [all] (node int) ![]Link {
		return all[node]
	}, fn [finals] (node int) bool {
		return finals[node]
	})!
}

// deterministic is DFA.fromTransitionIterator with makeDeterministic.
fn deterministic(initial int, maximum int, max_nodes int, links_of fn (node int) ![]Link, is_final fn (node int) bool) !&Dfa {
	// getInfo: the sets of the links, and the nodes in the order of the traversal
	mut sets := []&CharSet{}
	mut known := map[voidptr]bool{}
	mut ids := map[int]int{}
	mut queue := [initial]
	for queue.len > 0 {
		node := queue.pop()
		if node in ids {
			continue
		}
		ids[node] = ids.len
		for link in links_of(node)! {
			if voidptr(link.set) !in known {
				known[voidptr(link.set)] = true
				sets << link.set
			}
			queue << link.to
		}
	}
	alphabet := new_char_base(sets)
	mut d := &Dfa{
		maximum: maximum
		nodes:   [[]DfaLink{}]
	}
	if max_nodes < 1 {
		return error('The DFA is not allowed to create more than ${max_nodes} nodes.')
	}
	if is_final(initial) {
		d.finals[0] = true
	}
	mut inputs := [[initial]]
	mut index := {
		ids[initial].str(): 0
	}
	mut visited := map[int]bool{}
	queue = [0]
	for queue.len > 0 {
		node := queue.pop()
		if node in visited {
			continue
		}
		visited[node] = true
		mut links := []DfaLink{}
		mut all := []Link{}
		for input in inputs[node] {
			all << links_of(input)!
		}
		for set in alphabet.sets {
			c := set.ranges[0].min
			mut nodes := []int{}
			for link in all {
				if link.set.has(c) {
					nodes << link.to
				}
			}
			if nodes.len == 0 {
				continue
			}
			if nodes.len > 1 {
				nodes.sort_with_compare(fn [ids] (a &int, b &int) int {
					return ids[*a] - ids[*b]
				})
				mut unique := []int{cap: nodes.len}
				for n in nodes {
					if unique.len == 0 || unique.last() != n {
						unique << n
					}
				}
				nodes = unsafe { unique }
			}
			key := nodes.map(ids[it].str()).join(',')
			to := index[key] or {
				if d.nodes.len + 1 > max_nodes {
					return error('The DFA is not allowed to create more than ${max_nodes} nodes.')
				}
				d.nodes << []DfaLink{}
				created := d.nodes.len - 1
				if nodes.any(is_final(it)) {
					d.finals[created] = true
				}
				index[key] = created
				inputs << nodes
				created
			}
			for range in set.ranges {
				links << DfaLink{range, to}
			}
		}
		links.sort(a.range.min < b.range.min)
		d.nodes[node] = merged_links(links)
		queue << d.nodes[node].map(it.to)
	}
	return d
}

// structurally_equal tells if the automata are the same but for the names of the nodes.
pub fn (d &Dfa) structurally_equal(other &Dfa) bool {
	if d.finals.len != other.finals.len {
		return false
	}
	mut visited := map[int]bool{}
	// The next link to look at of the pairs of nodes on the path.
	mut stack := [[d.initial, other.initial, -1]!]
	for stack.len > 0 {
		top := stack.last()
		a, b, at := top[0], top[1], top[2]
		if at < 0 {
			if a in visited {
				stack.pop()
				continue
			}
			visited[a] = true
			if d.is_final(a) != other.is_final(b) || d.nodes[a].len != other.nodes[b].len {
				return false
			}
		}
		next := at + 1
		if next >= d.nodes[a].len {
			stack.pop()
			continue
		}
		stack[stack.len - 1] = [a, b, next]!
		x, y := d.nodes[a][next], other.nodes[b][next]
		if x.range != y.range {
			return false
		}
		stack << [x.to, y.to, -1]!
	}
	return true
}

fn (mut d Dfa) remove_unreachable() {
	if d.finals.len == 0 {
		d.nodes[d.initial] = []
		return
	}
	mut sources := map[int][]int{}
	mut nodes := []int{}
	mut visited := map[int]bool{}
	mut queue := [d.initial]
	for queue.len > 0 {
		node := queue.pop()
		if node in visited {
			continue
		}
		visited[node] = true
		nodes << node
		for link in d.nodes[node] {
			sources[link.to] << node
			queue << link.to
		}
	}
	for f in d.finals.keys() {
		if f !in visited {
			d.finals.delete(f)
		}
	}
	if d.finals.len == 0 {
		d.nodes[d.initial] = []
		return
	}
	mut alive := map[int]bool{}
	queue = d.finals.keys()
	for queue.len > 0 {
		node := queue.pop()
		if node !in alive {
			alive[node] = true
			queue << sources[node]
		}
	}
	for node in nodes {
		d.nodes[node] = d.nodes[node].filter(it.to in alive)
	}
}

// minimize joins the nodes from which the same words are accepted.
pub fn (mut d Dfa) minimize() {
	d.remove_unreachable()
	if d.nodes[d.initial].len == 0 {
		return
	}
	mut nodes := []int{}
	mut visited := map[int]bool{}
	mut queue := [d.initial]
	for queue.len > 0 {
		node := queue.pop()
		if node !in visited {
			visited[node] = true
			nodes << node
			queue << d.nodes[node].map(it.to)
		}
	}
	// The classes are divided by where their nodes go, until nothing changes.
	mut class := map[int]int{}
	for node in nodes {
		class[node] = if node in d.finals { 1 } else { 0 }
	}
	mut count := 0
	for {
		mut classes := map[string]int{}
		mut next := map[int]int{}
		for node in nodes {
			links := merged_links(d.nodes[node].map(DfaLink{it.range, class[it.to]}))
			key := '${class[node]} ${links.map('${it.range.min}-${it.range.max}:${it.to}').join(' ')}'
			if key !in classes {
				classes[key] = classes.len
			}
			next[node] = classes[key]
		}
		class = next.move()
		if classes.len == count {
			break
		}
		count = classes.len
	}
	if count == nodes.len {
		return
	}
	mut first := map[int]int{}
	for node in nodes {
		if class[node] !in first {
			first[class[node]] = node
		}
	}
	for _, node in first {
		d.nodes[node] = merged_links(d.nodes[node].map(DfaLink{it.range, first[class[it.to]]}))
	}
	mut finals := map[int]bool{}
	for f, _ in d.finals {
		finals[first[class[f]]] = true
	}
	d.finals = finals.move()
}
