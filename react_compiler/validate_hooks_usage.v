module react_compiler

// Port of ValidateHooksUsage.ts: the Rules of Hooks, for the rule `hooks`.

// HookValueKind is upstream's Kind, from the strongest to the weakest, the order of joinKinds.
enum HookValueKind {
	error
	known_hook
	potential_hook
	global
	local
}

fn join_hook_kinds(a HookValueKind, b HookValueKind) HookValueKind {
	return if int(a) < int(b) { a } else { b }
}

const conditional_hook_reason = 'Hooks must always be called in a consistent order, and may not be called conditionally. See the Rules of Hooks (https://react.dev/warnings/invalid-hook-call-warning)'

struct HooksUsage {
mut:
	env    &Environment
	errors map[string]&Diagnostic // by location
	kinds  map[int]HookValueKind
}

fn has_hook_name(identifier &Identifier) bool {
	return !identifier.name.is_null() && is_hook_name(identifier.name.value)
}

fn location_key(loc SourceLocation) string {
	return '${loc.start_line}:${loc.start_column}-${loc.end_line}:${loc.end_column}'
}

// report records an error at a place. A place has one, and `conditional` replaces the others.
fn (mut v HooksUsage) report(place &Place, reason string, conditional bool) ! {
	generated := place.loc.is_generated()
	key := location_key(place.loc)
	if !generated {
		if previous := v.errors[key] {
			if !conditional || previous.reason == reason {
				return
			}
		}
	}
	detail := new_error_detail(
		category: .hooks
		reason:   reason
		loc:      place.loc
	)
	if generated {
		v.env.record_error(detail)!
	} else {
		v.errors[key] = detail
	}
}

fn (v &HooksUsage) kind(place &Place) HookValueKind {
	known := v.kinds[place.identifier.id] or { HookValueKind.local }
	return if has_hook_name(place.identifier) {
		join_hook_kinds(known, .potential_hook)
	} else {
		known
	}
}

fn (mut v HooksUsage) set(place &Place, kind HookValueKind) {
	v.kinds[place.identifier.id] = kind
}

fn (mut v HooksUsage) visit(place &Place) ! {
	if v.kinds[place.identifier.id] or { HookValueKind.local } == .known_hook {
		v.report(place, 'Hooks may not be referenced as normal values, they must be called. See https://react.dev/reference/rules/react-calls-components-and-hooks#never-pass-around-hooks-as-regular-values',
			false)!
	}
}

fn validate_hooks_usage(func &HIRFunction) ! {
	unconditional := compute_unconditional_blocks(func)!
	mut v := HooksUsage{
		env: func.env
	}
	for param in func.params {
		v.set(param.place, v.kind(param.place))
	}
	for _, block in func.body.blocks {
		for phi in block.phis {
			mut kind := if has_hook_name(phi.place.identifier) {
				HookValueKind.potential_hook
			} else {
				HookValueKind.local
			}
			for _, operand in phi.operands {
				if operand_kind := v.kinds[operand.identifier.id] {
					kind = join_hook_kinds(kind, operand_kind)
				}
			}
			v.set(phi.place, kind)
		}
		for instr in block.instructions {
			v.instruction(instr, block.id in unconditional)!
		}
		for operand in each_terminal_operand(block.terminal) {
			v.visit(operand)!
		}
	}
	for _, detail in v.errors {
		v.env.record_error(detail)!
	}
}

fn (mut v HooksUsage) instruction(instr &Instruction, unconditional bool) ! {
	value := instr.value
	match value.kind {
		.load_global {
			hook := get_hook_kind(v.env, instr.lvalue.identifier)!
			v.set(instr.lvalue, if hook != .none_ { .known_hook } else { .global })
		}
		.load_context, .load_local {
			v.visit(value.place)!
			v.set(instr.lvalue, v.kind(value.place))
		}
		.store_local, .store_context {
			v.visit(value.value)!
			kind := join_hook_kinds(v.kind(value.value), v.kind(value.lvalue.place))
			v.set(value.lvalue.place, kind)
			v.set(instr.lvalue, kind)
		}
		.computed_load {
			v.visit(value.object)!
			kind := v.kind(value.object)
			v.set(instr.lvalue, join_hook_kinds(v.kind(instr.lvalue), kind))
		}
		.property_load {
			named_hook := !value.property_name.is_number && is_hook_name(value.property_name.str)
			object := v.kind(value.object)
			v.set(instr.lvalue, if object == .known_hook && !named_hook {
				HookValueKind.local
			} else {
				hook_property_kind(object, named_hook)
			})
		}
		.call_expression, .method_call {
			callee := if value.kind == .call_expression { value.callee } else { value.property }
			kind := v.kind(callee)
			if kind in [.known_hook, .potential_hook] && !unconditional {
				// Nothing more about this hook.
				v.set(callee, .error)
				v.report(callee, conditional_hook_reason, true)!
			} else if kind == .potential_hook {
				v.report(callee, 'Hooks must be the same function on every render, but this value may change over time to a different function. See https://react.dev/reference/rules/react-calls-components-and-hooks#dont-dynamically-use-hooks',
					false)!
			}
			for operand in each_instruction_operand(instr) {
				if voidptr(operand) != voidptr(callee) {
					v.visit(operand)!
				}
			}
		}
		.destructure {
			v.visit(value.value)!
			object := v.kind(value.value)
			for lvalue in each_instruction_lvalue(instr) {
				v.set(lvalue, hook_property_kind(object, has_hook_name(lvalue.identifier)))
			}
		}
		.object_method, .function_expression {
			v.function_expression(value.lowered_func)!
		}
		else {
			for operand in each_instruction_operand(instr) {
				v.visit(operand)!
			}
			for lvalue in each_instruction_lvalue(instr) {
				v.set(lvalue, v.kind(lvalue))
			}
		}
	}
}

// hook_property_kind is the kind of a property of a value, by whether it has the name of a hook.
fn hook_property_kind(object HookValueKind, is_hook bool) HookValueKind {
	return match object {
		.global {
			if is_hook { HookValueKind.known_hook } else { HookValueKind.global }
		}
		.local {
			if is_hook { HookValueKind.potential_hook } else { HookValueKind.local }
		}
		else { object }
	}
}

fn (mut v HooksUsage) function_expression(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.object_method, .function_expression {
					v.function_expression(value.lowered_func)!
				}
				.method_call, .call_expression {
					callee := if value.kind == .call_expression {
						value.callee
					} else {
						value.property
					}
					hook := get_hook_kind(v.env, callee.identifier)!
					if hook != .none_ {
						v.env.record_error(new_error_detail(
							category:    .hooks
							reason:      'Hooks must be called at the top level in the body of a function component or custom hook, and may not be called within function expressions. See the Rules of Hooks (https://react.dev/warnings/invalid-hook-call-warning)'
							loc:         callee.loc
							description: 'Cannot call ${if hook == .custom {
								'hook'
							} else {
								hook.text()
							}} within a function expression'
						))!
					}
				}
				else {}
			}
		}
	}
}
