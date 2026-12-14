module react_compiler

// Ports of AssertValidBlockNesting.ts and BuildReactiveScopeTerminalsHIR.ts.

// get_scopes are the scopes of the places of a function that are not empty, in the order of their first
// use.
fn get_scopes(func &HIRFunction) []&ReactiveScope {
	mut scopes := []&ReactiveScope{}
	mut seen := map[voidptr]bool{}
	for _, block in func.body.blocks {
		for place in each_block_place(block) {
			scope := place.identifier.scope
			if !isnil(scope) && scope.range.start != scope.range.end && voidptr(scope) !in seen {
				seen[voidptr(scope)] = true
				scopes << scope
			}
		}
	}
	return scopes
}

// NestedRange is a scope, or the blocks between a terminal and its fallthrough (`scope` is nil).
struct NestedRange {
	start int
	end   int
	scope &ReactiveScope = unsafe { nil }
}

// RangeEvent says that a range starts or ends.
struct RangeEvent {
	enter bool
	range NestedRange
}

// recursively_traverse_items gives the ranges in the order in which they start and end, if each one is inside
// the ones that are open.
fn recursively_traverse_items(items []NestedRange) ![]RangeEvent {
	mut ranges := items.clone()
	merge_sort_ranges(mut ranges)
	mut events := []RangeEvent{cap: ranges.len * 2}
	mut active := []NestedRange{}
	for range in ranges {
		for active.len > 0 {
			parent := active.last()
			disjoint := range.start >= parent.end
			if !disjoint && range.end > parent.end {
				return invariant_error('Invalid nesting in program blocks or scopes', 'Items overlap but are not nested: ${parent.start}:${parent.end}(${range.start}:${range.end})',
					generated_source)
			}
			if !disjoint {
				break
			}
			events << RangeEvent{
				range: active.pop()
			}
		}
		events << RangeEvent{
			enter: true
			range: range
		}
		active << range
	}
	for active.len > 0 {
		events << RangeEvent{
			range: active.pop()
		}
	}
	return events
}

fn range_before(a NestedRange, b NestedRange) bool {
	return a.start < b.start || (a.start == b.start && a.end > b.end)
}

// merge_sort_ranges is a stable sort: by the start, the longest first.
fn merge_sort_ranges(mut items []NestedRange) {
	if items.len < 2 {
		return
	}
	mut from := items.clone()
	mut to := []NestedRange{len: items.len}
	for width := 1; width < items.len; width *= 2 {
		for low := 0; low < items.len; low += 2 * width {
			middle := int_min(low + width, items.len)
			high := int_min(low + 2 * width, items.len)
			mut i, mut j := low, middle
			for k in low .. high {
				if i < middle && (j >= high || !range_before(from[j], from[i])) {
					to[k] = from[i]
					i++
				} else {
					to[k] = from[j]
					j++
				}
			}
		}
		unsafe {
			from, to = to, from
		}
	}
	for i, item in from {
		items[i] = item
	}
}

fn assert_valid_block_nesting(func &HIRFunction) ! {
	mut ranges := get_scopes(func).map(NestedRange{
		start: it.range.start
		end:   it.range.end
	})
	for _, block in func.body.blocks {
		fallthrough := terminal_fallthrough(block.terminal)
		if fallthrough != no_id {
			ranges << NestedRange{
				start: block.terminal.id
				end:   func.body.block(fallthrough).first_id()
			}
		}
	}
	recursively_traverse_items(ranges)!
}

// ScopeRewrite is the start of a scope, or its end (`scope` is nil), to insert before an instruction.
struct ScopeRewrite {
	instr_id    int
	block       int = no_id // a start
	fallthrough int
	scope       &ReactiveScope = unsafe { nil }
}

// BlockSplit is a block that is cut where scopes start and end.
struct BlockSplit {
	source &BasicBlock
mut:
	next_block int
	next_preds []int
	slice_at   int
	blocks     []&BasicBlock
}

fn (mut s BlockSplit) cut(rewrite ScopeRewrite, at int) {
	terminal := if isnil(rewrite.scope) {
		&Terminal{
			kind:         .goto_
			goto_variant: .break_
			block:        rewrite.fallthrough
			id:           rewrite.instr_id
		}
	} else {
		&Terminal{
			kind:        .scope
			fallthrough: rewrite.fallthrough
			block:       rewrite.block
			scope:       rewrite.scope
			id:          rewrite.instr_id
		}
	}
	s.blocks << &BasicBlock{
		kind:         s.source.kind
		id:           s.next_block
		instructions: s.source.instructions[s.slice_at..at].clone()
		preds:        s.next_preds
		phis:         if s.blocks.len == 0 { s.source.phis } else { []&Phi{} }
		terminal:     terminal
	}
	s.next_preds = [s.next_block]
	s.next_block = if isnil(rewrite.scope) { rewrite.fallthrough } else { rewrite.block }
	s.slice_at = at
}

// build_reactive_scope_terminals_hir cuts the blocks where the scopes start and end: a scope is a terminal
// with its block and the one after it.
fn build_reactive_scope_terminals_hir(mut func HIRFunction) ! {
	mut env := func.env
	mut rewrites := []ScopeRewrite{}
	mut fallthroughs := map[int]int{}
	scopes := get_scopes(func).map(NestedRange{
		start: it.range.start
		end:   it.range.end
		scope: it
	})
	for event in recursively_traverse_items(scopes)! {
		scope := event.range.scope
		if event.enter {
			block := env.next_block_id()
			fallthrough := env.next_block_id()
			rewrites << ScopeRewrite{
				instr_id:    scope.range.start
				block:       block
				fallthrough: fallthrough
				scope:       scope
			}
			fallthroughs[scope.id] = fallthrough
		} else {
			fallthrough := fallthroughs[scope.id] or {
				return invariant_error('Expected scope to exist', '', generated_source)
			}
			rewrites << ScopeRewrite{
				instr_id:    scope.range.end
				fallthrough: fallthrough
			}
		}
	}
	mut final_blocks := map[int]int{}
	mut next_blocks := map[int]&BasicBlock{}
	mut at := 0
	for id, block in func.body.blocks {
		mut split := BlockSplit{
			source:     block
			next_block: id
			next_preds: block.preds
		}
		for i in 0 .. block.instructions.len + 1 {
			instr_id := if i < block.instructions.len {
				block.instructions[i].id
			} else {
				block.terminal.id
			}
			for at < rewrites.len && rewrites[at].instr_id <= instr_id {
				split.cut(rewrites[at], i)
				at++
			}
		}
		if split.blocks.len == 0 {
			next_blocks[id] = block
			continue
		}
		split.blocks << &BasicBlock{
			kind:         block.kind
			id:           split.next_block
			instructions: block.instructions[split.slice_at..].clone()
			preds:        split.next_preds
			terminal:     block.terminal
		}
		for part in split.blocks {
			next_blocks[part.id] = part
		}
		final_blocks[id] = split.next_block
	}
	original := func.body.blocks.values()
	func.body.blocks = next_blocks.move()
	for block in original {
		for phi in block.phis {
			mut p := unsafe { phi }
			for pred in p.operands.keys() {
				if final := final_blocks[pred] {
					operand := p.operands[pred] or { continue }
					p.operands.delete(pred)
					p.operands[final] = operand
				}
			}
		}
	}
	reverse_postorder_blocks(mut func.body)!
	mark_predecessors(mut func.body)!
	mark_instruction_ids(mut func.body)!
	fix_scope_and_identifier_ranges(mut func.body)
}
