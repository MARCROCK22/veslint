module react_compiler

// Port of ValidatePreservedManualMemoization.ts: the values the source memoizes by hand have to be
// memoized, with the same dependencies, by the compiler too.

const not_preserved = 'React Compiler has skipped optimizing this component because the existing manual memoization could not be preserved. '

// DependencyDifference: when a dependency is like none in the source, the greatest one is reported.
enum DependencyDifference {
	ok
	root
	path
	subpath
	ref_access
}

fn (d DependencyDifference) text() string {
	return match d {
		.ok { 'Dependencies equal' }
		.root, .path { 'Inferred different dependency than source' }
		.ref_access { 'Differences in ref.current access' }
		.subpath { 'Inferred less specific property than source' }
	}
}

@[heap]
struct ManualMemoState {
	loc            SourceLocation
	has_deps       bool
	deps           []&ManualMemoDependency
	manual_memo_id int
mut:
	decls         map[int]bool          // DeclarationIds
	reassignments map[int][]&Identifier // by DeclarationId, each a Set
}

struct PreservedMemoization {
	ReactiveVisitorBase
mut:
	env         &Environment
	state       &ManualMemoState = unsafe { nil }
	scopes      map[int]bool
	pruned      map[int]bool
	temporaries map[int]&ManualMemoDependency
}

fn validate_preserved_manual_memoization(func &ReactiveFunction) ! {
	mut v := PreservedMemoization{
		env: func.env
	}
	visit_reactive_function(func, mut v)!
}

fn compare_deps(inferred &ManualMemoDependency, source &ManualMemoDependency) DependencyDifference {
	if inferred.root.is_global != source.root.is_global {
		return .root
	}
	same_root := if inferred.root.is_global {
		inferred.root.identifier_name == source.root.identifier_name
	} else {
		inferred.root.value.identifier.id == source.root.value.identifier.id
	}
	if !same_root {
		return .root
	}
	for i in 0 .. int_min(inferred.path.len, source.path.len) {
		if inferred.path[i].property != source.path[i].property
			|| inferred.path[i].optional != source.path[i].optional {
			return .path
		}
	}
	reads_ref := inferred.path.any(it.property.is_str('current'))
	if source.path.len == inferred.path.len
		|| (inferred.path.len >= source.path.len && !reads_ref) {
		return .ok
	}
	if reads_ref || source.path.any(it.property.is_str('current')) {
		return .ref_access
	}
	return .subpath
}

fn (mut v PreservedMemoization) not_preserved_error(description string, loc SourceLocation, message string) ! {
	v.env.record_error(new_diagnostic(
		category:    .preserve_manual_memo
		reason:      'Existing memoization could not be preserved'
		description: description
	).with(loc, message))!
}

fn (mut v PreservedMemoization) validate_inferred_dep(dep &ReactiveScopeDependency) ! {
	named := dep.identifier.name.kind == .named
	mut normalized := &ManualMemoDependency{
		root: ManualMemoRoot{
			value: &Place{
				identifier: dep.identifier
				effect:     .read
			}
		}
		path: dep.path
	}
	if known := v.temporaries[dep.identifier.id] {
		mut path := known.path.clone()
		path << dep.path
		normalized = &ManualMemoDependency{
			root: known.root
			path: path
			loc:  known.loc
		}
	} else if !named {
		return invariant_error('ValidatePreservedManualMemoization: expected scope dependency to be named',
			'', generated_source)
	}
	if !normalized.root.is_global
		&& normalized.root.value.identifier.declaration_id in v.state.decls {
		return
	}
	mut difference := DependencyDifference.ok
	for source in v.state.deps {
		result := compare_deps(normalized, source)
		if result == .ok {
			return
		}
		if int(result) > int(difference) {
			difference = result
		}
	}
	mut description := not_preserved +
		'The inferred dependencies did not match the manually specified dependencies, which could cause the value to change more or less frequently than expected.'
	if named {
		for source in v.state.deps {
			if !source.root.is_global && source.root.value.identifier.name.kind != .named {
				return invariant_error('DepsValidation: expected named local variable in depslist',
					'', source.root.value.loc)
			}
		}
		inferred := dep.identifier.name.value + print_path(dep.path)
		sources := v.state.deps.map(print_manual_memo_dependency(it, true)).join(', ')
		description += ' The inferred dependency was `${inferred}`, but the source dependencies were [${sources}]. '
		description += if difference == .ok {
			'Inferred dependency not present in source'
		} else {
			difference.text()
		}
	}
	v.not_preserved_error(description, v.state.loc, 'Could not preserve existing manual memoization')!
}

fn (mut v PreservedMemoization) record_deps_in_value(value &InstructionValue) ! {
	match value.kind {
		.sequence_expression {
			for instr in value.instructions {
				v.visit_instruction(instr)!
			}
			v.record_deps_in_value(value.inner_value)!
		}
		.optional_expression {
			v.record_deps_in_value(value.inner_value)!
		}
		.conditional_expression {
			v.record_deps_in_value(value.test_value)!
			v.record_deps_in_value(value.consequent_value)!
			v.record_deps_in_value(value.alternate_value)!
		}
		.logical_expression {
			v.record_deps_in_value(value.left_value)!
			v.record_deps_in_value(value.right_value)!
		}
		else {
			unsafe { collect_maybe_memo_dependencies(value, mut v.temporaries, false) }
			if value.kind !in [.store_local, .store_context, .destructure] {
				return
			}
			for target in each_instruction_value_lvalue(value) {
				if !isnil(v.state) {
					v.state.decls[target.identifier.declaration_id] = true
				}
				if target.identifier.name.kind == .named {
					v.temporaries[target.identifier.id] = &ManualMemoDependency{
						root: ManualMemoRoot{
							value: target
						}
						loc:  target.loc
					}
				}
			}
		}
	}
}

fn (mut v PreservedMemoization) record_temporaries(instr &Instruction) ! {
	lvalue := instr.lvalue
	if isnil(lvalue) {
		v.record_deps_in_value(instr.value)!
		return
	}
	if lvalue.identifier.id in v.temporaries {
		return
	}
	if lvalue.identifier.name.kind == .named && !isnil(v.state) {
		v.state.decls[lvalue.identifier.declaration_id] = true
	}
	v.record_deps_in_value(instr.value)!
	v.temporaries[lvalue.identifier.id] = &ManualMemoDependency{
		root: ManualMemoRoot{
			value: lvalue.clone()
		}
		loc:  lvalue.loc
	}
}

fn (mut s ManualMemoState) reassign(id int, identifier &Identifier) {
	mut known := s.reassignments[id] or { []&Identifier{} }
	for item in known {
		if voidptr(item) == voidptr(identifier) {
			return
		}
	}
	known << identifier
	s.reassignments[id] = known
}

fn (mut v PreservedMemoization) visit_instruction(instr &Instruction) ! {
	v.record_temporaries(instr)!
	value := instr.value
	match value.kind {
		.store_local {
			if value.lvalue.kind == .reassign && !isnil(v.state) {
				v.state.reassign(value.lvalue.place.identifier.declaration_id, value.value.identifier)
			}
		}
		.load_local {
			if !isnil(value.place.identifier.scope) && !isnil(instr.lvalue)
				&& isnil(instr.lvalue.identifier.scope) && !isnil(v.state) {
				v.state.reassign(instr.lvalue.identifier.declaration_id, value.place.identifier)
			}
		}
		.start_memoize {
			v.start(instr)!
		}
		.finish_memoize {
			v.finish(value)!
		}
		else {}
	}
}

fn (mut v PreservedMemoization) start(instr &Instruction) ! {
	value := instr.value
	if !isnil(v.state) {
		return invariant_error('Unexpected nested StartMemoize instructions', 'Bad manual memoization ids: ${v.state.manual_memo_id}, ${value.manual_memo_id}',
			value.loc)
	}
	if value.has_invalid_deps {
		return
	}
	v.state = &ManualMemoState{
		loc:            instr.loc
		has_deps:       value.has_deps
		deps:           value.deps
		manual_memo_id: value.manual_memo_id
	}
	for place in each_instruction_value_operand(value) {
		scope := place.identifier.scope
		if !isnil(scope) && scope.id !in v.scopes && scope.id !in v.pruned {
			v.not_preserved_error(not_preserved +
				'This dependency may be mutated later, which could cause the value to change unexpectedly',
				place.loc, 'This dependency may be modified later')!
		}
	}
}

fn (mut v PreservedMemoization) finish(value &InstructionValue) ! {
	if isnil(v.state) {
		return
	}
	state := v.state
	if state.manual_memo_id != value.manual_memo_id {
		return invariant_error('Unexpected mismatch between StartMemoize and FinishMemoize',
			'Encountered StartMemoize id=${state.manual_memo_id} followed by FinishMemoize id=${value.manual_memo_id}',
			value.loc)
	}
	v.state = unsafe { nil }
	if value.pruned {
		return
	}
	for place in each_instruction_value_operand(value) {
		mut decls := [place.identifier]
		if isnil(place.identifier.scope) {
			if known := state.reassignments[place.identifier.declaration_id] {
				decls = known.clone()
			}
		}
		for identifier in decls {
			if !isnil(identifier.scope) && identifier.scope.id !in v.scopes {
				v.not_preserved_error(not_preserved +
					'This value was memoized in source but not in compilation output', place.loc,
					'Could not preserve existing memoization')!
			}
		}
	}
}

fn (mut v PreservedMemoization) visit_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
	if !isnil(v.state) && v.state.has_deps {
		for dep in stmt.scope.dependencies {
			v.validate_inferred_dep(dep)!
		}
	}
	v.scopes[stmt.scope.id] = true
	for id, _ in stmt.scope.merged {
		v.scopes[id] = true
	}
}

fn (mut v PreservedMemoization) visit_pruned_scope(stmt &ReactiveStatement) ! {
	traverse_scope(mut v, stmt)!
	v.pruned[stmt.scope.id] = true
}

fn (mut v PreservedMemoization) visit_value(id int, value &InstructionValue) ! {
	traverse_value(mut v, id, value)!
}

fn (mut v PreservedMemoization) visit_terminal(stmt &ReactiveStatement) ! {
	traverse_terminal(mut v, stmt)!
}

fn (mut v PreservedMemoization) visit_block(block []&ReactiveStatement) ! {
	traverse_block(mut v, block)!
}
