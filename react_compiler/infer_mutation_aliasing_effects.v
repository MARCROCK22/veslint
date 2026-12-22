module react_compiler

// Port of InferMutationAliasingEffects.ts: the effects of every instruction and terminal. First the ones
// its syntax and its types give (aliasing_signatures.v: the signature of the instruction, computed
// once); then the function is interpreted, block by block until nothing changes, with the kind of every
// value (inference_state.v), and the effects that cannot happen go away or change: a mutation of a
// frozen value is an error, for instance.

@[heap]
struct InferenceContext {
	func                   &HIRFunction
	is_function_expression bool
mut:
	env &Environment
	// interned: the effects by what they do (hashEffect), so that the same effect is the same object in
	// every visit of an instruction. The keys of the most common ones are numbers.
	interned        map[u64]&AliasingEffect
	interned_others map[string]&AliasingEffect
	signatures      map[voidptr]&InstructionSignature // by Instruction
	effect_values   map[voidptr]int                   // the value an effect creates
	// functions has an item per value: the instruction that creates it when it is a function, or nil.
	functions            []&InstructionValue
	function_values      map[voidptr]int                // by InstructionValue
	function_signatures  map[voidptr]&AliasingSignature // by InstructionValue
	applied              map[voidptr]&AppliedSignature  // by AliasingSignature
	slots                map[int]int                    // by IdentifierId: see InferenceState
	catch_handlers       map[int]&Place
	hoisted              map[int]&Place // by DeclarationId: the first use of a hoisted variable, or nil
	non_mutating_spreads map[int]bool
}

@[heap]
struct InstructionSignature {
	effects []&AliasingEffect
}

@[heap]
struct AppliedSignature {
mut:
	by_effect map[voidptr]&SubstitutedEffects // by the Apply effect
}

// SubstitutedEffects are the effects of a signature with the places of a call; `applies` is false when
// the call does not fit the signature.
@[heap]
struct SubstitutedEffects {
	applies bool
	effects []&AliasingEffect
}

pub fn infer_mutation_aliasing_effects(mut func HIRFunction, is_function_expression bool) ! {
	mut c := &InferenceContext{
		func:                   func
		env:                    func.env
		is_function_expression: is_function_expression
	}
	mut initial := &InferenceState{
		marks: &ValueMarks{}
	}
	for ref in func.context {
		c.define_new(mut initial, ref, abstract_value_of(.context, .other))
	}
	param_kind := if is_function_expression {
		abstract_value_of(.mutable, .other)
	} else {
		abstract_value_of(.frozen, .reactive_function_argument)
	}
	if func.fn_type == .component && func.params.len > 2 {
		return invariant_error('Expected React component to have not more than two parameters: one for props and for ref',
			'', func.loc)
	}
	for i, param in func.params {
		is_ref := func.fn_type == .component && i == 1
		c.define_new(mut initial, param.place, if is_ref {
			abstract_value_of(.mutable, .other)
		} else {
			param_kind
		})
	}
	c.hoisted = find_hoisted_context_declarations(func)
	c.non_mutating_spreads = find_non_mutated_destructure_spreads(func)!

	mut done := map[int]&InferenceState{}
	mut queued := map[int]&InferenceState{}
	queued[func.body.entry] = initial
	mut iterations := 0
	for queued.len > 0 {
		iterations++
		if iterations > 100 {
			return invariant_error('[InferMutationAliasingEffects] Potential infinite loop',
				'A value, temporary place, or effect was not cached properly', func.loc)
		}
		for id, mut block in func.body.blocks {
			incoming := queued[id] or { continue }
			queued.delete(id)
			done[id] = incoming
			mut state := incoming.clone()
			c.infer_block(mut state, mut block)!
			for next in each_terminal_successor(block.terminal) {
				if waiting := queued[next] {
					merged := unsafe { waiting.merge(state) }
					if !isnil(merged) {
						queued[next] = merged
					}
				} else if previous := done[next] {
					merged := unsafe { previous.merge(state) }
					if !isnil(merged) {
						queued[next] = merged
					}
				} else {
					queued[next] = state
				}
			}
		}
	}
}

// find_hoisted_context_declarations are the variables declared after a use, with the place of that use.
fn find_hoisted_context_declarations(func &HIRFunction) map[int]&Place {
	mut hoisted := map[int]&Place{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			if instr.value.kind == .declare_context {
				if instr.value.lvalue.kind in [.hoisted_const, .hoisted_function, .hoisted_let] {
					hoisted[instr.value.lvalue.place.identifier.declaration_id] = unsafe { &Place(nil) }
				}
			} else if hoisted.len > 0 {
				for operand in each_instruction_value_operand(instr.value) {
					visit_hoisted(mut hoisted, operand)
				}
			}
		}
		if hoisted.len > 0 {
			for operand in each_terminal_operand(block.terminal) {
				visit_hoisted(mut hoisted, operand)
			}
		}
	}
	return hoisted
}

fn visit_hoisted(mut hoisted map[int]&Place, place &Place) {
	first := hoisted[place.identifier.declaration_id] or { return }
	if isnil(first) {
		hoisted[place.identifier.declaration_id] = unsafe { place }
	}
}

// find_non_mutated_destructure_spreads are the `rest` of `const {x, ...rest} = props` when nothing can
// mutate it: it is as frozen as the props.
fn find_non_mutated_destructure_spreads(func &HIRFunction) !map[int]bool {
	mut known_frozen := map[int]bool{}
	for i, param in func.params {
		if param.kind == .place && (i == 0 || func.fn_type != .component) {
			known_frozen[param.place.identifier.id] = true
		}
	}
	// The temporaries that have a spread object, with the identifier of the spread.
	mut candidates := map[int]int{}
	for _, block in func.body.blocks {
		if candidates.len > 0 {
			for phi in block.phis {
				for _, operand in phi.operands {
					if spread := candidates[operand.identifier.id] {
						candidates.delete(spread)
					}
				}
			}
		}
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.destructure {
					if value.value.identifier.id !in known_frozen
						|| value.lvalue.kind !in [.let_, .const_]
						|| value.lvalue.pattern.kind != .object {
						continue
					}
					for item in value.lvalue.pattern.properties {
						if item.is_spread {
							candidates[item.place.identifier.id] = item.place.identifier.id
						}
					}
				}
				.load_local {
					if spread := candidates[value.place.identifier.id] {
						candidates[instr.lvalue.identifier.id] = spread
					}
				}
				.store_local {
					if spread := candidates[value.value.identifier.id] {
						candidates[instr.lvalue.identifier.id] = spread
						candidates[value.lvalue.place.identifier.id] = spread
					}
				}
				.jsx_fragment, .jsx_expression, .property_load {}
				else {
					if value.kind in [.call_expression, .method_call] {
						callee := if value.kind == .call_expression {
							value.callee
						} else {
							value.property
						}
						if get_hook_kind(func.env, callee.identifier)! != .none_ {
							// The arguments of a hook are frozen, and so is what it returns but a ref.
							if !is_ref_or_ref_value(instr.lvalue.identifier) {
								known_frozen[instr.lvalue.identifier.id] = true
							}
							continue
						}
					}
					if candidates.len > 0 {
						for operand in each_instruction_value_operand(value) {
							if spread := candidates[operand.identifier.id] {
								candidates.delete(spread)
							}
						}
					}
				}
			}
		}
	}
	mut spreads := map[int]bool{}
	for id, spread in candidates {
		if id == spread {
			spreads[id] = true
		}
	}
	return spreads
}

fn (mut c InferenceContext) infer_block(mut state InferenceState, mut block BasicBlock) ! {
	for phi in block.phis {
		mut values := unsafe { &ValueSet(nil) }
		for _, operand in phi.operands {
			theirs := unsafe { state.variable(c.slot(operand.identifier)) }
			// Nothing: a back edge, which the merge of the states handles later.
			if !isnil(theirs) {
				values = if isnil(values) {
					theirs
				} else {
					values.with_all(theirs, mut state.marks)
				}
			}
		}
		if !isnil(values) {
			state.set_variable(c.slot(phi.place.identifier), values)
		}
	}
	for mut instr in block.instructions {
		mut signature := c.signatures[voidptr(instr)] or { unsafe { &InstructionSignature(nil) } }
		if isnil(signature) {
			signature = c.compute_signature_for_instruction(instr)!
			c.signatures[voidptr(instr)] = signature
		}
		effects := c.apply_signature(mut state, signature, instr)!
		if effects.len > 0 {
			instr.set_effects(effects)
		} else {
			instr.clear_effects()
		}
	}
	mut terminal := block.terminal
	if terminal.kind == .try_ && !isnil(terminal.handler_binding) {
		c.catch_handlers[terminal.handler] = terminal.handler_binding
	} else if terminal.kind == .maybe_throw && terminal.handler != no_id {
		if param := c.catch_handlers[terminal.handler] {
			c.kind(state, param)!
			mut effects := []&AliasingEffect{}
			for instr in block.instructions {
				if instr.value.kind !in [.call_expression, .method_call] {
					continue
				}
				// Only a call can throw a value of its own; the other instructions throw an Error.
				theirs := c.values_for_alias(state, instr.lvalue)!
				ours := c.values(state, param)!
				state.set_variable(c.slot(param.identifier), ours.with_all(theirs, mut state.marks))
				kind := abstract_value_kind(c.kind(state, instr.lvalue)!)
				if kind == .mutable || kind == .context {
					effects << c.intern_pair(.alias, instr.lvalue, param)
				}
			}
			terminal.effects = effects
			terminal.has_effects = effects.len > 0
		}
	} else if terminal.kind == .return_ && !c.is_function_expression {
		terminal.set_effects([
			c.intern(&AliasingEffect{
				kind:   .freeze
				value:  terminal.value
				reason: .jsx_captured
			}),
		])
	}
}

// ---------------------------------------------------------------------------- the state

// slot is the number of an identifier in the states of this function.
fn (mut c InferenceContext) slot(identifier &Identifier) int {
	if slot := c.slots[identifier.id] {
		return slot
	}
	slot := c.slots.len
	c.slots[identifier.id] = slot
	return slot
}

// new_value is a new value, which is not a function.
fn (mut c InferenceContext) new_value() int {
	c.functions << unsafe { &InstructionValue(nil) }
	return c.functions.len - 1
}

fn (mut c InferenceContext) define_new(mut state InferenceState, place &Place, kind u64) {
	c.define(mut state, place, c.new_value(), kind)
}

// define is `state.initialize(value, kind); state.define(place, value)`.
fn (mut c InferenceContext) define(mut state InferenceState, place &Place, value int, kind u64) {
	state.set_value(value, kind)
	state.set_variable(c.slot(place.identifier), &ValueSet{ items: [value] })
}

// value_of_effect is the value that an effect creates, the same one every time.
fn (mut c InferenceContext) value_of_effect(effect &AliasingEffect) int {
	if value := c.effect_values[voidptr(effect)] {
		return value
	}
	value := c.new_value()
	c.effect_values[voidptr(effect)] = value
	return value
}

fn (mut c InferenceContext) values(state &InferenceState, place &Place) !&ValueSet {
	values := unsafe { state.variable(c.slot(place.identifier)) }
	if isnil(values) {
		return invariant_error_message('[InferMutationAliasingEffects] Expected value kind to be initialized',
			print_place(place), 'this is uninitialized', place.loc)
	}
	return values
}

// values_for_alias is `values` with the error of state.assign and state.appendAlias.
fn (mut c InferenceContext) values_for_alias(state &InferenceState, place &Place) !&ValueSet {
	values := unsafe { state.variable(c.slot(place.identifier)) }
	if isnil(values) {
		return invariant_error_message('[InferMutationAliasingEffects] Expected value for identifier to be initialized',
			print_identifier(place.identifier), 'Expected value for identifier to be initialized',
			place.loc)
	}
	return values
}

// kind is the abstract value of a place: the one of all its values together.
fn (mut c InferenceContext) kind(state &InferenceState, place &Place) !u64 {
	values := c.values(state, place)!
	mut merged := u64(0)
	for value in values.items {
		kind := state.value(value)
		if merged == 0 {
			merged = kind
		} else {
			merged, _ = merge_abstract_values(merged, kind)
		}
	}
	if merged == 0 {
		return invariant_error('[InferMutationAliasingEffects] Expected at least one value',
			'No value found at `${print_place(place)}`', place.loc)
	}
	return merged
}

// freeze freezes a place and what it has; false when it is already immutable.
fn (mut c InferenceContext) freeze(mut state InferenceState, place &Place, reason ValueReason) !bool {
	kind := abstract_value_kind(c.kind(state, place)!)
	if kind in [.frozen, .global, .primitive] {
		return false
	}
	values := c.values(state, place)!
	for value in values.items {
		state.set_value(value, abstract_value_of(.frozen, reason))
		func := c.functions[value]
		if !isnil(func) && func.kind == .function_expression
			&& (c.env.config.enable_preserve_existing_memoization_guarantees
				|| c.env.config.enable_transitively_freeze_function_expressions) {
			for captured in func.lowered_func.context {
				c.freeze(mut state, captured, reason)!
			}
		}
	}
	return true
}

enum MutationResult {
	none_
	mutate
	mutate_frozen
	mutate_global
	mutate_ref
}

fn (mut c InferenceContext) mutate(state &InferenceState, variant AliasingEffectKind, place &Place) !MutationResult {
	if is_ref_or_ref_value(place.identifier) {
		return .mutate_ref
	}
	kind := abstract_value_kind(c.kind(state, place)!)
	if kind == .mutable || kind == .context {
		return .mutate
	}
	if variant in [.mutate_conditionally, .mutate_transitive_conditionally] {
		return .none_
	}
	return match kind {
		.frozen, .maybe_frozen { .mutate_frozen }
		.global { .mutate_global }
		else { .none_ } // a primitive: an error, but not one of React's
	}
}

// ---------------------------------------------------------------------------- the effects

fn pair_key(kind AliasingEffectKind, a int, b int) u64 {
	return (u64(kind) << 58) | (u64(a) << 29) | u64(b)
}

// intern gives the first effect that did the same.
fn (mut c InferenceContext) intern(effect &AliasingEffect) &AliasingEffect {
	key := match effect.kind {
		.create_from, .immutable_capture, .assign, .alias, .capture, .maybe_alias {
			pair_key(effect.kind, effect.from.identifier.id, effect.into.identifier.id)
		}
		.create {
			pair_key(.create, effect.into.identifier.id, (int(effect.value_kind) << 4) | int(effect.reason))
		}
		.freeze {
			pair_key(.freeze, effect.value.identifier.id, int(effect.reason))
		}
		.impure, .render {
			pair_key(effect.kind, effect.place.identifier.id, 0)
		}
		.mutate, .mutate_conditionally, .mutate_transitive, .mutate_transitive_conditionally {
			pair_key(effect.kind, effect.value.identifier.id, 0)
		}
		.apply, .create_function, .mutate_frozen, .mutate_global {
			hash := hash_effect(effect)
			if interned := c.interned_others[hash] {
				return interned
			}
			c.interned_others[hash] = unsafe { effect }
			return effect
		}
	}
	if interned := c.interned[key] {
		return interned
	}
	c.interned[key] = unsafe { effect }
	return effect
}

// intern_pair is intern of `{kind, from, into}`.
fn (mut c InferenceContext) intern_pair(kind AliasingEffectKind, from &Place, into &Place) &AliasingEffect {
	key := pair_key(kind, from.identifier.id, into.identifier.id)
	if interned := c.interned[key] {
		return interned
	}
	effect := &AliasingEffect{
		kind: kind
		from: unsafe { from }
		into: unsafe { into }
	}
	c.interned[key] = effect
	return effect
}

// AppliedEffects is what applying the signature of an instruction gives.
struct AppliedEffects {
mut:
	effects []&AliasingEffect
	// initialized are the identifiers the instruction has given a value.
	initialized []int
}

fn variable_name(identifier &Identifier) string {
	return if identifier.name.kind == .named { '`${identifier.name.value}`' } else { '' }
}

// immutable_value_error is the error of the mutation of a frozen or a global value.
fn immutable_value_error(effect &AliasingEffect, value u64) &Diagnostic {
	name := variable_name(effect.value.identifier)
	diagnostic := new_diagnostic(
		category:    .immutability
		reason:      'This value cannot be modified'
		description: get_write_error_reason(value)
	).with(effect.value.loc, '${if name == '' { 'value' } else { name }} cannot be modified')
	if effect.kind == .mutate && effect.assigns_current {
		diagnostic.with_hint('Hint: If this value is a Ref (value returned by `useRef()`), rename the variable to end in "Ref".')
	}
	return diagnostic
}

fn (mut c InferenceContext) apply_signature(mut state InferenceState, signature &InstructionSignature, instr &Instruction) ![]&AliasingEffect {
	mut applied := AppliedEffects{}
	if instr.value.kind in [.function_expression, .object_method] {
		// A function that mutates a frozen value is an error, called or not.
		func := instr.value.lowered_func
		for effect in func.aliasing_effects {
			if effect.kind !in [.mutate, .mutate_transitive] {
				continue
			}
			id := effect.value.identifier.id
			if !func.context.any(it.identifier.id == id) {
				continue
			}
			value := c.kind(state, effect.value)!
			if abstract_value_kind(value) == .frozen {
				applied.effects << &AliasingEffect{
					kind:  .mutate_frozen
					place: effect.value
					error: immutable_value_error(effect, value)
				}
			}
		}
	}
	for effect in signature.effects {
		c.apply_effect(mut state, c.intern(effect), mut applied)!
	}
	if isnil(unsafe { state.variable(c.slot(instr.lvalue.identifier)) }) {
		return invariant_error('Expected instruction lvalue to be initialized', '', instr.loc)
	}
	c.kind(state, instr.lvalue)!
	return applied.effects
}

fn (mut c InferenceContext) initialize(mut applied AppliedEffects, effect &AliasingEffect) ! {
	id := effect.into.identifier.id
	if id in applied.initialized {
		return invariant_error('Cannot re-initialize variable within an instruction', 'Re-initialized ${print_place(effect.into)} in ${print_aliasing_effect(effect)}',
			effect.into.loc)
	}
	applied.initialized << id
}

fn (mut c InferenceContext) apply_pair(mut state InferenceState, kind AliasingEffectKind, from &Place, into &Place, mut applied AppliedEffects) ! {
	c.apply_effect(mut state, c.intern_pair(kind, from, into), mut applied)!
}

fn (mut c InferenceContext) apply_mutation(mut state InferenceState, kind AliasingEffectKind, value &Place, mut applied AppliedEffects) ! {
	effect := c.interned[pair_key(kind, value.identifier.id, 0)] or {
		c.intern(&AliasingEffect{
			kind:  kind
			value: unsafe { value }
		})
	}
	c.apply_effect(mut state, effect, mut applied)!
}

// apply_effect applies an effect, which is already interned, to the state, and adds what really happens to
// `applied.effects`.
fn (mut c InferenceContext) apply_effect(mut state InferenceState, effect &AliasingEffect, mut applied AppliedEffects) ! {
	match effect.kind {
		.freeze {
			if c.freeze(mut state, effect.value, effect.reason)! {
				applied.effects << effect
			}
		}
		.create {
			c.initialize(mut applied, effect)!
			c.define(mut state, effect.into, c.value_of_effect(effect), abstract_value_of(effect.value_kind,
				effect.reason))
			applied.effects << effect
		}
		.immutable_capture {
			// The data flow of what is copied does not matter.
			if abstract_value_kind(c.kind(state, effect.from)!) !in [.global, .primitive] {
				applied.effects << effect
			}
		}
		.create_from {
			c.initialize(mut applied, effect)!
			from := c.kind(state, effect.from)!
			from_kind := abstract_value_kind(from)
			c.define(mut state, effect.into, c.value_of_effect(effect), from)
			if from_kind in [.primitive, .global, .frozen] {
				applied.effects << &AliasingEffect{
					kind:       .create
					value_kind: from_kind
					into:       effect.into
					reason:     abstract_value_first(from)
				}
				if from_kind == .frozen {
					c.apply_pair(mut state, .immutable_capture, effect.from, effect.into, mut
						applied)!
				}
			} else {
				applied.effects << effect
			}
		}
		.create_function {
			c.apply_create_function(mut state, effect, mut applied)!
		}
		.maybe_alias, .alias, .capture {
			c.apply_capture(mut state, effect, mut applied)!
		}
		.assign {
			c.initialize(mut applied, effect)!
			from := c.kind(state, effect.from)!
			from_kind := abstract_value_kind(from)
			if from_kind in [.frozen, .global, .primitive] {
				if from_kind == .frozen {
					c.apply_pair(mut state, .immutable_capture, effect.from, effect.into, mut
						applied)!
				}
				c.define(mut state, effect.into, c.value_of_effect(effect), from)
			} else {
				values := c.values_for_alias(state, effect.from)!
				state.set_variable(c.slot(effect.into.identifier), values)
				applied.effects << effect
			}
		}
		.apply {
			c.apply_call(mut state, effect, mut applied)!
		}
		.mutate, .mutate_conditionally, .mutate_transitive, .mutate_transitive_conditionally {
			result := c.mutate(state, effect.kind, effect.value)!
			if result == .mutate {
				applied.effects << effect
			} else if result in [.mutate_frozen, .mutate_global]
				&& effect.kind in [.mutate, .mutate_transitive] {
				c.apply_effect(mut state, c.intern(c.invalid_mutation(state, effect, result)!), mut
					applied)!
			}
		}
		.impure, .render, .mutate_frozen, .mutate_global {
			applied.effects << effect
		}
	}
}

fn (mut c InferenceContext) invalid_mutation(state &InferenceState, effect &AliasingEffect, result MutationResult) !&AliasingEffect {
	value := c.kind(state, effect.value)!
	place := effect.value
	if result == .mutate_frozen && place.identifier.declaration_id in c.hoisted {
		name := variable_name(place.identifier)
		variable := if name == '' { 'variable' } else { name }
		diagnostic := new_diagnostic(
			category:    .immutability
			reason:      'Cannot access variable before it is declared'
			description: '${if name == '' { 'This variable' } else { name }} is accessed before it is declared, which prevents the earlier access from updating when this value changes over time'
		)
		access := c.hoisted[place.identifier.declaration_id] or { unsafe { &Place(nil) } }
		if !isnil(access) && access.loc != place.loc {
			diagnostic.with(access.loc, '${variable} accessed before it is declared')
		}
		diagnostic.with(place.loc, '${variable} is declared here')
		return &AliasingEffect{
			kind:  .mutate_frozen
			place: place
			error: diagnostic
		}
	}
	return &AliasingEffect{
		kind:  if abstract_value_kind(value) == .frozen {
			AliasingEffectKind.mutate_frozen
		} else {
			AliasingEffectKind.mutate_global
		}
		place: place
		error: immutable_value_error(effect, value)
	}
}

fn (mut c InferenceContext) apply_create_function(mut state InferenceState, effect &AliasingEffect, mut applied AppliedEffects) ! {
	c.initialize(mut applied, effect)!
	applied.effects << effect
	func := effect.function_value.lowered_func
	// The function is mutable if it can change something when it is called: a variable it captures, or
	// something out of the component.
	mut is_mutable_function := false
	for capture in effect.captures {
		if abstract_value_kind(c.kind(state, capture)!) in [.context, .mutable] {
			is_mutable_function = true
			break
		}
	}
	if !is_mutable_function {
		is_mutable_function = func.aliasing_effects.any(it.kind in [.mutate_frozen, .mutate_global,
			.impure])
			|| func.context.any(is_ref_or_ref_value(it.identifier))
	}
	for operand in func.context {
		if operand.effect != .capture {
			continue
		}
		if abstract_value_kind(c.kind(state, operand)!) in [.primitive, .frozen, .global] {
			mut p := unsafe { operand }
			p.effect = .read
		}
	}
	mut value := c.function_values[voidptr(effect.function_value)] or { -1 }
	if value < 0 {
		value = c.new_value()
		c.functions[value] = effect.function_value
		c.function_values[voidptr(effect.function_value)] = value
	}
	c.define(mut state, effect.into, value, abstract_value(if is_mutable_function {
		ValueKind.mutable
	} else {
		ValueKind.frozen
	}))
	for capture in effect.captures {
		c.apply_pair(mut state, .capture, capture, effect.into, mut applied)!
	}
}

fn (mut c InferenceContext) apply_capture(mut state InferenceState, effect &AliasingEffect, mut applied AppliedEffects) ! {
	if effect.kind == .alias && effect.into.identifier.id !in applied.initialized {
		return invariant_error('Expected destination to already be initialized within this instruction',
			'Destination ${print_place(effect.into)} is not initialized in this instruction for effect ${print_aliasing_effect(effect)}',
			effect.into.loc)
	}
	// A value goes into another one only if this one can change, and not if it is copied.
	into := abstract_value_kind(c.kind(state, effect.into)!)
	into_context := into == .context
	into_mutable := into in [.mutable, .maybe_frozen]
	from := abstract_value_kind(c.kind(state, effect.from)!)
	if from in [.maybe_frozen, .frozen] {
		c.apply_pair(mut state, .immutable_capture, effect.from, effect.into, mut applied)!
	} else if (from == .mutable && into_mutable) || effect.kind == .maybe_alias {
		applied.effects << effect
	} else if (from == .context && (into_context || into_mutable))
		|| (from == .mutable && into_context) {
		c.apply_pair(mut state, .maybe_alias, effect.from, effect.into, mut applied)!
	}
}

fn (mut c InferenceContext) apply_call(mut state InferenceState, effect &AliasingEffect, mut applied AppliedEffects) ! {
	called := c.values(state, effect.function)!
	if called.items.len == 1 {
		func := c.functions[called.items[0]]
		if !isnil(func) && func.kind == .function_expression && func.lowered_func.has_aliasing_effects {
			// A function of this component: its effects are known.
			signature := c.function_signatures[voidptr(func)] or {
				built := build_signature_from_function_expression(mut c.env, func)
				c.function_signatures[voidptr(func)] = built
				built
			}
			substituted := c.substitute(signature, effect, func.lowered_func.context)!
			if substituted.applies {
				c.apply_mutation(mut state, .mutate_transitive_conditionally, effect.function, mut
					applied)!
				for e in substituted.effects {
					c.apply_effect(mut state, c.intern(e), mut applied)!
				}
				return
			}
		}
	}
	if !isnil(effect.signature) {
		if !isnil(effect.signature.aliasing) {
			substituted := c.substitute(effect.signature.aliasing, effect, [])!
			if substituted.applies {
				for e in substituted.effects {
					c.apply_effect(mut state, c.intern(e), mut applied)!
				}
				return
			}
		}
		for e in c.compute_effects_for_legacy_signature(state, effect)! {
			c.apply_effect(mut state, c.intern(e), mut applied)!
		}
		return
	}
	// Nothing is known of the function: it may mutate its arguments, and put each one in the others and
	// in the result.
	c.apply_effect(mut state, c.intern(&AliasingEffect{
		kind:       .create
		into:       effect.into
		value_kind: .mutable
		reason:     .other
	}), mut applied)!
	mut items := [
		PlaceItem{
			place: effect.receiver
		},
		PlaceItem{
			place: effect.function
		},
	]
	items << effect.args
	for arg in items {
		if arg.kind == .hole {
			continue
		}
		operand := arg.place
		if voidptr(operand) != voidptr(effect.function) || effect.mutates_function {
			c.apply_mutation(mut state, .mutate_transitive_conditionally, operand, mut applied)!
		}
		if arg.kind == .spread && mutates_iterator(operand) {
			c.apply_mutation(mut state, .mutate_transitive_conditionally, operand, mut applied)!
		}
		c.apply_pair(mut state, .maybe_alias, operand, effect.into, mut applied)!
		for other in items {
			if other.kind == .hole
				|| (arg.kind == .place && voidptr(other.place) == voidptr(operand)) {
				continue
			}
			c.apply_pair(mut state, .capture, operand, other.place, mut applied)!
		}
	}
}

// substitute is cacheApplySignature(…, () => computeEffectsForSignature(…)).
fn (mut c InferenceContext) substitute(signature &AliasingSignature, effect &AliasingEffect, context []&Place) !&SubstitutedEffects {
	mut applied := c.applied[voidptr(signature)] or {
		created := &AppliedSignature{}
		c.applied[voidptr(signature)] = created
		created
	}
	if known := applied.by_effect[voidptr(effect)] {
		return known
	}
	substituted := c.compute_effects_for_signature(signature, effect, context)!
	applied.by_effect[voidptr(effect)] = substituted
	return substituted
}

fn get_write_error_reason(value u64) string {
	return if abstract_value_has(value, .global) {
		'Modifying a variable defined outside a component or hook is not allowed. Consider using an effect'
	} else if abstract_value_has(value, .jsx_captured) {
		'Modifying a value used previously in JSX is not allowed. Consider moving the modification before the JSX'
	} else if abstract_value_has(value, .context) {
		"Modifying a value returned from 'useContext()' is not allowed."
	} else if abstract_value_has(value, .known_return_signature) {
		'Modifying a value returned from a function whose return value should not be mutated'
	} else if abstract_value_has(value, .reactive_function_argument) {
		'Modifying component props or hook arguments is not allowed. Consider using a local variable instead'
	} else if abstract_value_has(value, .state) {
		"Modifying a value returned from 'useState()', which should not be modified directly. Use the setter function to update instead"
	} else if abstract_value_has(value, .reducer_state) {
		"Modifying a value returned from 'useReducer()', which should not be modified directly. Use the dispatch function to update instead"
	} else if abstract_value_has(value, .effect) {
		'Modifying a value used previously in an effect function or as an effect dependency is not allowed. Consider moving the modification before calling useEffect()'
	} else if abstract_value_has(value, .hook_captured) {
		'Modifying a value previously passed as an argument to a hook is not allowed. Consider moving the modification before calling the hook'
	} else if abstract_value_has(value, .hook_return) {
		'Modifying a value returned from a hook is not allowed. Consider moving the modification into the hook where the value is constructed'
	} else {
		'This modifies a variable that React considers immutable'
	}
}
