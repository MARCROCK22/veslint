module react_compiler

// Port of ValidateLocalsNotReassignedAfterRender.ts: a function that reassigns a variable of the component
// must not live after the render.

struct LocalReassignments {
mut:
	env               &Environment
	context_variables map[int]bool
}

fn name_or(identifier &Identifier, other string) string {
	name := variable_name(identifier)
	return if name == '' { other } else { name }
}

fn validate_locals_not_reassigned_after_render(func &HIRFunction) ! {
	mut l := LocalReassignments{
		env: func.env
	}
	reassignment := unsafe { l.context_reassignment(func, false, false)! }
	if isnil(reassignment) {
		return
	}
	variable := name_or(reassignment.identifier, 'variable')
	l.env.record_error(new_diagnostic(
		category:    .immutability
		reason:      'Cannot reassign variable after render completes'
		description: 'Reassigning ${variable} after render has completed can cause inconsistent behavior on subsequent renders. Consider using state instead'
	).with(reassignment.loc, 'Cannot reassign ${variable} after render completes'))!
}

// context_reassignment is the place that a function of `func` reassigns when it should not, or nil.
@[unsafe]
fn (mut l LocalReassignments) context_reassignment(func &HIRFunction, is_function_expression bool, is_async bool) !&Place {
	mut reassigning := map[int]&Place{} // by the identifier of the function
	for _, block in func.body.blocks {
		for instr in block.instructions {
			lvalue := instr.lvalue
			value := instr.value
			match value.kind {
				.function_expression, .object_method {
					async := is_async || value.lowered_func.async
					mut reassignment := l.context_reassignment(value.lowered_func, true, async)!
					if isnil(reassignment) {
						for operand in each_instruction_value_operand(value) {
							if found := reassigning[operand.identifier.id] {
								reassignment = found
								break
							}
						}
					}
					if !isnil(reassignment) {
						if async {
							l.env.record_error(new_diagnostic(
								category:    .immutability
								reason:      'Cannot reassign variable in async function'
								description: 'Reassigning a variable in an async function can cause inconsistent behavior on subsequent renders. Consider using state instead'
							).with(reassignment.loc, 'Cannot reassign ${name_or(reassignment.identifier, 'variable')}'))!
							return unsafe { nil }
						}
						reassigning[lvalue.identifier.id] = reassignment
					}
				}
				.store_local {
					if reassignment := reassigning[value.value.identifier.id] {
						reassigning[value.lvalue.place.identifier.id] = reassignment
						reassigning[lvalue.identifier.id] = reassignment
					}
				}
				.load_local {
					if reassignment := reassigning[value.place.identifier.id] {
						reassigning[lvalue.identifier.id] = reassignment
					}
				}
				.declare_context {
					if !is_function_expression {
						l.context_variables[value.lvalue.place.identifier.id] = true
					}
				}
				.store_context {
					id := value.lvalue.place.identifier.id
					if is_function_expression {
						if id in l.context_variables {
							return value.lvalue.place
						}
					} else {
						// Only the variables of the component or hook count.
						l.context_variables[id] = true
					}
					if reassignment := reassigning[value.value.identifier.id] {
						reassigning[id] = reassignment
						reassigning[lvalue.identifier.id] = reassignment
					}
				}
				else {
					for operand in l.escaping_operands(value)! {
						if operand.effect == .unknown {
							return invariant_error('Expected effects to be inferred prior to ValidateLocalsNotReassignedAfterRender',
								'', operand.loc)
						}
						if reassignment := reassigning[operand.identifier.id] {
							// Such a function must not go where a frozen value is expected.
							if operand.effect == .freeze {
								return reassignment
							}
							for place in each_instruction_lvalue(instr) {
								reassigning[place.identifier.id] = reassignment
							}
						}
					}
				}
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			if reassignment := reassigning[operand.identifier.id] {
				return reassignment
			}
		}
	}
	return unsafe { nil }
}

// escaping_operands are the operands of a value, without the arguments of a function that does not keep
// them.
fn (l &LocalReassignments) escaping_operands(value &InstructionValue) ![]&Place {
	callee := match value.kind {
		.call_expression { value.callee }
		.method_call { value.property }
		.tagged_template_expression { value.tag }
		else { return each_instruction_value_operand(value) }
	}
	signature := unsafe { get_function_call_signature(l.env, callee.identifier.type_)! }
	if isnil(signature) || !signature.no_alias {
		return each_instruction_value_operand(value)
	}
	return if value.kind == .method_call { [value.receiver, value.property] } else { [callee] }
}
