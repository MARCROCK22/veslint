module react_compiler

// Port of AssertScopeInstructionsWithinScope.ts and AssertWellFormedBreakTargets.ts.

fn assert_scope_instructions_within_scopes(func &ReactiveFunction) ! {
	mut all := AllScopes{}
	visit_reactive_function(func, mut all)!
	mut check := InstructionsInScopes{
		scopes: all.scopes
	}
	visit_reactive_function(func, mut check)!
}

struct AllScopes {
	ReactiveVisitorBase
mut:
	scopes map[int]bool
}

fn (mut v AllScopes) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v AllScopes) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v AllScopes) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v AllScopes) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
	v.scopes[stmt.scope.id] = true
}

fn (mut v AllScopes) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v AllScopes) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

struct InstructionsInScopes {
	ReactiveVisitorBase
	scopes map[int]bool
mut:
	active map[int]bool
}

fn (mut v InstructionsInScopes) visit_place(id int, place &Place) ! {
	scope := unsafe { get_place_scope(id, place) }
	if !isnil(scope) && scope.id in v.scopes && scope.id !in v.active {
		return invariant_error('Encountered an instruction that should be part of a scope, but where that scope has already completed',
			'Instruction [${id}] is part of scope @${scope.id}, but that scope has already completed',
			place.loc)
	}
}

fn (mut v InstructionsInScopes) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v InstructionsInScopes) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v InstructionsInScopes) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v InstructionsInScopes) visit_scope(stmt &ReactiveStatement) ! {
	v.active[stmt.scope.id] = true
	traverse_scope(mut v, stmt)!
	v.active.delete(stmt.scope.id)
}

fn (mut v InstructionsInScopes) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v InstructionsInScopes) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

// assert_well_formed_break_targets does not go into the statements of a terminal: upstream's visitor
// does not either.
fn assert_well_formed_break_targets(func &ReactiveFunction) ! {
	mut seen := map[int]bool{}
	assert_break_targets(func.body, mut seen)!
}

fn assert_break_targets(block []&ReactiveStatement, mut seen map[int]bool) ! {
	for stmt in block {
		match stmt.kind {
			.instruction {}
			.scope, .pruned_scope {
				assert_break_targets(stmt.instructions, mut seen)!
			}
			.terminal {
				if stmt.has_label {
					seen[stmt.label.id] = true
				}
				if stmt.terminal.kind in [.break_, .continue_] && stmt.terminal.target !in seen {
					return invariant_error('Unexpected break to invalid label', '', stmt.terminal.loc)
				}
			}
		}
	}
}
