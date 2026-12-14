module react_compiler

// Port of CollectReactiveIdentifiers.ts and PruneNonReactiveDependencies.ts.

struct ReactiveIdentifiers {
	ReactiveVisitorBase
mut:
	ids map[int]bool
}

fn collect_reactive_identifiers(func &ReactiveFunction) !map[int]bool {
	mut v := ReactiveIdentifiers{}
	visit_reactive_function(func, mut v)!
	return v.ids
}

fn (mut v ReactiveIdentifiers) visit_lvalue(id int, lvalue &Place) ! {
	v.visit_place(id, lvalue)!
}

fn (mut v ReactiveIdentifiers) visit_place(id int, place &Place) ! {
	if place.reactive {
		v.ids[place.identifier.id] = true
	}
}

fn (mut v ReactiveIdentifiers) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
	for id, decl in stmt.scope.declarations {
		stable_ref := is_use_ref_type(decl.identifier) && decl.identifier.id !in v.ids
		if !is_primitive_type(decl.identifier) && !stable_ref {
			v.ids[id] = true
		}
	}
}

fn (mut v ReactiveIdentifiers) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v ReactiveIdentifiers) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v ReactiveIdentifiers) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v ReactiveIdentifiers) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v ReactiveIdentifiers) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

struct NonReactiveDependencies {
	ReactiveVisitorBase
mut:
	reactive map[int]bool
}

// prune_non_reactive_dependencies removes the dependencies that never change.
fn prune_non_reactive_dependencies(func &ReactiveFunction) ! {
	mut v := NonReactiveDependencies{
		reactive: collect_reactive_identifiers(func)!
	}
	visit_reactive_function(func, mut v)!
}

fn (v &NonReactiveDependencies) has(place &Place) bool {
	return place.identifier.id in v.reactive
}

fn (mut v NonReactiveDependencies) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
	value := instr.value
	lvalue := instr.lvalue
	has_lvalue := !isnil(lvalue)
	match value.kind {
		.load_local {
			if has_lvalue && v.has(value.place) {
				v.reactive[lvalue.identifier.id] = true
			}
		}
		.store_local {
			if v.has(value.value) {
				v.reactive[value.lvalue.place.identifier.id] = true
				if has_lvalue {
					v.reactive[lvalue.identifier.id] = true
				}
			}
		}
		.destructure {
			if v.has(value.value) {
				for place in each_pattern_operand(value.lvalue.pattern) {
					if !is_stable_type(place.identifier) {
						v.reactive[place.identifier.id] = true
					}
				}
				if has_lvalue {
					v.reactive[lvalue.identifier.id] = true
				}
			}
		}
		.property_load {
			if has_lvalue && v.has(value.object) && !is_stable_type(lvalue.identifier) {
				v.reactive[lvalue.identifier.id] = true
			}
		}
		.computed_load {
			if has_lvalue && (v.has(value.object) || v.has(value.property)) {
				v.reactive[lvalue.identifier.id] = true
			}
		}
		else {}
	}
}

fn (mut v NonReactiveDependencies) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
	mut scope := unsafe { stmt.scope }
	scope.dependencies = scope.dependencies.filter(it.identifier.id in v.reactive)
	if scope.dependencies.len > 0 {
		for _, decl in scope.declarations {
			v.reactive[decl.identifier.id] = true
		}
		for identifier in scope.reassignments {
			v.reactive[identifier.id] = true
		}
	}
}

fn (mut v NonReactiveDependencies) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v NonReactiveDependencies) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v NonReactiveDependencies) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v NonReactiveDependencies) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}
