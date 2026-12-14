module react_compiler

// Port of ControlDominators.ts: the values that decide whether a block runs. Upstream takes a function
// that says which values matter; here control_places gives them, and the pass looks.
//
// Upstream looks at every ancestor of every block. Here a search stays in the blocks that the target
// post-dominates, which are the ones below it in the tree: the successors of such a block are also there
// (or are the target), so no other block leads to one, and the order of the visits, which the result
// depends on, is the same. A block that never reaches an exit has no post-dominator and nothing below it.

// The blocks are numbered in their order; the lists below are by that number.
struct ControlDominators {
	func   &HIRFunction
	index  map[int]int // of a block
	ids    []int
	preds  [][]int
	parent []int // the immediate post-dominator; the number of blocks for the exit, -1 for none
	first  []int // the numbers of a block and of the ones below it in the tree: first .. last
	last   []int
mut:
	places map[int][]&Place // by block
	// The blocks of the current search have its number.
	search   int
	visited  []int
	found    []int
	frontier []int
}

fn new_control_dominators(func &HIRFunction) !&ControlDominators {
	post_dominators := compute_post_dominator_tree(func, false)!
	ids := func.body.blocks.keys()
	n := ids.len
	mut numbers := map[int]int{} // not `index`: tests/v-bugs/25
	for i, id in ids {
		numbers[id] = i
	}
	numbers[post_dominators.root] = n
	mut preds := [][]int{cap: n}
	mut parent := []int{cap: n}
	mut below := [][]int{len: n + 1}
	for i, id in ids {
		preds << func.body.block(id).preds.map(numbers[it])
		dominator := post_dominators.get(id)!
		at := if dominator == no_id { -1 } else { numbers[dominator] }
		parent << at
		if at >= 0 {
			below[at] << i
		}
	}
	mut first := []int{len: n + 1}
	mut last := []int{len: n + 1}
	mut next := 0
	mut stack := [n]
	for stack.len > 0 {
		i := stack.pop()
		if i < 0 {
			last[-i - 1] = next
			continue
		}
		next++
		first[i] = next
		stack << -i - 1
		stack << below[i]
	}
	return &ControlDominators{
		func:     func
		index:    numbers
		ids:      ids
		preds:    preds
		parent:   parent
		first:    first
		last:     last
		visited:  []int{len: n}
		found:    []int{len: n}
		frontier: []int{len: n}
	}
}

// control_places are the tests of the branches that may or may not reach a block: the block is controlled
// by a value if one of them is.
fn (mut c ControlDominators) control_places(id int) ![]&Place {
	if known := c.places[id] {
		return known
	}
	mut places := []&Place{}
	for frontier in c.post_dominator_frontier(c.index[id] or { return places }) {
		terminal := c.func.body.block(c.ids[frontier]).terminal
		match terminal.kind {
			.if_, .branch, .switch_ {
				places << each_terminal_operand(terminal)
			}
			else {}
		}
	}
	c.places[id] = places
	return places
}

// post_dominator_frontier are the last blocks from which the execution may not reach `target`.
fn (mut c ControlDominators) post_dominator_frontier(target int) []int {
	mut blocks := c.post_dominators_of(target)
	if c.found[target] != c.search {
		blocks << target
	}
	mut frontier := []int{}
	for i in blocks {
		for pred in c.preds[i] {
			if c.found[pred] != c.search && c.frontier[pred] != c.search {
				c.frontier[pred] = c.search
				frontier << pred
			}
		}
	}
	return frontier
}

// post_dominators_of are the blocks that the target post-dominates; they have the number of the search in
// `found`.
fn (mut c ControlDominators) post_dominators_of(target int) []int {
	c.search++
	mut result := []int{}
	if c.parent[target] < 0 {
		// Upstream takes a block without a post-dominator for its own, so a loop of one block is found.
		if target in c.preds[target] {
			c.found[target] = c.search
			result << target
		}
		return result
	}
	mut queue := [target]
	for at := 0; at < queue.len; at++ {
		current := queue[at]
		if c.visited[current] == c.search {
			continue
		}
		c.visited[current] = c.search
		for pred in c.preds[current] {
			if c.parent[pred] < 0 || c.first[pred] <= c.first[target]
				|| c.first[pred] > c.last[target] {
				continue
			}
			parent := c.parent[pred]
			if c.found[pred] != c.search && (parent == target || c.found[parent] == c.search) {
				c.found[pred] = c.search
				result << pred
			}
			if c.visited[pred] != c.search {
				queue << pred
			}
		}
	}
	return result
}
