module react_compiler

// Port of PropagateScopeDependenciesHIR.ts: what every scope reads from outside (its dependencies) and
// what is used after it (its declarations and reassignments).

fn propagate_scope_dependencies_hir(func &HIRFunction) ! {
	used_outside := find_temporaries_used_outside_declaring_scope(func)!
	mut temporaries := map[int]&ReactiveScopeDependency{}
	collect_temporaries_sidemap(func, used_outside, mut temporaries, no_id)
	chains := collect_optional_chain_sidemap(func)!
	block_paths := collect_hoistable_property_loads(func, temporaries, chains.hoistable)!
	mut hoistables := map[int]&BlockPaths{}
	for _, block in func.body.blocks {
		if block.terminal.kind == .scope {
			if paths := block_paths[block.terminal.block] {
				hoistables[block.terminal.scope.id] = paths
			}
		}
	}
	for id, dep in chains.temporaries {
		temporaries[id] = dep
	}
	mut c := DependencyCollector{
		used_outside: used_outside
		temporaries:  temporaries
		processed:    chains.processed
	}
	for param in func.params {
		c.declare(param.place.identifier, 0, unsafe { nil })
	}
	c.visit(func)!
	for item in c.deps {
		if item.deps.len == 0 {
			continue
		}
		mut scope := unsafe { item.scope }
		paths := hoistables[scope.id] or {
			return invariant_error('[PropagateScopeDependencies] Scope not found in tracked blocks',
				'', generated_source)
		}
		mut tree := new_dependency_tree(paths.assumed_non_null)!
		for dep in item.deps {
			tree.add(dep)!
		}
		for candidate in tree.minimal() {
			mut exists := false
			for dep in scope.dependencies {
				if dep.identifier.declaration_id == candidate.identifier.declaration_id
					&& are_equal_paths(dep.path, candidate.path) {
					exists = true
					break
				}
			}
			if !exists {
				scope.dependencies << candidate
			}
		}
	}
}

// find_temporaries_used_outside_declaring_scope are the (declaration ids of the) loads whose value is
// used after the scope they are in.
fn find_temporaries_used_outside_declaring_scope(func &HIRFunction) !map[int]bool {
	mut declarations := map[int]int{}
	mut pruned := map[int]bool{}
	mut traversal := ScopeBlockTraversal{}
	mut used_outside := map[int]bool{}
	for id, block in func.body.blocks {
		traversal.record_scopes(block)!
		if info := traversal.block_infos[id] {
			if info.begin && info.pruned {
				pruned[info.scope.id] = true
			}
		}
		for instr in block.instructions {
			for place in each_instruction_operand(instr) {
				note_use_outside(place, declarations, &traversal, pruned, mut used_outside)
			}
			scope := traversal.current_scope()
			if scope != no_id && scope !in pruned
				&& instr.value.kind in [.load_local, .load_context, .property_load] {
				declarations[instr.lvalue.identifier.declaration_id] = scope
			}
		}
		for place in each_terminal_operand(block.terminal) {
			note_use_outside(place, declarations, &traversal, pruned, mut used_outside)
		}
	}
	return used_outside
}

fn note_use_outside(place &Place, declarations map[int]int, traversal &ScopeBlockTraversal, pruned map[int]bool, mut used_outside map[int]bool) {
	id := place.identifier.declaration_id
	scope := declarations[id] or { return }
	if !traversal.is_scope_active(scope) && scope !in pruned {
		used_outside[id] = true
	}
}

// collect_temporaries_sidemap has what the temporaries that are a load of a variable or of a property stand
// for. `outer_instr` is the instruction of the outermost nested function, or no_id out of one.
fn collect_temporaries_sidemap(func &HIRFunction, used_outside map[int]bool, mut temporaries map[int]&ReactiveScopeDependency, outer_instr int) {
	nested := outer_instr != no_id
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			id := if nested { outer_instr } else { instr.id }
			lvalue := instr.lvalue.identifier
			used := lvalue.declaration_id in used_outside
			if value.kind == .property_load && !used {
				if !nested || value.object.identifier.id in temporaries {
					temporaries[lvalue.id] = property_dependency(value.object, value.property_name,
						value.loc, temporaries)
				}
			} else if (value.kind == .load_local || is_load_context_after_scope(value, id))
				&& lvalue.name.is_null() && !value.place.identifier.name.is_null() && !used {
				if !nested || has_context(func, value.place.identifier.id) {
					temporaries[lvalue.id] = &ReactiveScopeDependency{
						identifier: value.place.identifier
						reactive:   value.place.reactive
						loc:        value.loc
					}
				}
			} else if value.kind in [.function_expression, .object_method] {
				collect_temporaries_sidemap(value.lowered_func, used_outside, mut temporaries,
					id)
			}
		}
	}
}

fn has_context(func &HIRFunction, id int) bool {
	for place in func.context {
		if place.identifier.id == id {
			return true
		}
	}
	return false
}

// is_load_context_after_scope is isLoadContextMutable: the variable does not change any more.
fn is_load_context_after_scope(value &InstructionValue, id int) bool {
	return value.kind == .load_context && !isnil(value.place.identifier.scope)
		&& id >= value.place.identifier.scope.range.end
}

// property_dependency is getProperty, always of a property that is not optional.
fn property_dependency(object &Place, property PropertyLiteral, loc SourceLocation, temporaries map[int]&ReactiveScopeDependency) &ReactiveScopeDependency {
	entry := DependencyPathEntry{
		property: property
		loc:      loc
	}
	if resolved := temporaries[object.identifier.id] {
		mut path := resolved.path.clone()
		path << entry
		return &ReactiveScopeDependency{
			identifier: resolved.identifier
			reactive:   resolved.reactive
			path:       path
			loc:        loc
		}
	}
	return &ReactiveScopeDependency{
		identifier: object.identifier
		reactive:   object.reactive
		path:       [entry]
		loc:        loc
	}
}

// ScopeStack are the scopes that are open, from the innermost one. nil is the empty stack.
@[heap]
struct ScopeStack {
	scope &ReactiveScope
	outer &ScopeStack = unsafe { nil }
}

fn (s &ScopeStack) contains(scope &ReactiveScope) bool {
	for at := unsafe { s }; !isnil(at); at = at.outer {
		if voidptr(at.scope) == voidptr(scope) {
			return true
		}
	}
	return false
}

// DeclaredAt is the instruction that declares an identifier and the scopes it is in.
struct DeclaredAt {
	id    int
	scope &ScopeStack = unsafe { nil }
}

struct ScopeDependencies {
	scope &ReactiveScope
	deps  []&ReactiveScopeDependency
}

// DependencyCollector is DependencyCollectionContext and the functions that use it.
struct DependencyCollector {
	used_outside map[int]bool
	temporaries  map[int]&ReactiveScopeDependency
	processed    map[voidptr]bool
mut:
	declarations  map[int]DeclaredAt     // by DeclarationId
	reassignments map[voidptr]DeclaredAt // by Identifier
	scopes        &ScopeStack = unsafe { nil }
	// open are the dependencies of each scope of `scopes`, the innermost last.
	open      [][]&ReactiveScopeDependency
	deps      []ScopeDependencies
	nested    int // how many functions the visit is inside of
	traversal ScopeBlockTraversal
}

fn (mut c DependencyCollector) enter_scope(scope &ReactiveScope) {
	c.open << []&ReactiveScopeDependency{}
	c.scopes = &ScopeStack{
		scope: unsafe { scope }
		outer: c.scopes
	}
}

fn (mut c DependencyCollector) exit_scope(scope &ReactiveScope, pruned bool) ! {
	if c.open.len == 0 {
		return invariant_error('[PropagateScopeDeps]: Unexpected scope mismatch', '', scope.loc)
	}
	deps := c.open.pop()
	c.scopes = c.scopes.outer
	for dep in deps {
		if c.is_valid(dep) && c.open.len > 0 {
			c.open[c.open.len - 1] << dep
		}
	}
	if !pruned {
		c.deps << ScopeDependencies{
			scope: unsafe { scope }
			deps:  deps
		}
	}
}

fn (mut c DependencyCollector) declare(identifier &Identifier, id int, scope &ScopeStack) {
	if c.nested > 0 {
		return
	}
	decl := DeclaredAt{
		id:    id
		scope: unsafe { scope }
	}
	if identifier.declaration_id !in c.declarations {
		c.declarations[identifier.declaration_id] = decl
	}
	c.reassignments[voidptr(identifier)] = decl
}

// is_valid is checkValidDependency: the value is from before the scope that is open.
fn (c &DependencyCollector) is_valid(dep &ReactiveScopeDependency) bool {
	if isnil(c.scopes) || is_ref_value_type(dep.identifier) || is_object_method_type(dep.identifier) {
		return false
	}
	declared := c.reassignments[voidptr(dep.identifier)] or {
		c.declarations[dep.identifier.declaration_id] or { return false }
	}
	return declared.id < c.scopes.scope.range.start
}

fn (mut c DependencyCollector) visit_operand(place &Place) {
	if dep := c.temporaries[place.identifier.id] {
		c.visit_dependency(dep)
		return
	}
	c.visit_dependency(&ReactiveScopeDependency{
		identifier: place.identifier
		reactive:   place.reactive
		loc:        place.loc
	})
}

fn (mut c DependencyCollector) visit_dependency(given &ReactiveScopeDependency) {
	mut dep := unsafe { given }
	id := dep.identifier.declaration_id
	// A value that is used after the scope that declares it is an output of the scope.
	if declared := c.declarations[id] {
		for at := unsafe { declared.scope }; !isnil(at); at = at.outer {
			if c.scopes.contains(at.scope) || declares(at.scope, id) {
				continue
			}
			mut scope := unsafe { at.scope }
			scope.declarations[dep.identifier.id] = ReactiveScopeDeclaration{
				identifier: dep.identifier
				scope:      declared.scope.scope
			}
		}
	}
	// `ref.current` is not a dependency: the ref is.
	if is_use_ref_type(dep.identifier) && dep.path.len > 0 && dep.path[0].property.is_str('current') {
		dep = &ReactiveScopeDependency{
			identifier: dep.identifier
			reactive:   dep.reactive
			loc:        dep.loc
		}
	}
	if c.is_valid(dep) {
		c.open[c.open.len - 1] << dep
	}
}

fn declares(scope &ReactiveScope, declaration_id int) bool {
	for _, decl in scope.declarations {
		if decl.identifier.declaration_id == declaration_id {
			return true
		}
	}
	return false
}

fn (mut c DependencyCollector) visit_reassignment(place &Place) {
	if isnil(c.scopes) {
		return
	}
	mut scope := c.scopes.scope
	for identifier in scope.reassignments {
		if identifier.declaration_id == place.identifier.declaration_id {
			return
		}
	}
	if c.is_valid(&ReactiveScopeDependency{
		identifier: place.identifier
		reactive:   place.reactive
		loc:        place.loc
	}) {
		scope.reassignments << place.identifier
	}
}

fn (mut c DependencyCollector) visit_instruction(instr &Instruction) {
	value := instr.value
	c.declare(instr.lvalue.identifier, instr.id, c.scopes)
	// What a later use of a temporary stands for is visited there.
	if voidptr(instr) in c.processed || instr.lvalue.identifier.id in c.temporaries {
		return
	}
	match value.kind {
		.property_load {
			c.visit_dependency(property_dependency(value.object, value.property_name, value.loc,
				c.temporaries))
		}
		.store_local {
			c.visit_operand(value.value)
			if value.lvalue.kind == .reassign {
				c.visit_reassignment(value.lvalue.place)
			}
			c.declare(value.lvalue.place.identifier, instr.id, c.scopes)
		}
		.declare_local, .declare_context {
			if convert_hoisted_lvalue_kind(value.lvalue.kind) == none {
				c.declare(value.lvalue.place.identifier, instr.id, c.scopes)
			}
		}
		.destructure {
			c.visit_operand(value.value)
			for place in each_pattern_operand(value.lvalue.pattern) {
				if value.lvalue.kind == .reassign {
					c.visit_reassignment(place)
				}
				c.declare(place.identifier, instr.id, c.scopes)
			}
		}
		.store_context {
			identifier := value.lvalue.place.identifier
			if identifier.declaration_id !in c.declarations || value.lvalue.kind != .reassign {
				c.declare(identifier, instr.id, c.scopes)
			}
			for operand in each_instruction_value_operand(value) {
				c.visit_operand(operand)
			}
		}
		else {
			for operand in each_instruction_value_operand(value) {
				c.visit_operand(operand)
			}
		}
	}
}

fn (mut c DependencyCollector) visit(func &HIRFunction) ! {
	for id, block in func.body.blocks {
		c.traversal.record_scopes(block)!
		if info := c.traversal.block_infos[id] {
			if info.begin {
				c.enter_scope(info.scope)
			} else {
				c.exit_scope(info.scope, info.pruned)!
			}
		}
		for phi in block.phis {
			for _, operand in phi.operands {
				if dep := c.temporaries[operand.identifier.id] {
					c.visit_dependency(dep)
				}
			}
		}
		for instr in block.instructions {
			if instr.value.kind in [.function_expression, .object_method] {
				c.declare(instr.lvalue.identifier, instr.id, c.scopes)
				c.nested++
				c.visit(instr.value.lowered_func)!
				c.nested--
			} else {
				c.visit_instruction(instr)
			}
		}
		if voidptr(block.terminal) !in c.processed {
			for place in each_terminal_operand(block.terminal) {
				c.visit_operand(place)
			}
		}
	}
}
