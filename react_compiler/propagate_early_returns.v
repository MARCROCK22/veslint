module react_compiler

// Port of PropagateEarlyReturns.ts: a `return` inside of a scope becomes a value of the scope.

const early_return_sentinel = 'react.early_return_sentinel'

struct EarlyReturns {
mut:
	env &Environment
	// within_scope and value are the state of the innermost scope.
	within_scope bool
	has_value    bool
	value        EarlyReturnValue
}

fn propagate_early_returns(mut func ReactiveFunction) ! {
	mut v := EarlyReturns{
		env: func.env
	}
	v.visit_block(mut func.body)!
}

fn (mut v EarlyReturns) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut v, mut block)!
}

fn (mut v EarlyReturns) transform(mut stmt ReactiveStatement) !Transformed {
	if stmt.kind == .scope {
		v.visit_scope(mut stmt)!
		return keep_statement
	}
	if stmt.kind != .terminal || stmt.terminal.kind != .return_ || !v.within_scope {
		transform_inner(mut v, mut stmt)!
		return keep_statement
	}
	loc := stmt.terminal.value.loc
	if !v.has_value {
		mut identifier := create_temporary_place(mut v.env, loc).identifier
		promote_temporary(mut identifier)!
		v.has_value = true
		v.value = EarlyReturnValue{
			label: v.env.next_block_id()
			loc:   loc
			value: identifier
		}
	}
	return replace_statement(generated_statement(unsafe { nil }, &InstructionValue{
		kind:   .store_local
		loc:    loc
		lvalue: &LValue{
			kind:  .reassign
			place: &Place{
				identifier: v.value.value
				effect:     .capture
				loc:        loc
				reactive:   true
			}
		}
		value:  stmt.terminal.value
	}), &ReactiveStatement{
		kind:     .terminal
		terminal: &ReactiveTerminal{
			kind:        .break_
			loc:         loc
			target_kind: .labeled
			target:      v.value.label
		}
	})
}

// generated_statement is an instruction that is not in the source: its id is 0.
fn generated_statement(lvalue &Place, value &InstructionValue) &ReactiveStatement {
	return instruction_statement(&Instruction{
		loc:    value.loc
		lvalue: unsafe { lvalue }
		value:  unsafe { value }
	})
}

fn (mut v EarlyReturns) visit_scope(mut stmt ReactiveStatement) ! {
	if stmt.scope.has_early_return {
		return
	}
	outer := v.within_scope
	v.within_scope = true
	transform_inner(mut v, mut stmt)!
	v.within_scope = outer
	if outer || !v.has_value {
		return
	}
	value := v.value
	v.has_value = false
	mut scope := stmt.scope
	scope.has_early_return = true
	scope.early_return_value = value
	scope.declarations[value.value.id] = ReactiveScopeDeclaration{
		identifier: value.value
		scope:      scope
	}
	loc := value.loc
	sentinel := create_temporary_place(mut v.env, loc)
	symbol := create_temporary_place(mut v.env, loc)
	for_ := create_temporary_place(mut v.env, loc)
	arg := create_temporary_place(mut v.env, loc)
	stmt.instructions = [
		generated_statement(symbol.clone(), &InstructionValue{
			kind:    .load_global
			binding: &NonLocalBinding{
				kind: .global
				name: 'Symbol'
			}
			loc:     loc
		}),
		generated_statement(for_.clone(), &InstructionValue{
			kind:          .property_load
			object:        symbol.clone()
			property_name: property_string('for')
			loc:           loc
		}),
		generated_statement(arg.clone(), &InstructionValue{
			kind:      .primitive
			primitive: primitive_string(early_return_sentinel)
			loc:       loc
		}),
		generated_statement(sentinel.clone(), &InstructionValue{
			kind:     .method_call
			receiver: symbol
			property: for_
			args:     [PlaceItem{
				place: arg
			}]
			loc:      loc
		}),
		generated_statement(unsafe { nil }, &InstructionValue{
			kind:   .store_local
			loc:    loc
			lvalue: &LValue{
				kind:  .let_
				place: &Place{
					identifier: value.value
					effect:     .conditionally_mutate
					loc:        loc
					reactive:   true
				}
			}
			value:  sentinel.clone()
		}),
		&ReactiveStatement{
			kind:      .terminal
			has_label: true
			label:     ReactiveLabel{
				id: value.label
			}
			terminal:  &ReactiveTerminal{
				kind:  .label
				block: stmt.instructions
			}
		},
	]
}
