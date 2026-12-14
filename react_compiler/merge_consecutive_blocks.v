module react_compiler

// Port of MergeConsecutiveBlocks.ts: a block whose only predecessor ends with a goto is part of it.

struct MergedBlocks {
mut:
	into map[int]int
}

fn (m &MergedBlocks) get(block int) int {
	mut current := block
	for {
		current = m.into[current] or { return current }
	}
	return current
}

pub fn merge_consecutive_blocks(mut func HIRFunction) ! {
	mut merged := MergedBlocks{}
	mut fallthroughs := map[int]bool{}
	for id in func.body.blocks.keys() {
		block := func.body.block(id)
		fallthrough := terminal_fallthrough(block.terminal)
		if fallthrough != no_id {
			fallthroughs[fallthrough] = true
		}
		for instr in block.instructions {
			if instr.value.kind in [.function_expression, .object_method] {
				mut nested := instr.value.lowered_func
				merge_consecutive_blocks(mut nested)!
			}
		}
		// A value block does not merge, and neither does a fallthrough: its predecessor would leave
		// its scope.
		if block.preds.len != 1 || block.kind != .block || id in fallthroughs {
			continue
		}
		predecessor_id := merged.get(block.preds[0])
		mut predecessor := func.body.block(predecessor_id)
		if isnil(predecessor) {
			return invariant_error('Expected predecessor ${predecessor_id} to exist', '',
				generated_source)
		}
		if predecessor.terminal.kind != .goto_ || predecessor.kind != .block {
			continue
		}
		for phi in block.phis {
			if phi.operands.len != 1 {
				return invariant_error('Found a block with a single predecessor but where a phi has multiple (${phi.operands.len}) operands',
					'', generated_source)
			}
			operand := phi.operands.values()[0]
			lvalue := &Place{
				identifier: phi.place.identifier
				effect:     .conditionally_mutate
			}
			predecessor.instructions << &Instruction{
				id:          predecessor.terminal.id
				lvalue:      lvalue.clone()
				value:       load_local_value(operand.clone(), generated_source)
				effects:     [
					&AliasingEffect{
						kind: .alias
						from: operand.clone()
						into: lvalue.clone()
					},
				]
				has_effects: true
			}
		}
		predecessor.instructions << block.instructions
		predecessor.terminal = block.terminal
		merged.into[id] = predecessor_id
		func.body.blocks.delete(id)
	}
	for _, block in func.body.blocks {
		for phi in block.phis {
			mut p := unsafe { phi }
			for id in p.operands.keys() {
				mapped := merged.get(id)
				if mapped != id {
					operand := p.operands[id] or { continue }
					p.operands.delete(id)
					p.operands[mapped] = operand
				}
			}
		}
	}
	mark_predecessors(mut func.body)!
	for _, mut block in func.body.blocks {
		if terminal_has_fallthrough(block.terminal) {
			block.terminal.fallthrough = merged.get(block.terminal.fallthrough)
		}
	}
}
