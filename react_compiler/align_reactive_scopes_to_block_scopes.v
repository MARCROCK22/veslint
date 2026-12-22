module react_compiler

// Port of AlignReactiveScopesToBlockScopesHIR.ts: the range of a scope starts and ends at the same level of
// the blocks of the source, so that the scope can be an `if` around statements.

// ValueBlockNode is the value block (a part of an expression with control flow) that a block belongs to:
// its scopes cover the whole expression. Upstream's `children` are for debugging only.
@[heap]
struct ValueBlockNode {
	start int
	end   int
}

struct FallthroughRange {
	fallthrough int
	start       int
	end         int
}

struct ScopeAligner {
mut:
	active_fallthroughs []FallthroughRange
	active              []&ReactiveScope // a Set
	seen                map[voidptr]bool
	value_blocks        map[int]&ValueBlockNode
}

// first_id is the id of the first instruction of a block, or of its terminal.
fn (b &BasicBlock) first_id() int {
	return if b.instructions.len > 0 { b.instructions[0].id } else { b.terminal.id }
}

fn (mut a ScopeAligner) record_place(id int, place &Place, node &ValueBlockNode) {
	scope := unsafe { get_place_scope(id, place) }
	if isnil(scope) {
		return
	}
	if !a.active.any(voidptr(it) == voidptr(scope)) {
		a.active << scope
	}
	if voidptr(scope) in a.seen {
		return
	}
	a.seen[voidptr(scope)] = true
	if !isnil(node) {
		scope.range.cover(node.start, node.end)
	}
}

// cover makes a range have another one inside.
fn (r &MutableRange) cover(start int, end int) {
	mut m := unsafe { r }
	m.start = int_min(r.start, start)
	m.end = int_max(r.end, end)
}

fn align_reactive_scopes_to_block_scopes_hir(func &HIRFunction) ! {
	mut a := ScopeAligner{}
	for _, block in func.body.blocks {
		starting_id := block.first_id()
		a.active = a.active.filter(it.range.end > starting_id)
		if a.active_fallthroughs.len > 0 && a.active_fallthroughs.last().fallthrough == block.id {
			top := a.active_fallthroughs.pop()
			for scope in a.active {
				scope.range.cover(top.start, scope.range.end)
			}
		}
		terminal := block.terminal
		node := a.value_blocks[block.id] or { unsafe { &ValueBlockNode(nil) } }
		for instr in block.instructions {
			for lvalue in each_instruction_lvalue(instr) {
				a.record_place(instr.id, lvalue, node)
			}
			for operand in each_instruction_value_operand(instr.value) {
				a.record_place(instr.id, operand, node)
			}
		}
		for operand in each_terminal_operand(terminal) {
			a.record_place(terminal.id, operand, node)
		}
		fallthrough := terminal_fallthrough(terminal)
		if fallthrough != no_id && terminal.kind != .branch {
			next_id := func.body.block(fallthrough).first_id()
			for scope in a.active {
				if scope.range.end > terminal.id {
					scope.range.cover(scope.range.start, next_id)
				}
			}
			a.active_fallthroughs << FallthroughRange{
				fallthrough: fallthrough
				start:       terminal.id
				end:         next_id
			}
			if fallthrough in a.value_blocks {
				return invariant_error('Expect hir blocks to have unique fallthroughs', '', terminal.loc)
			}
			if !isnil(node) {
				a.value_blocks[fallthrough] = node
			}
		} else if terminal.kind == .goto_ {
			// A break out of a labeled block: the scopes that are active cover from the label to its end.
			at := a.fallthrough_index(terminal.block)
			if at >= 0 && at != a.active_fallthroughs.len - 1 {
				start := a.active_fallthroughs[at]
				first_id := func.body.block(start.fallthrough).first_id()
				for scope in a.active {
					if scope.range.end > terminal.id {
						scope.range.cover(start.start, first_id)
					}
				}
			}
		}
		mut successors := BlockCollector{}
		map_terminal_successors(terminal, mut successors)
		for successor in successors.blocks {
			if successor in a.value_blocks {
				continue
			}
			if func.body.block(successor).kind in [.block, .catch] {
				continue
			}
			if !isnil(node) {
				// Upstream makes another node with the same range for a ternary, logical or optional.
				a.value_blocks[successor] = node
				continue
			}
			if fallthrough == no_id {
				return invariant_error('Expected a fallthrough for value block', '', terminal.loc)
			}
			a.value_blocks[successor] = &ValueBlockNode{
				start: terminal.id
				end:   func.body.block(fallthrough).first_id()
			}
		}
	}
}

// fallthrough_index is the first active range that ends at a block, or -1.
fn (a &ScopeAligner) fallthrough_index(block int) int {
	for i, range in a.active_fallthroughs {
		if range.fallthrough == block {
			return i
		}
	}
	return -1
}
