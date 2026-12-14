module react_compiler

// Port of InferReactiveScopeVariables.ts: the values that are mutated together get the same scope, whose
// range covers the mutations of all of them.

pub fn infer_reactive_scope_variables(mut func HIRFunction) ! {
	mut identifiers := find_disjoint_mutable_values(func)
	mut env := func.env
	mut scopes := map[int]&ReactiveScope{}
	for i in 0 .. identifiers.items.len {
		group := identifiers.group(i)
		mut identifier := identifiers.items[i]
		mut scope := scopes[group] or { unsafe { &ReactiveScope(nil) } }
		if isnil(scope) {
			scope = &ReactiveScope{
				id:    env.next_scope_id()
				range: identifier.mutable_range
				loc:   identifier.loc
			}
			scopes[group] = scope
		} else {
			range := identifier.mutable_range
			if scope.range.start == 0 {
				scope.range.start = range.start
			} else if range.start != 0 && range.start < scope.range.start {
				scope.range.start = range.start
			}
			if range.end > scope.range.end {
				scope.range.end = range.end
			}
			scope.loc = merge_location(scope.loc, identifier.loc)
		}
		identifier.scope = scope
		identifier.mutable_range = scope.range
	}

	mut max_instruction := 0
	for _, block in func.body.blocks {
		for instr in block.instructions {
			if instr.id > max_instruction {
				max_instruction = instr.id
			}
		}
		if block.terminal.id > max_instruction {
			max_instruction = block.terminal.id
		}
	}
	for _, scope in scopes {
		if scope.range.start == 0 || scope.range.end == 0 || max_instruction == 0
			|| scope.range.end > max_instruction + 1 {
			return invariant_error('Invalid mutable range for scope', 'Scope @${scope.id} has range [${scope.range.start}:${scope.range.end}] but the valid range is [1:${
				max_instruction + 1}]', generated_source)
		}
	}
}

fn min_int(a int, b int) int {
	return if a < b { a } else { b }
}

fn max_int(a int, b int) int {
	return if a > b { a } else { b }
}

// merge_location takes the smallest and the largest line and column, each on its own, as upstream.
fn merge_location(l SourceLocation, r SourceLocation) SourceLocation {
	if l.is_generated() {
		return r
	}
	if r.is_generated() {
		return l
	}
	return SourceLocation{
		start_line:   min_int(l.start_line, r.start_line)
		start_column: min_int(l.start_column, r.start_column)
		end_line:     max_int(l.end_line, r.end_line)
		end_column:   max_int(l.end_column, r.end_column)
		start:        min_int(l.start, r.start)
		end:          max_int(l.end, r.end)
	}
}

// is_mutable: the place may be mutated at the instruction `id`, or later.
@[inline]
pub fn is_mutable(id int, place &Place) bool {
	return in_range(id, place.identifier.mutable_range)
}

@[inline]
pub fn in_range(id int, range &MutableRange) bool {
	return id >= range.start && id < range.end
}

// first_instruction_id is `block.instructions.at(0)?.id ?? block.terminal.id`.
pub fn first_instruction_id(block &BasicBlock) int {
	return if block.instructions.len > 0 { block.instructions[0].id } else { block.terminal.id }
}

fn may_allocate(instr &Instruction) bool {
	value := instr.value
	return match value.kind {
		.destructure {
			does_pattern_contain_spread_element(value.lvalue.pattern)
		}
		.tagged_template_expression, .call_expression, .method_call {
			instr.lvalue.identifier.type_.kind != .primitive
		}
		.reg_exp_literal, .property_store, .computed_store, .array_expression, .jsx_expression,
		.jsx_fragment,
		.new_expression, .object_expression, .unsupported_node, .object_method, .function_expression {
			true
		}
		else {
			false
		}
	}
}

// find_disjoint_mutable_values groups the identifiers that are mutated together.
pub fn find_disjoint_mutable_values(func &HIRFunction) DisjointSet[Identifier] {
	mut sets := DisjointSet[Identifier]{}
	mut declarations := map[int]&Identifier{}
	for _, block in func.body.blocks {
		// A phi that is mutated after its creation is in the scope of its operands.
		for phi in block.phis {
			range := phi.place.identifier.mutable_range
			if range.start + 1 != range.end && range.end > first_instruction_id(block) {
				mut operands := [phi.place.identifier]
				if declaration := declarations[phi.place.identifier.declaration_id] {
					operands << declaration
				}
				for _, operand in phi.operands {
					operands << operand.identifier
				}
				sets.union_(operands)
			}
		}
		for instr in block.instructions {
			mut operands := []&Identifier{}
			value := instr.value
			range := instr.lvalue.identifier.mutable_range
			if range.end > range.start + 1 || may_allocate(instr) {
				operands << instr.lvalue.identifier
			}
			match value.kind {
				.declare_local, .declare_context {
					declare_identifier(mut declarations, value.lvalue.place)
				}
				.store_local, .store_context, .destructure {
					for place in each_instruction_value_lvalue(value) {
						declare_identifier(mut declarations, place)
						stored := place.identifier.mutable_range
						if stored.end > stored.start + 1 {
							operands << place.identifier
						}
					}
					if is_mutable(instr.id, value.value) && value.value.identifier.mutable_range.start > 0 {
						operands << value.value.identifier
					}
				}
				else {
					// A global has no scope: its range starts at 0.
					for operand in each_instruction_operand(instr) {
						if is_mutable(instr.id, operand) && operand.identifier.mutable_range.start > 0 {
							operands << operand.identifier
						}
					}
					if value.kind == .method_call {
						operands << value.property.identifier
					}
				}
			}
			if operands.len > 0 {
				sets.union_(operands)
			}
		}
	}
	return sets
}

fn declare_identifier(mut declarations map[int]&Identifier, place &Place) {
	id := place.identifier.declaration_id
	if id !in declarations {
		declarations[id] = place.identifier
	}
}
