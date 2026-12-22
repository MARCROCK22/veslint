module react_compiler

// Ports of AlignMethodCallScopes.ts and AlignObjectMethodScopes.ts.

// align_method_call_scopes makes a method call and the load of its method be in one scope, or in none.
fn align_method_call_scopes(func &HIRFunction) {
	mut scope_mapping := map[int]&ReactiveScope{}
	mut merged := ScopeGroups{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			if value.kind == .method_call {
				lvalue_scope := instr.lvalue.identifier.scope
				property := value.property.identifier
				if !isnil(lvalue_scope) {
					if !isnil(property.scope) {
						merged.join(lvalue_scope, property.scope)
					} else {
						scope_mapping[property.id] = lvalue_scope
					}
				} else if !isnil(property.scope) {
					scope_mapping[property.id] = unsafe { nil }
				}
			} else if value.kind in [.function_expression, .object_method] {
				align_method_call_scopes(value.lowered_func)
			}
		}
	}
	for group in merged.each() {
		if voidptr(group.scope) != voidptr(group.root) {
			group.root.range.extend(group.scope.range)
		}
	}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			identifier := instr.lvalue.identifier
			if identifier.id in scope_mapping {
				identifier.set_scope(scope_mapping[identifier.id] or { unsafe { nil } })
			} else if !isnil(identifier.scope) {
				root := unsafe { merged.find(identifier.scope) }
				if !isnil(root) {
					identifier.set_scope(root)
				}
			}
		}
	}
}

fn find_object_method_scopes(func &HIRFunction) !ScopeGroups {
	mut object_methods := map[voidptr]bool{}
	mut groups := ScopeGroups{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			if value.kind == .object_method {
				object_methods[voidptr(instr.lvalue.identifier)] = true
			} else if value.kind == .object_expression {
				for operand in each_instruction_value_operand(value) {
					if voidptr(operand.identifier) !in object_methods {
						continue
					}
					operand_scope := operand.identifier.scope
					lvalue_scope := instr.lvalue.identifier.scope
					if isnil(operand_scope) || isnil(lvalue_scope) {
						return invariant_error('Internal error: Expected all ObjectExpressions and ObjectMethods to have non-null scope.',
							'', generated_source)
					}
					groups.join(operand_scope, lvalue_scope)
				}
			}
		}
	}
	return groups
}

// align_object_method_scopes puts an object and its methods in one scope.
fn align_object_method_scopes(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			if instr.value.kind in [.function_expression, .object_method] {
				align_object_method_scopes(instr.value.lowered_func)!
			}
		}
	}
	mut groups := find_object_method_scopes(func)!
	for group in groups.each() {
		if voidptr(group.scope) != voidptr(group.root) {
			group.root.range.extend(group.scope.range)
		}
	}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			identifier := instr.lvalue.identifier
			if !isnil(identifier.scope) {
				root := unsafe { groups.find(identifier.scope) }
				if !isnil(root) {
					identifier.set_scope(root)
				}
			}
		}
	}
}
