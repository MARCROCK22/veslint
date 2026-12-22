module react_compiler

// Port of DropManualMemoization.ts: the calls of useMemo and useCallback become the call of their
// function or the function itself, between a StartMemoize and a FinishMemoize that remember the
// dependencies that were written.

struct ManualMemoCallee {
	kind       HookKind // use_memo, use_callback
	load_instr &Instruction
}

struct MaybeDepsList {
	loc  SourceLocation
	deps []&Place
}

struct MemoSidemap {
mut:
	functions        map[int]bool
	manual_memos     map[int]ManualMemoCallee
	react            map[int]bool
	maybe_deps_lists map[int]MaybeDepsList
	maybe_deps       map[int]&ManualMemoDependency
	optionals        map[int]bool
}

// collect_maybe_memo_dependencies gives the dependency a value stands for (`x`, `x.y`), or nil.
@[unsafe]
pub fn collect_maybe_memo_dependencies(value &InstructionValue, mut maybe_deps map[int]&ManualMemoDependency, optional bool) &ManualMemoDependency {
	match value.kind {
		.load_global {
			return &ManualMemoDependency{
				root: ManualMemoRoot{
					is_global:       true
					identifier_name: value.binding.name
				}
				loc:  value.loc
			}
		}
		.property_load {
			if object := maybe_deps[value.object.identifier.id] {
				mut path := object.path.clone()
				path << DependencyPathEntry{
					property: value.property_name
					optional: optional
					loc:      value.loc
				}
				return &ManualMemoDependency{
					root: object.root
					path: path
					loc:  value.loc
				}
			}
		}
		.load_local, .load_context {
			if source := maybe_deps[value.place.identifier.id] {
				return source
			}
			if value.place.identifier.name.kind == .named {
				return &ManualMemoDependency{
					root: ManualMemoRoot{
						value: value.place.clone()
					}
					loc:  value.place.loc
				}
			}
		}
		.store_local {
			lvalue := value.lvalue.place.identifier
			if aliased := maybe_deps[value.value.identifier.id] {
				if lvalue.name.kind != .named {
					maybe_deps[lvalue.id] = aliased
					return aliased
				}
			}
		}
		else {}
	}
	return unsafe { nil }
}

fn (mut s MemoSidemap) collect_temporaries(instr &Instruction, mut env Environment) ! {
	value := instr.value
	lvalue := instr.lvalue.identifier.id
	match value.kind {
		.function_expression {
			s.functions[lvalue] = true
		}
		.load_global {
			global := env.get_global_declaration(value.binding, value.loc)!
			hook_kind := if isnil(global) {
				HookKind.none_
			} else {
				get_hook_kind_for_type(env, global)!
			}
			if hook_kind in [.use_memo, .use_callback] {
				s.manual_memos[lvalue] = ManualMemoCallee{hook_kind, instr}
			} else if value.binding.name == 'React' {
				s.react[lvalue] = true
			}
		}
		.property_load {
			if value.object.identifier.id in s.react {
				if value.property_name.is_str('useMemo') {
					s.manual_memos[lvalue] = ManualMemoCallee{.use_memo, instr}
				} else if value.property_name.is_str('useCallback') {
					s.manual_memos[lvalue] = ManualMemoCallee{.use_callback, instr}
				}
			}
		}
		.array_expression {
			if value.elements.all(it.kind == .place) {
				s.maybe_deps_lists[lvalue] = MaybeDepsList{
					loc:  value.loc
					deps: value.elements.map(it.place)
				}
			}
		}
		else {}
	}
	dep := unsafe { collect_maybe_memo_dependencies(value, mut s.maybe_deps, lvalue in s.optionals) }
	if !isnil(dep) {
		s.maybe_deps[lvalue] = dep
	}
}

@[heap]
struct MemoArgs {
	func_place &Place
	has_deps   bool
	deps       []&ManualMemoDependency
	deps_loc   SourceLocation
}

// extract_args has the function and the dependencies of a call, or nil when it reported an error.
@[unsafe]
fn (s &MemoSidemap) extract_args(instr &Instruction, hook HookKind, mut env Environment) !&MemoArgs {
	args := instr.value.args
	kind := hook.text()
	if args.len == 0 || args[0].kind != .place {
		is_callback := hook == .use_callback
		env.record_error(new_diagnostic(
			category:    .use_memo
			reason:      'Expected a callback function to be passed to ${kind}'
			description: if is_callback {
				'The first argument to useCallback() must be a function to cache'
			} else {
				'The first argument to useMemo() must be a function that calculates a result to cache'
			}
		).with(instr.value.loc, if is_callback {
			'Expected a callback function'
		} else {
			'Expected a memoization function'
		}))!
		return unsafe { nil }
	}
	func_place := args[0].place
	if args.len < 2 {
		return &MemoArgs{
			func_place: func_place
		}
	}
	list := if args[1].kind == .place {
		s.maybe_deps_lists[args[1].place.identifier.id] or { MaybeDepsList{} }
	} else {
		MaybeDepsList{}
	}
	if list.loc.is_generated() {
		text := 'Expected the dependency list for ${kind} to be an array literal'
		env.record_error(new_diagnostic(
			category:    .use_memo
			reason:      text
			description: text
		).with(if args[1].kind == .place { args[1].place.loc } else { instr.loc }, text))!
		return unsafe { nil }
	}
	mut deps := []&ManualMemoDependency{}
	for dep in list.deps {
		maybe_dep := s.maybe_deps[dep.identifier.id] or {
			text := 'Expected the dependency list to be an array of simple expressions (e.g. `x`, `x.y.z`, `x?.y?.z`)'
			env.record_error(new_diagnostic(
				category:    .use_memo
				reason:      text
				description: text
			).with(dep.loc, text))!
			continue
		}
		deps << maybe_dep
	}
	return &MemoArgs{
		func_place: func_place
		has_deps:   true
		deps:       deps
		deps_loc:   list.loc
	}
}

fn drop_manual_memoization(mut func HIRFunction) ! {
	mut env := func.env
	config := env.config
	is_validation_enabled := config.validate_preserve_existing_memoization_guarantees
		|| config.validate_no_set_state_in_render
		|| config.enable_preserve_existing_memoization_guarantees
	mut s := MemoSidemap{
		optionals: find_optional_places(func)!
	}
	mut next_id := 0
	mut inserts := map[int]&Instruction{}
	for _, block in func.body.blocks {
		for item in block.instructions {
			mut instr := unsafe { item }
			value := instr.value
			if value.kind !in [.call_expression, .method_call] {
				s.collect_temporaries(instr, mut env)!
				continue
			}
			callee := if value.kind == .call_expression { value.callee } else { value.property }
			memo := s.manual_memos[callee.identifier.id] or { continue }
			details := unsafe { s.extract_args(instr, memo.kind, mut env)! }
			if isnil(details) {
				continue
			}
			place := details.func_place
			instr.value = if memo.kind == .use_memo {
				&InstructionValue{
					kind:   .call_expression
					callee: place
					loc:    value.loc
				}
			} else {
				load_local_value(&Place{
					identifier: place.identifier
					loc:        value.loc
				}, value.loc)
			}
			if !is_validation_enabled {
				continue
			}
			if place.identifier.id !in s.functions {
				text := 'Expected the first argument to be an inline function expression'
				env.record_error(new_diagnostic(
					category:    .use_memo
					reason:      text
					description: text
				).with(place.loc, text))!
				continue
			}
			decl := if memo.kind == .use_memo {
				instr.lvalue.clone()
			} else {
				&Place{
					identifier: place.identifier
					loc:        place.loc
				}
			}
			start := &Instruction{
				lvalue: create_temporary_place(mut env, place.loc)
				value:  &InstructionValue{
					kind:           .start_memoize
					manual_memo_id: next_id
					deps:           details.deps
					has_deps:       details.has_deps
					deps_loc:       details.deps_loc
					loc:            place.loc
				}
				loc:    place.loc
			}
			finish := &Instruction{
				lvalue: create_temporary_place(mut env, place.loc)
				value:  &InstructionValue{
					kind:           .finish_memoize
					manual_memo_id: next_id
					decl:           decl
					loc:            place.loc
				}
				loc:    place.loc
			}
			next_id++
			inserts[memo.load_instr.id] = start
			inserts[instr.id] = finish
		}
	}
	if inserts.len == 0 {
		return
	}
	mut changed := false
	for _, mut block in func.body.blocks {
		mut next := []&Instruction{cap: block.instructions.len}
		for instr in block.instructions {
			next << instr
			if insert := inserts[instr.id] {
				next << insert
			}
		}
		if next.len != block.instructions.len {
			block.instructions = next
			changed = true
		}
	}
	if changed {
		mark_instruction_ids(mut func.body)!
	}
}

// find_optional_places has the places that are the value of an optional access (`a?.b`).
fn find_optional_places(func &HIRFunction) !map[int]bool {
	mut optionals := map[int]bool{}
	for _, block in func.body.blocks {
		if block.terminal.kind != .optional || !block.terminal.optional {
			continue
		}
		optional := block.terminal
		mut test_block := func.body.block(optional.test_block)
		for {
			terminal := test_block.terminal
			match terminal.kind {
				.branch {
					if terminal.fallthrough == optional.fallthrough {
						consequent := func.body.block(terminal.consequent)
						if consequent.instructions.len > 0 {
							last := consequent.instructions.last()
							if last.value.kind == .store_local {
								optionals[last.value.value.identifier.id] = true
							}
						}
						break
					}
					test_block = func.body.block(terminal.fallthrough)
				}
				.optional, .logical, .sequence, .ternary {
					test_block = func.body.block(terminal.fallthrough)
				}
				.maybe_throw {
					test_block = func.body.block(terminal.continuation)
				}
				else {
					return invariant_error_message('Unexpected terminal in optional', '',
						'Unexpected ${terminal.kind.text()} in optional',
						terminal.loc)
				}
			}
		}
	}
	return optionals
}
