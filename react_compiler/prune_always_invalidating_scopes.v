module react_compiler

// Port of PruneAlwaysInvalidatingScopes.ts: a scope that depends on a value that is new in every render
// (and is not memoized) does not help.

struct AlwaysInvalidating {
mut:
	within_scope bool
	// always_new and unmemoized are Sets of identifiers, by identity.
	always_new map[voidptr]bool
	unmemoized map[voidptr]bool
}

fn prune_always_invalidating_scopes(mut func ReactiveFunction) ! {
	mut v := AlwaysInvalidating{}
	v.visit_block(mut func.body)!
}

fn (mut v AlwaysInvalidating) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut v, mut block)!
}

fn (mut v AlwaysInvalidating) transform(mut stmt ReactiveStatement) !Transformed {
	match stmt.kind {
		.instruction {
			v.visit_instruction(stmt.instruction)
		}
		.scope {
			outer := v.within_scope
			v.within_scope = true
			transform_inner(mut v, mut stmt)!
			v.within_scope = outer
			if stmt.scope.dependencies.any(voidptr(it.identifier) in v.unmemoized) {
				for _, decl in stmt.scope.declarations {
					v.mark_output(decl.identifier)
				}
				for identifier in stmt.scope.reassignments {
					v.mark_output(identifier)
				}
				return replace_statement(pruned_scope_of(stmt))
			}
		}
		else {
			transform_inner(mut v, mut stmt)!
		}
	}
	return keep_statement
}

fn (mut v AlwaysInvalidating) mark_output(identifier &Identifier) {
	if voidptr(identifier) in v.always_new {
		v.unmemoized[voidptr(identifier)] = true
	}
}

fn (mut v AlwaysInvalidating) visit_instruction(instr &Instruction) {
	value := instr.value
	match value.kind {
		.array_expression, .object_expression, .jsx_expression, .jsx_fragment, .new_expression {
			if !isnil(instr.lvalue) {
				v.always_new[voidptr(instr.lvalue.identifier)] = true
				if !v.within_scope {
					v.unmemoized[voidptr(instr.lvalue.identifier)] = true
				}
			}
		}
		.store_local {
			v.copy(value.value.identifier, value.lvalue.place.identifier)
		}
		.load_local {
			if !isnil(instr.lvalue) {
				v.copy(value.place.identifier, instr.lvalue.identifier)
			}
		}
		else {}
	}
}

fn (mut v AlwaysInvalidating) copy(from &Identifier, to &Identifier) {
	if voidptr(from) in v.always_new {
		v.always_new[voidptr(to)] = true
	}
	if voidptr(from) in v.unmemoized {
		v.unmemoized[voidptr(to)] = true
	}
}
