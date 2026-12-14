module react_compiler

// Port of InlineImmediatelyInvokedFunctionExpressions.ts: the blocks of a function that is called where
// it is written, as the callbacks of useMemo after DropManualMemoization, go in the outer function.

fn inline_immediately_invoked_function_expressions(mut func HIRFunction) ! {
	mut env := func.env
	// The functions that are only in a temporary.
	mut functions := map[int]&InstructionValue{}
	mut inlined := map[int]bool{}
	mut queue := func.body.blocks.values()
	for at := 0; at < queue.len; at++ {
		mut block := queue[at]
		if !is_statement_block_kind(block.kind) {
			continue
		}
		for i, instr in block.instructions {
			value := instr.value
			if value.kind == .function_expression {
				if instr.lvalue.identifier.name.is_null() {
					functions[instr.lvalue.identifier.id] = value
				}
				continue
			}
			if value.kind != .call_expression {
				for place in each_instruction_value_operand(value) {
					functions.delete(place.identifier.id)
				}
				continue
			}
			if value.args.len != 0 {
				continue
			}
			body := functions[value.callee.identifier.id] or { continue }
			mut callee := body.lowered_func
			if callee.params.len > 0 || callee.async || callee.generator {
				continue
			}
			inlined[value.callee.identifier.id] = true
			continuation := &BasicBlock{
				id:           env.next_block_id()
				instructions: block.instructions[i + 1..].clone()
				kind:         block.kind
				terminal:     block.terminal
			}
			func.body.blocks[continuation.id] = continuation
			block.instructions = block.instructions[..i].clone()
			if has_single_exit_return_terminal(callee) {
				block.terminal = &Terminal{
					kind:         .goto_
					block:        callee.body.entry
					id:           block.terminal.id
					loc:          block.terminal.loc
					goto_variant: .break_
				}
				for _, mut inner in callee.body.blocks {
					terminal := inner.terminal
					if terminal.kind != .return_ {
						continue
					}
					inner.instructions << &Instruction{
						loc:    terminal.loc
						lvalue: instr.lvalue
						value:  load_local_value(terminal.value, terminal.loc)
					}
					inner.terminal = &Terminal{
						kind:         .goto_
						block:        continuation.id
						id:           terminal.id
						loc:          terminal.loc
						goto_variant: .break_
					}
				}
				for id, mut inner in callee.body.blocks {
					inner.preds = []
					func.body.blocks[id] = inner
				}
			} else {
				block.terminal = &Terminal{
					kind:        .label
					block:       callee.body.entry
					fallthrough: continuation.id
					loc:         block.terminal.loc
				}
				mut result := instr.lvalue
				block.instructions << &Instruction{
					lvalue: create_temporary_place(mut env, result.loc)
					value:  &InstructionValue{
						kind:   .declare_local
						lvalue: &LValue{
							place: result
							kind:  .let_
						}
						loc:    result.loc
					}
				}
				if result.identifier.name.is_null() {
					promote_temporary(mut result.identifier)!
				}
				for id, mut inner in callee.body.blocks {
					inner.preds = []
					rewrite_inlined_block(mut env, mut inner, continuation.id, result)
					func.body.blocks[id] = inner
				}
			}
			queue << continuation
			break
		}
	}
	if inlined.len == 0 {
		return
	}
	for _, mut block in func.body.blocks {
		block.instructions = block.instructions.filter(it.lvalue.identifier.id !in inlined)
	}
	reverse_postorder_blocks(mut func.body)!
	mark_instruction_ids(mut func.body)!
	mark_predecessors(mut func.body)!
	merge_consecutive_blocks(mut func)!
}

// has_single_exit_return_terminal: the function ends in one place, and with a return.
fn has_single_exit_return_terminal(func &HIRFunction) bool {
	mut has_return := false
	mut exits := 0
	for _, block in func.body.blocks {
		if block.terminal.kind in [.return_, .throw_] {
			has_return = has_return || block.terminal.kind == .return_
			exits++
		}
	}
	return exits == 1 && has_return
}

// rewrite_inlined_block makes a return of the inlined function an assignment of the result.
fn rewrite_inlined_block(mut env Environment, mut block BasicBlock, target int, result &Place) {
	terminal := block.terminal
	if terminal.kind != .return_ {
		return
	}
	block.instructions << &Instruction{
		loc:    terminal.loc
		lvalue: create_temporary_place(mut env, terminal.loc)
		value:  &InstructionValue{
			kind:   .store_local
			lvalue: &LValue{
				kind:  .reassign
				place: result.clone()
			}
			value:  terminal.value
			loc:    terminal.loc
		}
	}
	block.terminal = goto_terminal(target, .break_, terminal.loc)
}
