module react_compiler

// Port of PromoteUsedTemporaries.ts: gives a name to the temporaries that have to be variables in the output.

struct PrunedTemporary {
	active_scopes []int
mut:
	used_outside_scope bool
}

@[heap]
struct Promotable {
mut:
	// by DeclarationId
	tags     map[int]bool
	promoted map[int]bool
	pruned   map[int]PrunedTemporary
}

fn (mut p Promotable) promote(item &Identifier) ! {
	mut identifier := unsafe { item }
	if !identifier.name.is_null() {
		return invariant_error('promoteTemporary: Expected to be called only for temporary variables',
			'', generated_source)
	}
	if identifier.declaration_id in p.tags {
		promote_temporary_jsx_tag(mut identifier)!
	} else {
		promote_temporary(mut identifier)!
	}
	p.promoted[identifier.declaration_id] = true
}

fn promote_used_temporaries(func &ReactiveFunction) ! {
	mut state := &Promotable{}
	mut collect := CollectPromotable{
		state: state
	}
	visit_reactive_function(func, mut collect)!
	for param in func.params {
		if param.place.identifier.name.is_null() {
			state.promote(param.place.identifier)!
		}
	}
	mut promote := PromoteTemporaries{
		state: state
	}
	visit_reactive_function(func, mut promote)!
	mut interposed := PromoteInterposed{
		state: state
	}
	for param in func.params {
		interposed.consts[param.place.identifier.id] = true
	}
	visit_reactive_function(func, mut interposed)!
	mut all := PromoteAllInstances{
		state: state
	}
	visit_reactive_function(func, mut all)!
}

struct CollectPromotable {
	ReactiveVisitorBase
mut:
	state  &Promotable
	active []int
}

fn (mut v CollectPromotable) visit_place(id int, place &Place) ! {
	if v.active.len == 0 {
		return
	}
	if pruned := v.state.pruned[place.identifier.declaration_id] {
		if v.active.last() !in pruned.active_scopes {
			v.state.pruned[place.identifier.declaration_id] = PrunedTemporary{
				active_scopes:      pruned.active_scopes
				used_outside_scope: true
			}
		}
	}
}

fn (mut v CollectPromotable) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
	if value.kind == .jsx_expression && !isnil(value.tag) {
		v.state.tags[value.tag.identifier.declaration_id] = true
	}
}

fn (mut v CollectPromotable) visit_pruned_scope(stmt &ReactiveStatement) ! {
	for _, decl in stmt.scope.declarations {
		v.state.pruned[decl.identifier.declaration_id] = PrunedTemporary{
			active_scopes: v.active.clone()
		}
	}
	v.visit_block(stmt.instructions)!
}

fn (mut v CollectPromotable) visit_scope(stmt &ReactiveStatement) ! {
	v.active << stmt.scope.id
	traverse_scope(mut v, stmt)!
	v.active.pop()
}

fn (mut v CollectPromotable) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v CollectPromotable) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v CollectPromotable) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

struct PromoteTemporaries {
	ReactiveVisitorBase
mut:
	state &Promotable
}

fn (mut v PromoteTemporaries) visit_param(place &Place) ! {
	if place.identifier.name.is_null() {
		v.state.promote(place.identifier)!
	}
}

fn (mut v PromoteTemporaries) visit_scope(stmt &ReactiveStatement) ! {
	for dep in stmt.scope.dependencies {
		if dep.identifier.name.is_null() {
			v.state.promote(dep.identifier)!
		}
	}
	for _, decl in stmt.scope.declarations {
		if decl.identifier.name.is_null() {
			v.state.promote(decl.identifier)!
		}
	}
	traverse_scope(mut v, stmt)!
}

fn (mut v PromoteTemporaries) visit_pruned_scope(stmt &ReactiveStatement) ! {
	for _, decl in stmt.scope.declarations {
		if decl.identifier.name.is_null() {
			if pruned := v.state.pruned[decl.identifier.declaration_id] {
				if pruned.used_outside_scope {
					v.state.promote(decl.identifier)!
				}
			}
		}
	}
	traverse_scope(mut v, stmt)!
}

fn (mut v PromoteTemporaries) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
	if value.kind in [.function_expression, .object_method] {
		visit_hir_function(value.lowered_func, mut v)!
	}
}

fn (mut v PromoteTemporaries) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v PromoteTemporaries) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v PromoteTemporaries) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

// InterposedTemporary is a temporary that is not a variable yet, and how many instructions with effects
// there were before it.
struct InterposedTemporary {
	identifier &Identifier
	effects    int
}

// PromoteInterposed is PromoteInterposedTemporaries: a temporary whose value is read after something that could
// change it.
struct PromoteInterposed {
	ReactiveVisitorBase
mut:
	state       &Promotable
	consts      map[int]bool
	globals     map[int]bool
	temporaries map[int]InterposedTemporary
	// effects is how many instructions with effects there were. Upstream marks every temporary at each.
	effects int
}

fn (mut v PromoteInterposed) visit_place(id int, place &Place) ! {
	if item := v.temporaries[place.identifier.id] {
		if item.effects < v.effects && item.identifier.name.is_null()
			&& item.identifier.id !in v.consts {
			v.state.promote(item.identifier)!
		}
	}
}

fn (mut v PromoteInterposed) add_temporary(lvalue &Place) {
	if !isnil(lvalue) && lvalue.identifier.name.is_null() {
		v.temporaries[lvalue.identifier.id] = InterposedTemporary{
			identifier: lvalue.identifier
			effects:    v.effects
		}
	}
}

fn (mut v PromoteInterposed) visit_instruction(instr &Instruction) ! {
	value := instr.value
	for lvalue in each_instruction_value_lvalue(value) {
		if lvalue.identifier.name.is_null() {
			return invariant_error('PromoteInterposedTemporaries: Assignment targets not expected to be temporaries',
				'', instr.loc)
		}
	}
	has_lvalue := !isnil(instr.lvalue)
	is_const := !isnil(value.lvalue) && value.lvalue.kind in [.const_, .hoisted_const]
	match value.kind {
		.call_expression, .method_call, .await, .property_store, .property_delete, .computed_store,
		.computed_delete, .postfix_update, .prefix_update, .store_local, .store_context,
		.store_global, .destructure {
			if is_const {
				for place in each_instruction_value_lvalue(value) {
					v.consts[place.identifier.id] = true
				}
			}
			if value.kind == .method_call {
				v.consts[value.property.identifier.id] = true
			}
			traverse_instruction(mut v, instr)!
			if !is_const && (!has_lvalue || !instr.lvalue.identifier.name.is_null()) {
				v.effects++
			}
			v.add_temporary(instr.lvalue)
			return
		}
		.declare_context, .declare_local {
			if is_const {
				v.consts[value.lvalue.place.identifier.id] = true
			}
		}
		.load_context, .load_local {
			if has_lvalue && instr.lvalue.identifier.name.is_null() {
				if value.place.identifier.id in v.consts {
					v.consts[instr.lvalue.identifier.id] = true
				}
				v.add_temporary(instr.lvalue)
			}
		}
		.property_load, .computed_load {
			if has_lvalue {
				if value.object.identifier.id in v.globals {
					v.globals[instr.lvalue.identifier.id] = true
					v.consts[instr.lvalue.identifier.id] = true
				}
				v.add_temporary(instr.lvalue)
			}
		}
		.load_global {
			if has_lvalue {
				v.globals[instr.lvalue.identifier.id] = true
			}
		}
		else {}
	}
	traverse_instruction(mut v, instr)!
}

fn (mut v PromoteInterposed) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v PromoteInterposed) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v PromoteInterposed) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v PromoteInterposed) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
}

fn (mut v PromoteInterposed) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}

// PromoteAllInstances is PromoteAllInstancedOfPromotedTemporaries: the other identifiers of a variable
// that has a name now.
struct PromoteAllInstances {
	ReactiveVisitorBase
mut:
	state &Promotable
}

fn (mut v PromoteAllInstances) visit_identifier(identifier &Identifier) ! {
	if identifier.name.is_null() && identifier.declaration_id in v.state.promoted {
		v.state.promote(identifier)!
	}
}

fn (mut v PromoteAllInstances) visit_place(id int, place &Place) ! {
	v.visit_identifier(place.identifier)!
}

fn (mut v PromoteAllInstances) visit_lvalue(id int, lvalue &Place) ! {
	v.visit_identifier(lvalue.identifier)!
}

fn (mut v PromoteAllInstances) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
	for _, decl in stmt.scope.declarations {
		v.visit_identifier(decl.identifier)!
	}
	for dep in stmt.scope.dependencies {
		v.visit_identifier(dep.identifier)!
	}
	for identifier in stmt.scope.reassignments {
		v.visit_identifier(identifier)!
	}
}

fn (mut v PromoteAllInstances) visit_pruned_scope(stmt &ReactiveStatement) ! {
	v.visit_scope(stmt)!
}

fn (mut v PromoteAllInstances) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v PromoteAllInstances) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v PromoteAllInstances) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v PromoteAllInstances) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}
