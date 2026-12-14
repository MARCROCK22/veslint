module react_compiler

// Port of DeadCodeElimination.ts: the instructions whose values are not used, the parts of a pattern nobody
// reads and the first values of variables that are always overwritten go away.

struct ReferencedIdentifiers {
mut:
	named map[string]bool
	ids   map[int]bool
}

fn (mut r ReferencedIdentifiers) reference(identifier &Identifier) {
	if identifier.id in r.ids {
		return
	}
	r.ids[identifier.id] = true
	if !identifier.name.is_null() {
		r.named[identifier.name.value] = true
	}
}

fn (r &ReferencedIdentifiers) is_id_or_name_used(identifier &Identifier) bool {
	return identifier.id in r.ids
		|| (!identifier.name.is_null() && identifier.name.value in r.named)
}

fn (r &ReferencedIdentifiers) is_id_used(identifier &Identifier) bool {
	return identifier.id in r.ids
}

fn dead_code_elimination(mut func HIRFunction) ! {
	state := find_referenced_identifiers(func)
	for _, mut block in func.body.blocks {
		block.phis = block.phis.filter(state.is_id_or_name_used(it.place.identifier))
		block.instructions = block.instructions.filter(state.is_id_or_name_used(it.lvalue.identifier))
		for i, instr in block.instructions {
			if block.kind == .block || i != block.instructions.len - 1 {
				mut kept := unsafe { instr }
				state.rewrite_instruction(mut kept)!
			}
		}
	}
	func.context = func.context.filter(state.is_id_or_name_used(it.identifier))
}

fn find_referenced_identifiers(func &HIRFunction) ReferencedIdentifiers {
	has_loop := find_blocks_with_back_edges(func).len > 0
	blocks := func.body.blocks.values()
	mut state := ReferencedIdentifiers{}
	for {
		size := state.ids.len
		// The uses before the declarations, except in loops.
		for at := blocks.len - 1; at >= 0; at-- {
			block := blocks[at]
			for operand in each_terminal_operand(block.terminal) {
				state.reference(operand.identifier)
			}
			for i := block.instructions.len - 1; i >= 0; i-- {
				instr := block.instructions[i]
				value := instr.value
				if block.kind != .block && i == block.instructions.len - 1 {
					// The value of a value block stays, with all it reads.
					state.reference(instr.lvalue.identifier)
					for operand in each_instruction_value_operand(value) {
						state.reference(operand.identifier)
					}
				} else if state.is_id_or_name_used(instr.lvalue.identifier)
					|| !state.is_pruneable_value(value) {
					state.reference(instr.lvalue.identifier)
					if value.kind == .store_local {
						if value.lvalue.kind == .reassign || state.is_id_used(value.lvalue.place.identifier) {
							state.reference(value.value.identifier)
						}
					} else {
						for operand in each_instruction_value_operand(value) {
							state.reference(operand.identifier)
						}
					}
				}
			}
			for phi in block.phis {
				if state.is_id_or_name_used(phi.place.identifier) {
					for _, operand in phi.operands {
						state.reference(operand.identifier)
					}
				}
			}
		}
		if state.ids.len <= size || !has_loop {
			break
		}
	}
	return state
}

fn (r &ReferencedIdentifiers) rewrite_instruction(mut instr Instruction) ! {
	value := instr.value
	if value.kind == .destructure {
		mut pattern := value.lvalue.pattern
		if pattern.kind == .array {
			if pattern.items.len == 0 {
				// Upstream sets the length of the array to 1, and the next pass reads that empty slot.
				return error("Cannot read properties of undefined (reading 'kind')")
			}
			mut last := 0
			for i, mut item in pattern.items {
				if item.kind == .hole {
					continue
				}
				if r.is_id_or_name_used(item.place.identifier) {
					last = i
				} else {
					item = PlaceItem{
						kind: .hole
					}
				}
			}
			if pattern.items.len > last + 1 {
				pattern.items = pattern.items[..last + 1].clone()
			}
			return
		}
		mut next := []ObjectProperty{}
		for property in pattern.properties {
			if r.is_id_or_name_used(property.place.identifier) {
				if property.is_spread {
					// The rest of the object depends on the names before it.
					return
				}
				next << property
			}
		}
		if next.len > 0 {
			pattern.properties = next
		}
	} else if value.kind == .store_local && value.lvalue.kind != .reassign
		&& !r.is_id_used(value.lvalue.place.identifier) {
		instr.value = &InstructionValue{
			kind:            .declare_local
			lvalue:          value.lvalue
			type_annotation: value.type_annotation
			loc:             value.loc
		}
	}
}

fn (r &ReferencedIdentifiers) is_pruneable_value(value &InstructionValue) bool {
	return match value.kind {
		.declare_local {
			!r.is_id_or_name_used(value.lvalue.place.identifier)
		}
		.store_local {
			if value.lvalue.kind == .reassign {
				!r.is_id_used(value.lvalue.place.identifier)
			} else {
				!r.is_id_or_name_used(value.lvalue.place.identifier)
			}
		}
		.destructure {
			places := each_pattern_operand(value.lvalue.pattern)
			if value.lvalue.kind == .reassign {
				!places.any(r.is_id_used(it.identifier))
			} else {
				!places.any(r.is_id_or_name_used(it.identifier))
			}
		}
		.postfix_update, .prefix_update {
			!r.is_id_used(value.update_lvalue.identifier)
		}
		.debugger, .call_expression, .method_call, .await, .computed_delete, .computed_store,
		.property_delete, .property_store, .store_global, .new_expression, .unsupported_node,
		.tagged_template_expression, .get_iterator, .next_property_of, .iterator_next,
		.load_context,
		.declare_context, .store_context, .start_memoize, .finish_memoize {
			false
		}
		else {
			true
		}
	}
}

// find_blocks_with_back_edges are the blocks with a predecessor that comes later: the loops.
pub fn find_blocks_with_back_edges(func &HIRFunction) map[int]bool {
	mut visited := map[int]bool{}
	mut blocks := map[int]bool{}
	for id, block in func.body.blocks {
		for pred in block.preds {
			if pred !in visited {
				blocks[id] = true
			}
		}
		visited[id] = true
	}
	return blocks
}
