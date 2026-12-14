module react_compiler

// Port of PruneHoistedContexts.ts: removes the declarations that are only there because a variable is
// read by a function before it is declared.

enum HoistedKind {
	unknown
	func
}

struct HoistedContexts {
	ReactiveVisitorBase
mut:
	// declared are the variables of the scopes so far. Upstream means to take them away at the end of a scope,
	// but does not: `activeScopes.pop()` gives the new stack and nothing keeps it.
	declared      map[int]bool
	uninitialized map[int]HoistedKind
}

fn prune_hoisted_contexts(mut func ReactiveFunction) ! {
	mut v := HoistedContexts{}
	v.visit_block(mut func.body)!
}

fn (mut v HoistedContexts) visit_scope(mut stmt ReactiveStatement) ! {
	for id, decl in stmt.scope.declarations {
		v.declared[id] = true
		v.uninitialized[decl.identifier.id] = .unknown
	}
	transform_traverse_scope(mut v, mut stmt)!
	for _, decl in stmt.scope.declarations {
		v.uninitialized.delete(decl.identifier.id)
	}
}

fn (mut v HoistedContexts) visit_place(id int, place &Place) ! {
	kind := v.uninitialized[place.identifier.id] or { return }
	if kind == .func {
		return todo_error('[PruneHoistedContexts] Rewrite hoisted function references', '',
			place.loc)
	}
}

fn (mut v HoistedContexts) transform_instruction(mut stmt ReactiveStatement) !Transformed {
	mut instr := stmt.instruction
	mut value := instr.value
	if value.kind == .declare_context {
		if kind := convert_hoisted_lvalue_kind(value.lvalue.kind) {
			id := value.lvalue.place.identifier.id
			if kind == .function && id in v.uninitialized {
				v.uninitialized[id] = .func
			}
			return remove_statement
		}
	}
	if value.kind == .store_context && value.lvalue.kind != .reassign
		&& value.lvalue.place.identifier.id in v.declared {
		id := value.lvalue.place.identifier.id
		match value.lvalue.kind {
			.let_, .const_ {
				value.lvalue.kind = .reassign
			}
			.function {
				if kind := v.uninitialized[id] {
					if kind != .func {
						return invariant_error('[PruneHoistedContexts] Unexpected hoisted function',
							'', instr.loc)
					}
					v.uninitialized.delete(id)
				}
			}
			else {
				return todo_error('[PruneHoistedContexts] Unexpected kind', '(${value.lvalue.kind.text()})',
					instr.loc)
			}
		}
	}
	v.visit_instruction(mut instr)!
	return keep_statement
}

fn (mut v HoistedContexts) visit_value(id int, mut value InstructionValue) ! {
	transform_traverse_value(mut v, id, mut value)!
}

fn (mut v HoistedContexts) visit_instruction(mut instr Instruction) ! {
	transform_traverse_instruction(mut v, mut instr)!
}

fn (mut v HoistedContexts) visit_terminal(mut stmt ReactiveStatement) ! {
	transform_traverse_terminal(mut v, mut stmt)!
}

fn (mut v HoistedContexts) visit_pruned_scope(mut stmt ReactiveStatement) ! {
	transform_traverse_scope(mut v, mut stmt)!
}

fn (mut v HoistedContexts) visit_block(mut block []&ReactiveStatement) ! {
	transform_traverse_block(mut v, mut block)!
}

fn (mut v HoistedContexts) transform_terminal(mut stmt ReactiveStatement) !Transformed {
	v.visit_terminal(mut stmt)!
	return keep_statement
}

fn (mut v HoistedContexts) transform_scope(mut stmt ReactiveStatement) !Transformed {
	v.visit_scope(mut stmt)!
	return keep_statement
}

fn (mut v HoistedContexts) transform_pruned_scope(mut stmt ReactiveStatement) !Transformed {
	v.visit_pruned_scope(mut stmt)!
	return keep_statement
}

fn (mut v HoistedContexts) transform_value(id int, mut value InstructionValue) !&InstructionValue {
	v.visit_value(id, mut value)!
	return value
}
