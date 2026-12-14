module react_compiler

// Port of InferMutationAliasingRanges.ts: a graph of the values, with what each one is an alias of and what
// it captures, in the order of the instructions. Every mutation goes through the graph as it is at its
// time, and makes longer the range of what it reaches. The result is what a call of the function does
// to its parameters, its context variables and its result.

enum MutationKind {
	none_
	conditional
	definite
}

enum AliasingEdgeKind {
	capture
	alias
	maybe_alias
}

struct AliasingEdge {
	index int
	node  int
	kind  AliasingEdgeKind
}

// AliasingSources is a Map<Identifier, number>: where a value comes from, and since when.
struct AliasingSources {
mut:
	nodes []int
	when  []int
	known map[int]bool // only when there are many
}

fn (mut s AliasingSources) add(node int, index int) {
	if s.nodes.len < 24 {
		if node in s.nodes {
			return
		}
	} else {
		if s.known.len == 0 {
			for n in s.nodes {
				s.known[n] = true
			}
		}
		if node in s.known {
			return
		}
		s.known[node] = true
	}
	s.nodes << node
	s.when << index
}

@[heap]
struct AliasingNode {
mut:
	id              &Identifier
	created_from    AliasingSources
	captures        AliasingSources
	aliases         AliasingSources
	maybe_aliases   AliasingSources
	edges           []AliasingEdge
	transitive      MutationKind
	transitive_loc  SourceLocation
	local           MutationKind
	local_loc       SourceLocation
	last_mutated    int
	assigns_current bool // the reason of the mutation
	is_phi          bool
	function        &HIRFunction = unsafe { nil }
	// seen and seen_kind are the `seen` map of the last walk that came here.
	seen      int
	seen_kind MutationKind
}

struct MutationStep {
	node       int
	transitive bool
	forwards   bool
	kind       MutationKind
}

struct AliasingState {
mut:
	index map[voidptr]int // by Identifier
	nodes []&AliasingNode
	walk  int
	queue []MutationStep
}

fn (s &AliasingState) find(place &Place) int {
	return s.index[voidptr(place.identifier)] or { -1 }
}

fn (mut s AliasingState) create(place &Place, is_phi bool, function &HIRFunction) {
	node := &AliasingNode{
		id:       place.identifier
		is_phi:   is_phi
		function: unsafe { function }
	}
	at := s.find(place)
	if at >= 0 {
		s.nodes[at] = node
		return
	}
	s.index[voidptr(place.identifier)] = s.nodes.len
	s.nodes << node
}

fn (mut s AliasingState) create_object(place &Place) {
	s.create(place, false, unsafe { nil })
}

fn (mut s AliasingState) create_from(index int, from &Place, into &Place) {
	s.create_object(into)
	from_at, into_at := s.find(from), s.find(into)
	if from_at < 0 {
		return
	}
	mut node := s.nodes[from_at]
	node.edges << AliasingEdge{index, into_at, .alias}
	mut target := s.nodes[into_at]
	target.created_from.add(from_at, index)
}

fn (mut s AliasingState) connect(kind AliasingEdgeKind, index int, from &Place, into &Place) {
	from_at, into_at := s.find(from), s.find(into)
	if from_at < 0 || into_at < 0 {
		return
	}
	mut node := s.nodes[from_at]
	node.edges << AliasingEdge{index, into_at, kind}
	mut target := s.nodes[into_at]
	match kind {
		.capture { target.captures.add(from_at, index) }
		.alias { target.aliases.add(from_at, index) }
		.maybe_alias { target.maybe_aliases.add(from_at, index) }
	}
}

// append_function_errors records the errors of a function that is called during the render; `env` is nil
// when the errors are not recorded.
fn append_function_errors(env &Environment, func &HIRFunction) ! {
	if isnil(env) {
		return
	}
	mut e := unsafe { env }
	for effect in func.aliasing_effects {
		if effect.kind in [.impure, .mutate_frozen, .mutate_global] {
			e.record_error(effect.error)!
		}
	}
}

fn (mut s AliasingState) render(index int, start &Identifier, env &Environment) ! {
	s.walk++
	mut queue := [s.index[voidptr(start)] or { return }]
	for queue.len > 0 {
		mut node := s.nodes[queue.pop()]
		if node.seen == s.walk {
			continue
		}
		node.seen = s.walk
		if node.transitive != .none_ || node.local != .none_ {
			continue
		}
		if !isnil(node.function) {
			append_function_errors(env, node.function)!
		}
		push_sources(mut queue, node.created_from, index)
		push_sources(mut queue, node.aliases, index)
		push_sources(mut queue, node.captures, index)
	}
}

fn push_sources(mut queue []int, sources AliasingSources, index int) {
	for i, node in sources.nodes {
		if sources.when[i] < index {
			queue << node
		}
	}
}

@[inline]
fn (mut s AliasingState) follow(sources &AliasingSources, index int, transitive bool, kind MutationKind) {
	for i, node in sources.nodes {
		if sources.when[i] < index {
			s.queue << MutationStep{
				node:       node
				transitive: transitive
				kind:       kind
			}
		}
	}
}

// mutate applies a mutation; `end` is 0 in a simulated one, which changes no range.
fn (mut s AliasingState) mutate(index int, start &Identifier, end int, is_transitive bool, start_kind MutationKind, loc SourceLocation, assigns_current bool, env &Environment) ! {
	s.walk++
	s.queue.clear()
	s.queue << MutationStep{
		node:       s.index[voidptr(start)] or { return }
		transitive: is_transitive
		kind:       start_kind
	}
	for s.queue.len > 0 {
		step := s.queue.pop()
		kind := step.kind
		mut node := s.nodes[step.node]
		if node.seen == s.walk && int(node.seen_kind) >= int(kind) {
			continue
		}
		node.seen = s.walk
		node.seen_kind = kind
		if assigns_current {
			node.assigns_current = true
		}
		if index > node.last_mutated {
			node.last_mutated = index
		}
		if end > node.id.mutable_range.end {
			node.id.mutable_range.end = end
		}
		if !isnil(node.function) && node.transitive == .none_ && node.local == .none_ {
			append_function_errors(env, node.function)!
		}
		if step.transitive {
			if int(node.transitive) < int(kind) {
				node.transitive = kind
				node.transitive_loc = loc
			}
		} else if int(node.local) < int(kind) {
			node.local = kind
			node.local_loc = loc
		}
		// What has this value, or is it.
		for edge in node.edges {
			if edge.index >= index {
				break
			}
			s.queue << MutationStep{
				node:       edge.node
				transitive: step.transitive
				forwards:   true
				kind:       if edge.kind == .maybe_alias { MutationKind.conditional } else { kind }
			}
		}
		// What this value comes from. The other operands of a phi that was reached from one of them did
		// not change.
		s.follow(&node.created_from, index, true, kind)
		if !step.forwards || !node.is_phi {
			s.follow(&node.aliases, index, step.transitive, kind)
			s.follow(&node.maybe_aliases, index, step.transitive, .conditional)
		}
		if step.transitive {
			s.follow(&node.captures, index, step.transitive, kind)
		}
	}
}

struct PendingMutation {
	index           int
	id              int
	transitive      bool
	kind            MutationKind
	place           &Place
	assigns_current bool
}

struct PendingRender {
	index int
	place &Place
}

struct PendingPhiOperand {
	from  &Place
	into  &Place
	index int
}

pub fn infer_mutation_aliasing_ranges(mut func HIRFunction, is_function_expression bool) ![]&AliasingEffect {
	mut function_effects := []&AliasingEffect{}
	mut state := AliasingState{}
	mut pending_phis := map[int][]PendingPhiOperand{}
	mut mutations := []PendingMutation{}
	mut renders := []PendingRender{}
	mut index := 0
	mut env := func.env
	recording := if is_function_expression { unsafe { &Environment(nil) } } else { func.env }

	mut tracked := func.params.map(it.place)
	tracked << func.context
	tracked << func.returns
	for place in tracked {
		state.create_object(place)
	}
	mut seen_blocks := map[int]bool{}
	for _, block in func.body.blocks {
		for phi in block.phis {
			state.create(phi.place, true, unsafe { nil })
			for pred, operand in phi.operands {
				if pred in seen_blocks {
					state.connect(.alias, index, operand, phi.place)
				} else {
					mut pending := pending_phis[pred] or { []PendingPhiOperand{} }
					pending << PendingPhiOperand{operand, phi.place, index}
					pending_phis[pred] = pending
				}
				index++
			}
		}
		seen_blocks[block.id] = true
		for instr in block.instructions {
			for effect in instr.effects {
				match effect.kind {
					.create {
						state.create_object(effect.into)
					}
					.create_function {
						state.create(effect.into, false, effect.function_value.lowered_func)
					}
					.create_from {
						state.create_from(index, effect.from, effect.into)
						index++
					}
					.assign {
						if state.find(effect.into) < 0 {
							state.create_object(effect.into)
						}
						state.connect(.alias, index, effect.from, effect.into)
						index++
					}
					.alias {
						state.connect(.alias, index, effect.from, effect.into)
						index++
					}
					.maybe_alias {
						state.connect(.maybe_alias, index, effect.from, effect.into)
						index++
					}
					.capture {
						state.connect(.capture, index, effect.from, effect.into)
						index++
					}
					.mutate, .mutate_conditionally, .mutate_transitive,
					.mutate_transitive_conditionally {
						mutations << PendingMutation{
							index:           index
							id:              instr.id
							transitive:      effect.kind in [.mutate_transitive,
								.mutate_transitive_conditionally]
							kind:            if effect.kind in [.mutate, .mutate_transitive] {
								MutationKind.definite
							} else {
								MutationKind.conditional
							}
							place:           effect.value
							assigns_current: effect.kind == .mutate && effect.assigns_current
						}
						index++
					}
					.mutate_frozen, .mutate_global, .impure {
						if !is_function_expression {
							env.record_error(effect.error)!
						}
						function_effects << effect
					}
					.render {
						renders << PendingRender{index, effect.place}
						index++
						function_effects << effect
					}
					.freeze, .immutable_capture, .apply {}
				}
			}
		}
		if operands := pending_phis[block.id] {
			for operand in operands {
				state.connect(.alias, operand.index, operand.from, operand.into)
			}
		}
		terminal := block.terminal
		if terminal.kind == .return_ {
			state.connect(.alias, index, terminal.value, func.returns)
			index++
		}
		if terminal.kind in [.maybe_throw, .return_] {
			for effect in terminal.effects {
				if effect.kind == .alias {
					state.connect(.alias, index, effect.from, effect.into)
					index++
				} else if effect.kind != .freeze {
					return invariant_error("Unexpected '${effect.kind.text()}' effect for MaybeThrow terminal",
						'', terminal.loc)
				}
			}
		}
	}

	for m in mutations {
		state.mutate(m.index, m.place.identifier, m.id + 1, m.transitive, m.kind, m.place.loc,
			m.assigns_current, recording)!
	}
	for r in renders {
		state.render(r.index, r.place.identifier, recording)!
	}
	mut params := func.context.clone()
	params << func.params.map(it.place)
	for mut place in params {
		at := state.find(place)
		if at < 0 {
			continue
		}
		node := state.nodes[at]
		if node.local != .none_ {
			function_effects << &AliasingEffect{
				kind:            if node.local == .definite {
					AliasingEffectKind.mutate
				} else {
					AliasingEffectKind.mutate_conditionally
				}
				value:           place_at(place, node.local_loc)
				assigns_current: node.local == .definite && node.assigns_current
			}
		}
		if node.transitive != .none_ {
			function_effects << &AliasingEffect{
				kind:  if node.transitive == .definite {
					AliasingEffectKind.mutate_transitive
				} else {
					AliasingEffectKind.mutate_transitive_conditionally
				}
				value: place_at(place, node.transitive_loc)
			}
		}
		if node.local != .none_ || node.transitive != .none_ {
			place.effect = .capture
		}
	}

	for _, block in func.body.blocks {
		set_legacy_effects(block, is_function_expression)!
	}

	// What goes from the parameters and the context variables to each other and to the result: what a
	// mutation of one would reach.
	returns := func.returns.identifier
	function_effects << create_effect(func.returns, if is_primitive_type(returns) {
		ValueKind.primitive
	} else if is_jsx_type(returns.type_) {
		ValueKind.frozen
	} else {
		ValueKind.mutable
	}, .known_return_signature)
	for into in tracked {
		mutation := index
		index++
		state.mutate(mutation, into.identifier, 0, true, .conditional, into.loc, false, unsafe { nil })!
		for from in tracked {
			if from.identifier.id == into.identifier.id || from.identifier.id == returns.id {
				continue
			}
			at := state.find(from)
			if at < 0 {
				return invariant_error('Expected a node to exist for all parameters and context variables',
					'', into.loc)
			}
			if state.nodes[at].last_mutated == mutation {
				function_effects << pair_effect(if into.identifier.id == returns.id {
					AliasingEffectKind.alias
				} else {
					AliasingEffectKind.capture
				}, from, into)
			}
		}
	}
	return function_effects
}

fn place_at(place &Place, loc SourceLocation) &Place {
	mut copy := place.clone()
	copy.loc = loc
	return copy
}

// set_legacy_effects gives the places of a block their Effect, and the values that are mutated the start of
// their range.
fn set_legacy_effects(block &BasicBlock, is_function_expression bool) ! {
	first_id := first_instruction_id(block)
	for phi in block.phis {
		mut place := phi.place
		place.effect = .store
		mut range := place.identifier.mutable_range
		is_mutated_later := range.end > first_id
		for _, operand in phi.operands {
			mut p := unsafe { operand }
			p.effect = if is_mutated_later { Effect.capture } else { Effect.read }
		}
		if is_mutated_later && range.start == 0 {
			range.start = first_id - 1
		}
	}
	for instr in block.instructions {
		mut lvalues := each_instruction_lvalue(instr)
		for mut lvalue in lvalues {
			lvalue.effect = .conditionally_mutate
			mut range := lvalue.identifier.mutable_range
			if range.start == 0 {
				range.start = instr.id
			}
			if range.end == 0 {
				range.end = max_int(instr.id + 1, range.end)
			}
		}
		mut operands := each_instruction_value_operand(instr.value)
		for mut operand in operands {
			operand.effect = .read
		}
		if !instr.has_effects {
			continue
		}
		mut effects := map[int]Effect{}
		for effect in instr.effects {
			match effect.kind {
				.assign, .alias, .capture, .create_from, .maybe_alias {
					effects[effect.from.identifier.id] = if effect.into.identifier.mutable_range.end > instr.id {
						Effect.capture
					} else {
						Effect.read
					}
					effects[effect.into.identifier.id] = Effect.store
				}
				.mutate {
					effects[effect.value.identifier.id] = Effect.store
				}
				.apply {
					return invariant_error('[AnalyzeFunctions] Expected Apply effects to be replaced with more precise effects',
						'', effect.function.loc)
				}
				.mutate_transitive, .mutate_conditionally, .mutate_transitive_conditionally {
					effects[effect.value.identifier.id] = Effect.conditionally_mutate
				}
				.freeze {
					effects[effect.value.identifier.id] = Effect.freeze
				}
				.create_function, .create, .immutable_capture, .impure, .render, .mutate_frozen,
				.mutate_global {
				}
			}
		}
		for mut lvalue in lvalues {
			lvalue.effect = effects[lvalue.identifier.id] or { Effect.conditionally_mutate }
		}
		for mut operand in operands {
			mut range := operand.identifier.mutable_range
			if range.end > instr.id && range.start == 0 {
				range.start = instr.id
			}
			operand.effect = effects[operand.identifier.id] or { Effect.read }
		}
		// A function declared after its first use: it stays with its context variable.
		if instr.value.kind == .store_context {
			mut range := instr.value.value.identifier.mutable_range
			if range.end <= instr.id {
				range.end = instr.id + 1
			}
		}
	}
	if block.terminal.kind == .return_ {
		mut value := block.terminal.value
		value.effect = if is_function_expression { Effect.read } else { Effect.freeze }
	} else {
		mut operands := each_terminal_operand(block.terminal)
		for mut operand in operands {
			operand.effect = .read
		}
	}
}
