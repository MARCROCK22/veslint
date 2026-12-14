module react_compiler

// Port of RenameVariables.ts, CollectReferencedGlobals.ts and StabilizeBlockIds.ts.

// VariableNames is Scopes, with both visitors: `collecting` is for the names of the globals.
struct VariableNames {
	ReactiveVisitorBase
mut:
	collecting bool
	globals    map[string]bool
	seen       map[int]IdentifierName // by DeclarationId
	stack      []map[string]bool
}

// rename_variables gives every variable a name that no other one has where it is seen.
fn rename_variables(func &ReactiveFunction) ! {
	mut v := VariableNames{
		collecting: true
	}
	visit_reactive_function(func, mut v)!
	v.collecting = false
	v.stack << map[string]bool{}
	for param in func.params {
		v.visit(param.place.identifier)!
	}
	visit_reactive_function(func, mut v)!
}

fn (v &VariableNames) is_taken(name string) bool {
	if name in v.globals {
		return true
	}
	for names in v.stack {
		if name in names {
			return true
		}
	}
	return false
}

fn (mut v VariableNames) visit(item &Identifier) ! {
	if v.collecting || item.name.is_null() {
		return
	}
	mut identifier := unsafe { item }
	if name := v.seen[identifier.declaration_id] {
		identifier.name = name
		return
	}
	original := identifier.name.value
	prefix := if is_promoted_temporary(original) {
		't'
	} else if is_promoted_jsx_temporary(original) {
		'T'
	} else {
		'${original}$'
	}
	mut id := 0
	mut name := original
	if original.starts_with('#') {
		name = '${prefix}${id}'
		id++
	}
	for v.is_taken(name) {
		name = '${prefix}${id}'
		id++
	}
	identifier.name = make_identifier_name(name)!
	v.seen[identifier.declaration_id] = identifier.name
	v.stack[v.stack.len - 1][name] = true
}

fn (mut v VariableNames) visit_lvalue(id int, lvalue &Place) ! {
	v.visit(lvalue.identifier)!
}

fn (mut v VariableNames) visit_place(id int, place &Place) ! {
	v.visit(place.identifier)!
}

fn (mut v VariableNames) visit_block(block []&ReactiveStatement) ! {
	v.stack << map[string]bool{}
	traverse_block(mut v, block)!
	v.stack.pop()
}

fn (mut v VariableNames) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_block(mut v, stmt.instructions)!
}

fn (mut v VariableNames) visit_scope(stmt &ReactiveStatement) ! {
	for _, decl in stmt.scope.declarations {
		v.visit(decl.identifier)!
	}
	traverse_scope(mut v, stmt)!
}

fn (mut v VariableNames) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
	if value.kind in [.function_expression, .object_method] {
		visit_hir_function(value.lowered_func, mut v)!
	} else if v.collecting && value.kind == .load_global {
		v.globals[value.binding.name] = true
	}
}

// visit_param is visitParam, for visit_hir_function.
fn (mut v VariableNames) visit_param(place &Place) ! {
	v.visit(place.identifier)!
}

fn (mut v VariableNames) visit_instruction(instr &Instruction) ! {
	traverse_instruction(mut v, instr)!
}

fn (mut v VariableNames) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

// stabilize_block_ids numbers the labels from 0.
fn stabilize_block_ids(func &ReactiveFunction) {
	mut ids := map[int]int{}
	collect_referenced_labels(func.body, mut ids)
	rewrite_block_ids(func.body, mut ids)
}

fn new_label(mut ids map[int]int, id int) int {
	if known := ids[id] {
		return known
	}
	label := ids.len
	ids[id] = label
	return label
}

fn collect_referenced_labels(block []&ReactiveStatement, mut ids map[int]int) {
	for stmt in block {
		if stmt.kind == .scope && stmt.scope.has_early_return {
			new_label(mut ids, stmt.scope.early_return_value.label)
		} else if stmt.kind == .terminal && stmt.has_label && !stmt.label.implicit {
			new_label(mut ids, stmt.label.id)
		}
		for inner in stmt.inner_blocks() {
			collect_referenced_labels(inner, mut ids)
		}
	}
}

fn rewrite_block_ids(block []&ReactiveStatement, mut ids map[int]int) {
	for item in block {
		mut stmt := unsafe { item }
		if stmt.kind == .scope && stmt.scope.has_early_return {
			stmt.scope.early_return_value.label = new_label(mut ids, stmt.scope.early_return_value.label)
		} else if stmt.kind == .terminal {
			if stmt.has_label {
				stmt.label.id = new_label(mut ids, stmt.label.id)
			}
			if stmt.terminal.kind in [.break_, .continue_] {
				stmt.terminal.target = new_label(mut ids, stmt.terminal.target)
			}
		}
		for inner in stmt.inner_blocks() {
			rewrite_block_ids(inner, mut ids)
		}
	}
}
