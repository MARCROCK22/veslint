module react_compiler

// Port of ControlDominators.ts: the values that decide whether a block runs. Upstream takes a function
// that says which values matter; here control_places gives them, and the pass looks.

struct ControlDominators {
	func            &HIRFunction
	post_dominators &Dominators
mut:
	places map[int][]&Place // by block
}

fn new_control_dominators(func &HIRFunction) !&ControlDominators {
	return &ControlDominators{
		func:            func
		post_dominators: compute_post_dominator_tree(func, false)!
	}
}

// control_places are the tests of the branches that may or may not reach a block: the block is controlled
// by a value if one of them is.
fn (mut c ControlDominators) control_places(id int) ![]&Place {
	if known := c.places[id] {
		return known
	}
	mut places := []&Place{}
	for frontier in c.post_dominator_frontier(id)! {
		terminal := c.func.body.block(frontier).terminal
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
fn (c &ControlDominators) post_dominator_frontier(target int) ![]int {
	post_dominators := c.post_dominators_of(target)!
	mut frontier := map[int]bool{}
	mut blocks := post_dominators.keys()
	if target !in post_dominators {
		blocks << target
	}
	for id in blocks {
		for pred in c.func.body.block(id).preds {
			if pred !in post_dominators {
				frontier[pred] = true
			}
		}
	}
	return frontier.keys()
}

fn (c &ControlDominators) post_dominators_of(target int) !map[int]bool {
	mut result := map[int]bool{}
	mut visited := map[int]bool{}
	mut queue := [target]
	for at := 0; at < queue.len; at++ {
		current := queue[at]
		if current in visited {
			continue
		}
		visited[current] = true
		for pred in c.func.body.block(current).preds {
			dominator := c.post_dominators.get(pred)!
			post_dominator := if dominator == no_id { pred } else { dominator }
			if post_dominator == target || post_dominator in result {
				result[pred] = true
			}
			if pred !in visited {
				queue << pred
			}
		}
	}
	return result
}
