module react_compiler

// Port of RewriteInstructionKindsBasedOnReassignment.ts: the first declaration of a variable is a const,
// or a let if something assigns it later; the other ones are reassignments.

fn rewrite_instruction_kinds_based_on_reassignment(mut func HIRFunction) ! {
	mut declarations := map[int]&LValue{}
	for param in func.params {
		declare_let(mut declarations, param.place)
	}
	for place in func.context {
		declare_let(mut declarations, place)
	}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.declare_local {
					place := value.lvalue.place
					if place.identifier.declaration_id in declarations {
						return invariant_error('Expected variable not to be defined prior to declaration',
							'${print_place(place)} was already defined', place.loc)
					}
					declarations[place.identifier.declaration_id] = value.lvalue
				}
				.store_local {
					mut lvalue := value.lvalue
					if lvalue.place.identifier.name.is_null() {
						continue
					}
					if mut declaration := declarations[lvalue.place.identifier.declaration_id] {
						declaration.kind = .let_
						lvalue.kind = .reassign
					} else {
						declarations[lvalue.place.identifier.declaration_id] = lvalue
						lvalue.kind = .const_
					}
				}
				.destructure {
					rewrite_destructure_kind(mut declarations, block, value)!
				}
				.postfix_update, .prefix_update {
					place := value.update_lvalue
					mut declaration := declarations[place.identifier.declaration_id] or {
						return invariant_error('Expected variable to have been defined', 'No declaration for ${print_place(place)}',
							place.loc)
					}
					declaration.kind = .let_
				}
				else {}
			}
		}
	}
}

fn declare_let(mut declarations map[int]&LValue, place &Place) {
	if !place.identifier.name.is_null() {
		declarations[place.identifier.declaration_id] = &LValue{
			kind:  .let_
			place: place
		}
	}
}

fn rewrite_destructure_kind(mut declarations map[int]&LValue, block &BasicBlock, value &InstructionValue) ! {
	mut lvalue := value.lvalue
	mut known := false
	mut kind := InstructionKind.const_
	for place in each_pattern_operand(lvalue.pattern) {
		mut next := InstructionKind.const_
		mut text := "other places were `\${kind}` but '${print_place(place)}' is const"
		if !place.identifier.name.is_null() {
			if mut declaration := declarations[place.identifier.declaration_id] {
				next = .reassign
				if !known || kind == next {
					declaration.kind = .let_
				}
				text = "Other places were `\${kind}` but '${print_place(place)}' is reassigned"
			} else {
				if block.kind == .value {
					return invariant_error('TODO: Handle reassignment in a value block where the original declaration was removed by dead code elimination (DCE)',
						'', place.loc)
				}
				declarations[place.identifier.declaration_id] = lvalue
				text = "Other places were `\${kind}` but '${print_place(place)}' is const"
			}
		}
		if known && kind != next {
			return invariant_error('Expected consistent kind for destructuring', text.replace('\${kind}',
				kind.text()), place.loc)
		}
		known = true
		kind = next
	}
	if !known {
		return invariant_error('Expected at least one operand', '', generated_source)
	}
	lvalue.kind = kind
}
