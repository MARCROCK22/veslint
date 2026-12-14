module react_compiler

// Port of ValidateContextVariableLValues.ts: a variable is a context variable in all its uses or in
// none.

struct ContextVariableUse {
	place &Place
	kind  string // local, context, destructure
}

fn validate_context_variable_lvalues(func &HIRFunction) ! {
	mut env := func.env
	mut kinds := map[int]ContextVariableUse{}
	validate_context_variables_in(func, mut kinds, mut env)!
}

fn validate_context_variables_in(func &HIRFunction, mut kinds map[int]ContextVariableUse, mut env Environment) ! {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.declare_context, .store_context {
					visit_context_variable(mut kinds, value.lvalue.place, 'context', mut env)!
				}
				.load_context {
					visit_context_variable(mut kinds, value.place, 'context', mut env)!
				}
				.store_local, .declare_local {
					visit_context_variable(mut kinds, value.lvalue.place, 'local', mut env)!
				}
				.load_local {
					visit_context_variable(mut kinds, value.place, 'local', mut env)!
				}
				.postfix_update, .prefix_update {
					visit_context_variable(mut kinds, value.update_lvalue, 'local', mut env)!
				}
				.destructure {
					for lvalue in each_pattern_operand(value.lvalue.pattern) {
						visit_context_variable(mut kinds, lvalue, 'destructure', mut env)!
					}
				}
				.object_method, .function_expression {
					validate_context_variables_in(value.lowered_func, mut kinds, mut env)!
				}
				else {}
			}
		}
	}
}

fn visit_context_variable(mut kinds map[int]ContextVariableUse, place &Place, kind string, mut env Environment) ! {
	if previous := kinds[place.identifier.id] {
		if (previous.kind == 'context') != (kind == 'context') {
			if previous.kind == 'destructure' || kind == 'destructure' {
				env.record_error(new_diagnostic(
					category: .todo
					reason:   'Support destructuring of context variables'
				).with(if kind == 'destructure' { place.loc } else { previous.place.loc }, ''))!
				return
			}
			return invariant_error_message('Expected all references to a variable to be consistently local or context references',
				'Identifier ${print_place(place)} is referenced as a ${kind} variable, but was previously referenced as a ${previous.kind} variable',
				'this is ${previous.kind}', place.loc)
		}
	}
	kinds[place.identifier.id] = ContextVariableUse{place, kind}
}
