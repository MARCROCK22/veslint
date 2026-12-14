module react_compiler

// Port of PruneUnusedLabels.ts, PruneUnusedScopes.ts and PruneTemporaryLValues.ts.

struct UnusedLabels {
mut:
	used map[int]bool
}

// prune_unused_labels removes the labels no `break` or `continue` names.
fn prune_unused_labels(mut func ReactiveFunction) ! {
	mut v := UnusedLabels{}
	v.visit_block(mut func.body)!
}

fn (mut v UnusedLabels) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut v, mut block)!
}

fn (mut v UnusedLabels) transform(mut stmt ReactiveStatement) !Transformed {
	transform_inner(mut v, mut stmt)!
	if stmt.kind != .terminal {
		return keep_statement
	}
	t := stmt.terminal
	if t.kind in [.break_, .continue_] && t.target_kind == .labeled {
		v.used[t.target] = true
	}
	reachable := stmt.has_label && stmt.label.id in v.used
	if t.kind == .label && !reachable {
		return replace_statement(...t.block)
	}
	if !reachable && stmt.has_label {
		stmt.label.implicit = true
	}
	return keep_statement
}

struct UnusedScopes {
mut:
	// has_return says if there is a `return` in the innermost scope, out of the scopes inside of it.
	has_return bool
}

// prune_unused_scopes removes the scopes without an output.
fn prune_unused_scopes(mut func ReactiveFunction) ! {
	mut v := UnusedScopes{}
	v.visit_block(mut func.body)!
}

fn (mut v UnusedScopes) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut v, mut block)!
}

fn (mut v UnusedScopes) transform(mut stmt ReactiveStatement) !Transformed {
	if stmt.kind != .scope {
		transform_inner(mut v, mut stmt)!
		if stmt.kind == .terminal && stmt.terminal.kind == .return_ {
			v.has_return = true
		}
		return keep_statement
	}
	outer := v.has_return
	v.has_return = false
	transform_inner(mut v, mut stmt)!
	has_return := v.has_return
	v.has_return = outer
	if !has_return && stmt.scope.reassignments.len == 0 && !has_own_declaration(stmt.scope) {
		return replace_statement(pruned_scope_of(stmt))
	}
	return keep_statement
}

fn has_own_declaration(scope &ReactiveScope) bool {
	for _, declaration in scope.declarations {
		if declaration.scope.id == scope.id {
			return true
		}
	}
	return false
}

fn pruned_scope_of(stmt &ReactiveStatement) &ReactiveStatement {
	return &ReactiveStatement{
		kind:         .pruned_scope
		scope:        stmt.scope
		instructions: stmt.instructions
	}
}

struct UnusedLValues {
	ReactiveVisitorBase
mut:
	lvalues map[int]&Instruction
}

// prune_unused_lvalues removes the temporaries nothing reads.
fn prune_unused_lvalues(func &ReactiveFunction) ! {
	mut v := UnusedLValues{}
	visit_reactive_function(func, mut v)!
	for _, mut instr in v.lvalues {
		instr.lvalue = unsafe { nil }
	}
}

fn (mut v UnusedLValues) visit_place(id int, place &Place) ! {
	v.lvalues.delete(place.identifier.declaration_id)
}

fn (mut v UnusedLValues) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
	if !isnil(instr.lvalue) && instr.lvalue.identifier.name.is_null() {
		v.lvalues[instr.lvalue.identifier.declaration_id] = unsafe { instr }
	}
}

fn (mut v UnusedLValues) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v UnusedLValues) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v UnusedLValues) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v UnusedLValues) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v UnusedLValues) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}
