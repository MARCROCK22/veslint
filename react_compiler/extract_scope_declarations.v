module react_compiler

// Port of ExtractScopeDeclarationsFromDestructuring.ts: a destructuring that declares some variables and
// assigns others (which a scope declares) becomes one that only declares, and the assignments after it.

struct DestructuredDeclarations {
mut:
	env &Environment
	// declared are DeclarationIds.
	declared map[int]bool
	// reassigned and renamed are for the destructuring at hand.
	reassigned map[int]bool
	renamed    []RenamedPlace
}

struct RenamedPlace {
	original  &Place
	temporary &Place
}

fn extract_scope_declarations_from_destructuring(mut func ReactiveFunction) ! {
	mut v := DestructuredDeclarations{
		env: func.env
	}
	for param in func.params {
		v.declared[param.place.identifier.declaration_id] = true
	}
	v.visit_block(mut func.body)!
}

fn (mut v DestructuredDeclarations) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut v, mut block)!
}

fn (mut v DestructuredDeclarations) transform(mut stmt ReactiveStatement) !Transformed {
	if stmt.kind != .instruction {
		if stmt.kind == .scope {
			for _, decl in stmt.scope.declarations {
				v.declared[decl.identifier.declaration_id] = true
			}
		}
		transform_inner(mut v, mut stmt)!
		return keep_statement
	}
	mut instructions := [stmt.instruction]
	mut result := keep_statement
	if stmt.instruction.value.kind == .destructure {
		assignments := v.split(mut stmt.instruction)!
		if assignments.len > 0 {
			instructions << assignments
			result = Transformed{
				kind:       .replace
				statements: instructions.map(instruction_statement(it))
			}
		}
	}
	for instr in instructions {
		for lvalue in each_instruction_lvalue_with_kind(instr) {
			if lvalue.kind != .reassign {
				v.declared[lvalue.place.identifier.declaration_id] = true
			}
		}
	}
	return result
}

// split is transformDestructuring; it gives the assignments that go after the instruction.
fn (mut v DestructuredDeclarations) split(mut instr Instruction) ![]&Instruction {
	mut lvalue := instr.value.lvalue
	v.reassigned.clear()
	v.renamed.clear()
	mut has_declaration := false
	for place in each_pattern_operand(lvalue.pattern) {
		if place.identifier.declaration_id in v.declared {
			v.reassigned[place.identifier.id] = true
		} else {
			has_declaration = true
		}
	}
	if !has_declaration {
		lvalue.kind = .reassign
		return []
	}
	map_pattern_operands(mut lvalue.pattern, mut v)!
	mut instructions := []&Instruction{}
	for item in v.renamed {
		instructions << &Instruction{
			id:     instr.id
			lvalue: unsafe { nil }
			value:  &InstructionValue{
				kind:   .store_local
				lvalue: &LValue{
					kind:  .reassign
					place: item.original
				}
				value:  item.temporary
				loc:    instr.value.loc
			}
			loc:    instr.loc
		}
	}
	return instructions
}

fn (mut v DestructuredDeclarations) map_place(place &Place) !&Place {
	if place.identifier.id !in v.reassigned {
		return unsafe { place }
	}
	mut temporary := clone_place_to_temporary(mut v.env, place)
	promote_temporary(mut temporary.identifier)!
	v.renamed << RenamedPlace{place, temporary}
	return temporary
}
