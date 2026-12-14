module react_compiler

// Port of MergeReactiveScopesThatInvalidateTogether.ts: joins a scope with the one before it, or with the one
// around it, when both change at the same time.

struct LastUsage {
	ReactiveVisitorBase
mut:
	// at is the last instruction that reads a variable, by DeclarationId.
	at map[int]int
}

fn (mut v LastUsage) visit_place(id int, place &Place) ! {
	key := place.identifier.declaration_id
	if last := v.at[key] {
		if last >= id {
			return
		}
	}
	v.at[key] = id
}

fn (mut v LastUsage) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v LastUsage) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v LastUsage) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v LastUsage) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v LastUsage) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v LastUsage) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

// MergedScope are the statements `from`..`to` of a block, which become part of the scope at `from`.
struct MergedScope {
	block &ReactiveStatement = unsafe { nil }
	from  int
mut:
	to      int
	lvalues map[int]bool
}

struct ScopeMerger {
	last_usage map[int]int
mut:
	temporaries map[int]int
	// outer is the innermost scope that is open.
	outer &ReactiveScope = unsafe { nil }
}

fn merge_reactive_scopes_that_invalidate_together(mut func ReactiveFunction) ! {
	mut usage := LastUsage{}
	visit_reactive_function(func, mut usage)!
	mut m := ScopeMerger{
		last_usage: usage.at
	}
	m.visit_block(mut func.body)!
}

fn (mut m ScopeMerger) transform(mut stmt ReactiveStatement) !Transformed {
	if stmt.kind != .scope {
		transform_inner(mut m, mut stmt)!
		return keep_statement
	}
	outer := m.outer
	m.outer = stmt.scope
	transform_inner(mut m, mut stmt)!
	m.outer = outer
	if !isnil(outer) && are_equal_dependencies(outer.dependencies, stmt.scope.dependencies) {
		return replace_statement(...stmt.instructions)
	}
	return keep_statement
}

fn (mut m ScopeMerger) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut m, mut block)!
	merged := m.find_merged(block)
	if merged.len == 0 {
		return
	}
	mut next := []&ReactiveStatement{}
	mut index := 0
	for entry in merged {
		if index < entry.from {
			next << block[index..entry.from]
			index = entry.from
		}
		mut scope := block[entry.from]
		next << scope
		index++
		for index < entry.to {
			stmt := block[index]
			index++
			if stmt.kind == .scope {
				scope.instructions << stmt.instructions
				scope.scope.merged[stmt.scope.id] = true
			} else {
				scope.instructions << stmt
			}
		}
	}
	next << block[index..]
	block.clear()
	block << next
}

fn (mut m ScopeMerger) find_merged(block []&ReactiveStatement) []MergedScope {
	mut merged := []MergedScope{}
	mut current := MergedScope{}
	for i, stmt in block {
		match stmt.kind {
			.terminal, .pruned_scope {
				current.close(mut merged)
			}
			.instruction {
				if !isnil(current.block) && !m.can_be_between(stmt.instruction, mut current) {
					current.close(mut merged)
				}
			}
			.scope {
				mut scope := unsafe { stmt.scope }
				if !isnil(current.block) && m.can_merge(current.block.scope, scope)
					&& m.are_last_used_by(scope, current.lvalues) {
					mut into := unsafe { current.block.scope }
					into.range.end = int_max(into.range.end, scope.range.end)
					for key, decl in scope.declarations {
						into.declarations[key] = decl
					}
					m.update_declarations(mut into)
					current.to = i + 1
					current.lvalues.clear()
					if !is_eligible_for_merging(scope) {
						current.close(mut merged)
					}
				} else {
					current.close(mut merged)
					if is_eligible_for_merging(scope) {
						current = MergedScope{
							block: stmt
							from:  i
							to:    i + 1
						}
					}
				}
			}
		}
	}
	current.close(mut merged)
	return merged
}

// close is reset(): it does nothing without a scope.
fn (mut s MergedScope) close(mut merged []MergedScope) {
	if !isnil(s.block) && s.to > s.from + 1 {
		merged << s
	}
	s = MergedScope{}
}

// can_be_between says if an instruction between two scopes can be inside of the merged one.
fn (mut m ScopeMerger) can_be_between(instr &Instruction, mut current MergedScope) bool {
	value := instr.value
	match value.kind {
		.binary_expression, .computed_load, .jsx_text, .load_global, .load_local, .primitive,
		.property_load, .template_literal, .unary_expression {
			if !isnil(instr.lvalue) {
				id := instr.lvalue.identifier.declaration_id
				current.lvalues[id] = true
				if value.kind == .load_local {
					m.temporaries[id] = value.place.identifier.declaration_id
				}
			}
			return true
		}
		.store_local {
			if value.lvalue.kind != .const_ {
				return false
			}
			for lvalue in each_instruction_lvalue(instr) {
				current.lvalues[lvalue.identifier.declaration_id] = true
			}
			from := value.value.identifier.declaration_id
			m.temporaries[value.lvalue.place.identifier.declaration_id] = m.temporaries[from] or {
				from
			}
			return true
		}
		else {
			return false
		}
	}
}

// update_declarations removes the ones that are not read after the scope.
fn (m &ScopeMerger) update_declarations(mut scope ReactiveScope) {
	for id in scope.declarations.keys() {
		decl := scope.declarations[id] or { continue }
		last := m.last_usage[decl.identifier.declaration_id] or { continue }
		if last < scope.range.end {
			scope.declarations.delete(id)
		}
	}
}

fn (m &ScopeMerger) are_last_used_by(scope &ReactiveScope, lvalues map[int]bool) bool {
	for id, _ in lvalues {
		last := m.last_usage[id] or { continue }
		if last >= scope.range.end {
			return false
		}
	}
	return true
}

fn (m &ScopeMerger) can_merge(current &ReactiveScope, next &ReactiveScope) bool {
	if current.reassignments.len != 0 || next.reassignments.len != 0 {
		return false
	}
	if are_equal_dependencies(current.dependencies, next.dependencies) {
		return true
	}
	// The outputs of one are the inputs of the other.
	mut outputs := []&ReactiveScopeDependency{}
	for _, decl in current.declarations {
		outputs << &ReactiveScopeDependency{
			identifier: decl.identifier
			reactive:   true
		}
	}
	if are_equal_dependencies(outputs, next.dependencies) {
		return true
	}
	if next.dependencies.len == 0 {
		return false
	}
	for dep in next.dependencies {
		if dep.path.len != 0 || !is_always_invalidating_type(dep.identifier.type_) {
			return false
		}
		id := dep.identifier.declaration_id
		source := m.temporaries[id] or { id }
		if !outputs.any(it.identifier.declaration_id == id
			|| it.identifier.declaration_id == source) {
			return false
		}
	}
	return true
}

fn is_always_invalidating_type(t &Type) bool {
	return match t.kind {
		.object {
			t.shape_id in ['BuiltInArray', 'BuiltInObject', 'BuiltInFunction', 'BuiltInJsx']
		}
		.function { true }
		else { false }
	}
}

fn are_equal_dependencies(a []&ReactiveScopeDependency, b []&ReactiveScopeDependency) bool {
	if a.len != b.len {
		return false
	}
	for dep in a {
		mut found := false
		for other in b {
			if dep.identifier.declaration_id == other.identifier.declaration_id
				&& are_equal_paths(dep.path, other.path) {
				found = true
				break
			}
		}
		if !found {
			return false
		}
	}
	return true
}

fn is_eligible_for_merging(scope &ReactiveScope) bool {
	if scope.dependencies.len == 0 {
		return true
	}
	for _, decl in scope.declarations {
		if is_always_invalidating_type(decl.identifier.type_) {
			return true
		}
	}
	return false
}
