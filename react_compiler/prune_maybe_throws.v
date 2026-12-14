module react_compiler

// Port of PruneMaybeThrows.ts: a block of a `try` that cannot throw (only primitives, arrays and
// objects) has no edge to the handler.

fn prune_maybe_throws(mut func HIRFunction) ! {
	mut mapping := map[int]int{}
	for id, mut block in func.body.blocks {
		if block.terminal.kind != .maybe_throw
			|| block.instructions.any(it.value.kind !in [.primitive, .array_expression,
				.object_expression]) {
			continue
		}
		mapping[block.terminal.continuation] = mapping[id] or { id }
		block.terminal.handler = no_id
	}
	if mapping.len == 0 {
		return
	}
	reverse_postorder_blocks(mut func.body)!
	remove_unreachable_for_updates(mut func.body)
	remove_dead_do_while_statements(mut func.body)
	remove_unnecessary_try_catch(mut func.body)
	mark_instruction_ids(mut func.body)!
	merge_consecutive_blocks(mut func)!
	for _, block in func.body.blocks {
		for phi in block.phis {
			mut p := unsafe { phi }
			mut predecessors := p.operands.keys()
			for i := 0; i < predecessors.len; i++ {
				predecessor := predecessors[i]
				if predecessor in block.preds {
					continue
				}
				mapped := mapping[predecessor] or {
					return invariant_error("Expected non-existing phi operand's predecessor to have been mapped to a new terminal",
						'Could not find mapping for predecessor bb${predecessor} in block bb${block.id} for phi ${print_place(phi.place)}',
						generated_source)
				}
				operand := p.operands[predecessor] or { continue }
				p.operands.delete(predecessor)
				p.operands[mapped] = operand
				predecessors << mapped
			}
		}
	}
	assert_consistent_identifiers(func)!
	assert_terminal_successors_exist(func)!
}
