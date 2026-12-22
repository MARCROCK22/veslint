module react_compiler

// Port of PruneNonEscapingScopes.ts: removes the scopes whose values do not leave the function (they are not
// returned nor given to a hook) and nothing that does depends on them.

enum MemoizationLevel {
	never
	unmemoized
	conditional
	memoized
}

// join is joinAliases: the levels are in the order in which one wins.
fn (a MemoizationLevel) join(b MemoizationLevel) MemoizationLevel {
	return if int(a) > int(b) { a } else { b }
}

@[heap]
struct EscapeNode {
mut:
	level        MemoizationLevel
	memoized     bool
	dependencies map[int]bool
	scopes       map[int]bool
	seen         bool
}

@[heap]
struct EscapeScope {
	dependencies []int
mut:
	seen bool
}

struct LeveledPlace {
	place &Place
	level MemoizationLevel
}

struct MemoizationInputs {
mut:
	lvalues []LeveledPlace
	rvalues []&Place
}

fn (mut m MemoizationInputs) add(lvalue &Place, level MemoizationLevel) {
	if !isnil(lvalue) {
		m.lvalues << LeveledPlace{lvalue, level}
	}
}

// EscapeAnalysis is State and CollectDependenciesVisitor. The ids are DeclarationIds.
struct EscapeAnalysis {
	ReactiveVisitorBase
	env &Environment
mut:
	definitions map[int]int
	identifiers map[int]&EscapeNode
	scopes      map[int]&EscapeScope
	escaping    map[int]bool
	// active are the scopes that are open.
	active []int
	// memoized is the result.
	memoized map[int]bool
	depth    int
}

fn prune_non_escaping_scopes(mut func ReactiveFunction) ! {
	mut a := EscapeAnalysis{
		env: func.env
	}
	for param in func.params {
		a.identifiers[param.place.identifier.declaration_id] = &EscapeNode{}
	}
	visit_reactive_function(func, mut a)!
	for id, _ in a.escaping {
		a.memoize(id, false)!
	}
	mut p := NonEscapingScopes{
		memoized: a.memoized
	}
	p.visit_block(mut func.body)!
}

fn (mut a EscapeAnalysis) memoize(id int, force bool) !bool {
	mut node := a.identifiers[id] or {
		return invariant_error('Expected a node for all identifiers, none found for `${id}`',
			'', generated_source)
	}
	if node.seen {
		return node.memoized
	}
	a.depth++
	if a.depth > max_graph_depth {
		return error('Maximum call stack size exceeded')
	}
	defer {
		a.depth--
	}
	node.seen = true
	mut has_memoized_dependency := false
	for dep, _ in node.dependencies {
		if a.memoize(dep, false)! {
			has_memoized_dependency = true
		}
	}
	node.memoized = match node.level {
		.memoized { true }
		.conditional { has_memoized_dependency || force }
		.unmemoized { force }
		.never { false }
	}
	if node.memoized {
		a.memoized[id] = true
		for scope, _ in node.scopes {
			a.memoize_scope(scope)!
		}
	}
	return node.memoized
}

// memoize_scope is forceMemoizeScopeDependencies.
fn (mut a EscapeAnalysis) memoize_scope(id int) ! {
	mut node := a.scopes[id] or {
		return invariant_error('Expected a node for all scopes', '', generated_source)
	}
	if node.seen {
		return
	}
	node.seen = true
	for dep in node.dependencies {
		a.memoize(dep, true)!
	}
}

fn (a &EscapeAnalysis) definition(place &Place) int {
	id := place.identifier.declaration_id
	return a.definitions[id] or { id }
}

fn (mut a EscapeAnalysis) visit_operand(id int, place &Place, identifier int) ! {
	scope := unsafe { get_place_scope(id, place) }
	if isnil(scope) {
		return
	}
	if scope.id !in a.scopes {
		a.scopes[scope.id] = &EscapeScope{
			dependencies: scope.dependencies.map(it.identifier.declaration_id)
		}
	}
	mut node := a.identifiers[identifier] or {
		return invariant_error('Expected identifier to be initialized', '[${id}] operand=${print_place(place)} for identifier declaration ${identifier}',
			place.loc)
	}
	node.scopes[scope.id] = true
}

// inputs is computeMemoizationInputs: what a value writes to and what it reads.
fn (mut a EscapeAnalysis) inputs(value &InstructionValue, lvalue &Place) !MemoizationInputs {
	mut m := MemoizationInputs{}
	match value.kind {
		.conditional_expression {
			m.add(lvalue, .conditional)
			m.rvalues << a.inputs(value.consequent_value, unsafe { nil })!.rvalues
			m.rvalues << a.inputs(value.alternate_value, unsafe { nil })!.rvalues
		}
		.logical_expression {
			m.add(lvalue, .conditional)
			m.rvalues << a.inputs(value.left_value, unsafe { nil })!.rvalues
			m.rvalues << a.inputs(value.right_value, unsafe { nil })!.rvalues
		}
		.sequence_expression {
			for instr in value.instructions {
				a.visit_value_for_memoization(instr.id, instr.value, instr.lvalue)!
			}
			m.add(lvalue, .conditional)
			m.rvalues << a.inputs(value.inner_value, unsafe { nil })!.rvalues
		}
		.optional_expression {
			m.add(lvalue, .conditional)
			m.rvalues << a.inputs(value.inner_value, unsafe { nil })!.rvalues
		}
		.jsx_expression {
			m.add(lvalue, .memoized)
			if !isnil(value.tag) {
				m.rvalues << value.tag
			}
			for prop in value.props {
				m.rvalues << prop.place
			}
			m.rvalues << value.children
		}
		.jsx_fragment {
			m.add(lvalue, .memoized)
			m.rvalues << value.children
		}
		.next_property_of, .start_memoize, .finish_memoize, .debugger, .computed_delete,
		.property_delete, .load_global, .meta_property, .template_literal, .primitive, .jsx_text,
		.binary_expression, .unary_expression {
			if a.env.config.enable_preserve_existing_memoization_guarantees {
				m.add(lvalue, .conditional)
				m.rvalues << each_reactive_value_operand(value)
			} else {
				m.add(lvalue, .never)
			}
		}
		.await, .type_cast_expression {
			m.add(lvalue, .conditional)
			m.rvalues << value.value
		}
		.iterator_next {
			m.add(lvalue, .conditional)
			m.rvalues << value.iterator
			m.rvalues << value.collection
		}
		.get_iterator {
			m.add(lvalue, .conditional)
			m.rvalues << value.collection
		}
		.load_local, .load_context {
			m.add(lvalue, .conditional)
			m.rvalues << value.place
		}
		.declare_context {
			m.add(value.lvalue.place, .memoized)
			m.add(lvalue, .unmemoized)
		}
		.declare_local {
			m.add(value.lvalue.place, .unmemoized)
			m.add(lvalue, .unmemoized)
		}
		.prefix_update, .postfix_update {
			m.add(value.update_lvalue, .conditional)
			m.add(lvalue, .conditional)
			m.rvalues << value.value
		}
		.store_local {
			m.add(value.lvalue.place, .conditional)
			m.add(lvalue, .conditional)
			m.rvalues << value.value
		}
		.store_context {
			m.add(value.lvalue.place, .memoized)
			m.add(lvalue, .conditional)
			m.rvalues << value.value
		}
		.store_global {
			m.add(lvalue, .unmemoized)
			m.rvalues << value.value
		}
		.destructure {
			m.add(lvalue, .conditional)
			for item in each_pattern_item(value.lvalue.pattern) {
				if item.kind != .hole {
					m.add(item.place, if item.kind == .spread {
						MemoizationLevel.memoized
					} else {
						.conditional
					})
				}
			}
			m.rvalues << value.value
		}
		.computed_load, .property_load {
			m.add(lvalue, .conditional)
			m.rvalues << value.object
		}
		.computed_store {
			m.add(value.object, .conditional)
			m.add(lvalue, .conditional)
			m.rvalues << value.value
		}
		.tagged_template_expression, .call_expression, .method_call {
			callee := match value.kind {
				.tagged_template_expression { value.tag }
				.call_expression { value.callee }
				else { value.property }
			}
			m.add(lvalue, .memoized)
			if !a.is_no_alias(callee)! {
				m.rvalues << each_reactive_value_operand(value)
				m.add_mutated()!
			}
		}
		.reg_exp_literal, .object_method, .function_expression, .array_expression, .new_expression,
		.object_expression, .property_store {
			m.rvalues << each_reactive_value_operand(value)
			m.add_mutated()!
			m.add(lvalue, .memoized)
		}
		.unsupported_node {
			m.add(lvalue, .never)
		}
	}
	return m
}

fn (mut m MemoizationInputs) add_mutated() ! {
	for place in m.rvalues {
		if is_mutable_effect(place.effect, place.loc)! {
			m.add(place, .memoized)
		}
	}
}

fn (a &EscapeAnalysis) is_no_alias(callee &Place) !bool {
	signature := unsafe { a.env.get_function_signature(callee.identifier.type_)! }
	return !isnil(signature) && signature.no_alias
}

fn (mut a EscapeAnalysis) visit_value_for_memoization(id int, value &InstructionValue, lvalue &Place) ! {
	aliasing := a.inputs(value, lvalue)!
	for operand in aliasing.rvalues {
		a.visit_operand(id, operand, a.definition(operand))!
	}
	for item in aliasing.lvalues {
		lvalue_id := a.definition(item.place)
		mut node := a.identifiers[lvalue_id] or {
			new := &EscapeNode{}
			a.identifiers[lvalue_id] = new
			new
		}
		node.level = node.level.join(item.level)
		for operand in aliasing.rvalues {
			operand_id := a.definition(operand)
			if operand_id != lvalue_id {
				node.dependencies[operand_id] = true
			}
		}
		a.visit_operand(id, item.place, lvalue_id)!
	}
	if value.kind == .load_local && !isnil(lvalue) {
		a.definitions[lvalue.identifier.declaration_id] = value.place.identifier.declaration_id
	} else if value.kind in [.call_expression, .method_call] {
		callee := if value.kind == .call_expression { value.callee } else { value.property }
		if get_hook_kind(a.env, callee.identifier)! != .none_ && !a.is_no_alias(callee)! {
			for operand in value.args {
				a.escaping[operand.place.identifier.declaration_id] = true
			}
		}
	}
}

fn (mut a EscapeAnalysis) visit_instruction(instr &Instruction) ! {
	a.visit_value_for_memoization(instr.id, instr.value, instr.lvalue)!
}

fn (mut a EscapeAnalysis) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut a, id, value)!
}

fn (mut a EscapeAnalysis) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut a, stmt)!
	if stmt.terminal.kind == .return_ {
		id := stmt.terminal.value.identifier.declaration_id
		a.escaping[id] = true
		a.add_active_scopes(id, stmt.terminal.loc)!
	}
}

fn (mut a EscapeAnalysis) add_active_scopes(id int, loc SourceLocation) ! {
	mut node := a.identifiers[id] or {
		return invariant_error('Expected identifier to be initialized', '', loc)
	}
	for scope in a.active {
		node.scopes[scope] = true
	}
}

fn (mut a EscapeAnalysis) visit_scope(stmt &ReactiveStatement) ! {
	a.active << stmt.scope.id
	for identifier in stmt.scope.reassignments {
		a.add_active_scopes(identifier.declaration_id, identifier.loc)!
	}
	traverse_scope(mut a, stmt)!
	a.active.pop()
}

fn (mut a EscapeAnalysis) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut a, stmt)!
}

fn (mut a EscapeAnalysis) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut a, block)!
}

// NonEscapingScopes is PruneScopesTransform.
struct NonEscapingScopes {
	memoized map[int]bool
mut:
	pruned        map[int]bool
	reassignments map[int][]&Identifier
}

fn (mut v NonEscapingScopes) visit_block(mut block []&ReactiveStatement) ! {
	transform_statements(mut v, mut block)!
}

fn (mut v NonEscapingScopes) transform(mut stmt ReactiveStatement) !Transformed {
	if stmt.kind == .instruction {
		v.visit_instruction(stmt.instruction)
		return keep_statement
	}
	transform_inner(mut v, mut stmt)!
	if stmt.kind != .scope {
		return keep_statement
	}
	scope := stmt.scope
	if (scope.declarations.len == 0 && scope.reassignments.len == 0) || scope.has_early_return {
		return keep_statement
	}
	for _, decl in scope.declarations {
		if decl.identifier.declaration_id in v.memoized {
			return keep_statement
		}
	}
	if scope.reassignments.any(it.declaration_id in v.memoized) {
		return keep_statement
	}
	v.pruned[scope.id] = true
	return replace_statement(...stmt.instructions)
}

fn (mut v NonEscapingScopes) reassign(id int, identifier &Identifier) {
	mut known := v.reassignments[id] or { []&Identifier{} }
	known << identifier
	v.reassignments[id] = known
}

fn (mut v NonEscapingScopes) visit_instruction(instr &Instruction) {
	mut value := unsafe { instr.value }
	if value.kind == .store_local && value.lvalue.kind == .reassign {
		v.reassign(value.lvalue.place.identifier.declaration_id, value.value.identifier)
	} else if value.kind == .load_local && !isnil(value.place.identifier.scope)
		&& !isnil(instr.lvalue) && isnil(instr.lvalue.identifier.scope) {
		v.reassign(instr.lvalue.identifier.declaration_id, value.place.identifier)
	} else if value.kind == .finish_memoize {
		mut decls := [value.decl.identifier]
		if isnil(value.decl.identifier.scope) {
			if known := v.reassignments[value.decl.identifier.declaration_id] {
				decls = known.clone()
			}
		}
		if decls.all(isnil(it.scope) || it.scope.id in v.pruned) {
			value.pruned = true
		}
	}
}
