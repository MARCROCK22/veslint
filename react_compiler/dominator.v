module react_compiler

// Ports of Dominator.ts and ComputeUnconditionalBlocks.ts: the dominators of the blocks of a function,
// and the post-dominators, whose entry is a node after every exit. (Cooper, Harvey and Kennedy, "A
// Simple, Fast Dominance Algorithm".)

// Dominators is a Dominator (`root` is the entry) or a PostDominator (`root` is the exit).
pub struct Dominators {
pub:
	root int
mut:
	nodes map[int]int
}

// get is the immediate dominator of a block, no_id for the root.
pub fn (d &Dominators) get(id int) !int {
	dominator := d.nodes[id] or { return invariant_error('Unknown node', '', generated_source) }
	return if dominator == id { no_id } else { dominator }
}

struct DominatorGraph {
	entry int
mut:
	preds map[int][]int // in order; the index of a node is its position
	index map[int]int
}

pub fn compute_dominator_tree(func &HIRFunction) !&Dominators {
	mut graph := DominatorGraph{
		entry: func.body.entry
	}
	for id, block in func.body.blocks {
		graph.index[id] = graph.index.len
		graph.preds[id] = block.preds
	}
	return &Dominators{
		root:  graph.entry
		nodes: graph.immediate_dominators()!
	}
}

pub fn compute_post_dominator_tree(func &HIRFunction, include_throws_as_exit_node bool) !&Dominators {
	mut env := func.env
	after_exits := env.next_block_id()
	mut preds := map[int][]int{}
	mut exits := []int{}
	for id, block in func.body.blocks {
		mut list := []int{}
		for successor in each_terminal_successor(block.terminal) {
			if successor !in list {
				list << successor
			}
		}
		if block.terminal.kind == .return_
			|| (block.terminal.kind == .throw_ && include_throws_as_exit_node) {
			list << after_exits
			exits << id
		}
		preds[id] = list
	}
	// The reverse postorder of the reversed graph, from the exit.
	mut visited := {
		after_exits: true
	}
	mut postorder := []int{cap: preds.len + 1}
	mut stack := [SuccessorsFrame{after_exits, exits, 0}]
	for stack.len > 0 {
		top := stack.len - 1
		if stack[top].next == stack[top].successors.len {
			postorder << stack[top].id
			stack.pop()
			continue
		}
		successor := stack[top].successors[stack[top].next]
		stack[top].next++
		if successor in visited {
			continue
		}
		visited[successor] = true
		stack << SuccessorsFrame{successor, func.body.block(successor).preds, 0}
	}
	mut graph := DominatorGraph{
		entry: after_exits
	}
	for i := postorder.len - 1; i >= 0; i-- {
		id := postorder[i]
		graph.index[id] = graph.index.len
		graph.preds[id] = preds[id] or { []int{} }
	}
	mut nodes := graph.immediate_dominators()!
	if !include_throws_as_exit_node {
		for id, _ in func.body.blocks {
			if id !in nodes {
				nodes[id] = id
			}
		}
	}
	return &Dominators{
		root:  after_exits
		nodes: nodes
	}
}

struct SuccessorsFrame {
	id         int
	successors []int
mut:
	next int
}

fn (g &DominatorGraph) immediate_dominators() !map[int]int {
	mut nodes := map[int]int{}
	nodes[g.entry] = g.entry
	mut changed := true
	for changed {
		changed = false
		for id, preds in g.preds {
			if id == g.entry {
				continue
			}
			mut idom := no_id
			for pred in preds {
				if pred in nodes {
					idom = pred
					break
				}
			}
			if idom == no_id {
				return invariant_error('At least one predecessor must have been visited for block ${id}',
					'', generated_source)
			}
			for pred in preds {
				if pred != idom && pred in nodes {
					idom = g.intersect(pred, idom, nodes)
				}
			}
			if nodes[id] or { no_id } != idom {
				nodes[id] = idom
				changed = true
			}
		}
	}
	return nodes
}

fn (g &DominatorGraph) intersect(a int, b int, nodes map[int]int) int {
	mut x := a
	mut y := b
	for x != y {
		for g.index[x] > g.index[y] {
			x = nodes[x]
		}
		for g.index[y] > g.index[x] {
			y = nodes[y]
		}
	}
	return x
}

// compute_unconditional_blocks has the blocks that always run when the function does (a throw does not
// count). It takes a block id of the environment.
pub fn compute_unconditional_blocks(func &HIRFunction) !map[int]bool {
	mut unconditional := map[int]bool{}
	dominators := compute_post_dominator_tree(func, false)!
	mut current := func.body.entry
	for current != no_id && current != dominators.root {
		if current in unconditional {
			return invariant_error('Internal error: non-terminating loop in ComputeUnconditionalBlocks',
				'', generated_source)
		}
		unconditional[current] = true
		current = dominators.get(current)!
	}
	return unconditional
}
