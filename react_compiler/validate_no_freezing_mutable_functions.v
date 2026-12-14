module react_compiler

// Port of ValidateNoFreezingKnownMutableFunctions.ts: a function that is known to mutate a local variable
// must not go where a frozen value is expected (a hook, a prop).

struct MutableFunctions {
mut:
	env       &Environment
	mutations map[int]&AliasingEffect // by the identifier of the function
}

fn (mut m MutableFunctions) visit(operand &Place) ! {
	if operand.effect != .freeze {
		return
	}
	effect := m.mutations[operand.identifier.id] or { return }
	variable := name_or(effect.value.identifier, 'a local variable')
	m.env.record_error(new_diagnostic(
		category:    .immutability
		reason:      'Cannot modify local variables after render completes'
		description: 'This argument is a function which may reassign or mutate ${variable} after render, which can cause inconsistent behavior on subsequent renders. Consider using state instead'
	).with(operand.loc, 'This function may (indirectly) reassign or modify ${variable} after render').with(effect.value.loc,
		'This modifies ${variable}'))!
}

fn validate_no_freezing_known_mutable_functions(func &HIRFunction) ! {
	mut m := MutableFunctions{
		env: func.env
	}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			id := instr.lvalue.identifier.id
			value := instr.value
			match value.kind {
				.load_local {
					if effect := m.mutations[value.place.identifier.id] {
						m.mutations[id] = effect
					}
				}
				.store_local {
					if effect := m.mutations[value.value.identifier.id] {
						m.mutations[id] = effect
						m.mutations[value.lvalue.place.identifier.id] = effect
					}
				}
				.function_expression {
					for effect in value.lowered_func.aliasing_effects {
						definite := effect.kind in [.mutate, .mutate_transitive]
						if !definite
							&& effect.kind !in [.mutate_conditionally,
								.mutate_transitive_conditionally] {
							continue
						}
						identifier := effect.value.identifier
						if known := m.mutations[identifier.id] {
							m.mutations[id] = known
						} else if definite
							&& value.lowered_func.context.any(it.identifier.id == identifier.id)
							&& !is_ref_or_ref_like_mutable_type(identifier.type_) {
							m.mutations[id] = effect
							break
						}
					}
				}
				else {
					for operand in each_instruction_value_operand(value) {
						m.visit(operand)!
					}
				}
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			m.visit(operand)!
		}
	}
}
