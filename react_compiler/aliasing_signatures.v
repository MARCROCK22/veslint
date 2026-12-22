module react_compiler

// Port of the half of InferMutationAliasingEffects.ts that does not depend on the state: the effects an
// instruction has by its syntax and its types, and the ones of a call by the signature of the function.

fn create_effect(into &Place, kind ValueKind, reason ValueReason) &AliasingEffect {
	return &AliasingEffect{
		kind:       .create
		into:       unsafe { into }
		value_kind: kind
		reason:     reason
	}
}

fn pair_effect(kind AliasingEffectKind, from &Place, into &Place) &AliasingEffect {
	return &AliasingEffect{
		kind: kind
		from: unsafe { from }
		into: unsafe { into }
	}
}

fn value_effect(kind AliasingEffectKind, value &Place) &AliasingEffect {
	return &AliasingEffect{
		kind:  kind
		value: unsafe { value }
	}
}

fn freeze_effect(value &Place, reason ValueReason) &AliasingEffect {
	return &AliasingEffect{
		kind:   .freeze
		value:  unsafe { value }
		reason: reason
	}
}

fn render_effect(place &Place) &AliasingEffect {
	return &AliasingEffect{
		kind:  .render
		place: unsafe { place }
	}
}

// mutates_iterator is `conditionallyMutateIterator(place) != null`: to iterate it may change it (the effect
// is MutateTransitiveConditionally).
fn mutates_iterator(place &Place) bool {
	return !(is_array_type(place.identifier) || is_set_type(place.identifier)
		|| is_map_type(place.identifier))
}

// get_function_call_signature is the signature of a callee, or nil.
@[unsafe]
pub fn get_function_call_signature(env &Environment, t &Type) !&FunctionSignature {
	if t.kind != .function {
		return unsafe { nil }
	}
	return env.get_function_signature(t)
}

pub fn is_known_mutable_effect(effect Effect) !bool {
	return match effect {
		.store, .conditionally_mutate, .conditionally_mutate_iterator, .mutate {
			true
		}
		.unknown {
			return invariant_error('Unexpected unknown effect', '', generated_source)
		}
		.read, .capture, .freeze {
			false
		}
	}
}

fn (c &InferenceContext) compute_signature_for_instruction(instr &Instruction) !&InstructionSignature {
	lvalue := instr.lvalue
	value := instr.value
	mut effects := []&AliasingEffect{}
	match value.kind {
		.array_expression {
			effects << create_effect(lvalue, .mutable, .other)
			for element in value.elements {
				if element.kind == .hole {
					continue
				}
				if element.kind == .spread && mutates_iterator(element.place) {
					effects << value_effect(.mutate_transitive_conditionally, element.place)
				}
				effects << pair_effect(.capture, element.place, lvalue)
			}
		}
		.object_expression {
			effects << create_effect(lvalue, .mutable, .other)
			for property in value.properties {
				effects << pair_effect(.capture, property.place, lvalue)
			}
		}
		.await {
			// To await a value changes its state; the result is something of it, not the promise.
			effects << create_effect(lvalue, .mutable, .other)
			effects << value_effect(.mutate_transitive_conditionally, value.value)
			effects << pair_effect(.capture, value.value, lvalue)
		}
		.new_expression, .call_expression, .method_call {
			callee := if value.kind == .method_call { value.property } else { value.callee }
			effects << &AliasingEffect{
				kind:             .apply
				receiver:         if value.kind == .method_call {
					value.receiver
				} else {
					value.callee
				}
				function:         callee
				mutates_function: value.kind == .call_expression
				args:             value.args
				into:             lvalue
				signature:        unsafe { get_function_call_signature(c.env, callee.identifier.type_)! }
				loc:              value.loc
			}
		}
		.property_delete, .computed_delete {
			effects << create_effect(lvalue, .primitive, .other)
			effects << value_effect(.mutate, value.object)
		}
		.property_load, .computed_load {
			effects << if is_primitive_type(lvalue.identifier) {
				create_effect(lvalue, .primitive, .other)
			} else {
				pair_effect(.create_from, value.object, lvalue)
			}
		}
		.property_store, .computed_store {
			effects << &AliasingEffect{
				kind:            .mutate
				value:           value.object
				assigns_current: value.kind == .property_store
					&& value.property_name.is_str('current')
					&& value.object.identifier.type_.kind == .type_var
			}
			effects << pair_effect(.capture, value.value, value.object)
			effects << create_effect(lvalue, .primitive, .other)
		}
		.object_method, .function_expression {
			// What the function captures or mutates is captured by the function: if it is mutated (or
			// called) later, they are too.
			effects << &AliasingEffect{
				kind:           .create_function
				into:           lvalue
				function_value: value
				captures:       value.lowered_func.context.filter(it.effect == .capture)
			}
		}
		.get_iterator {
			effects << create_effect(lvalue, .mutable, .other)
			if mutates_iterator(value.collection) {
				// An object can be its own iterator.
				effects << pair_effect(.alias, value.collection, lvalue)
				effects << value_effect(.mutate_transitive_conditionally, value.collection)
			} else {
				effects << pair_effect(.capture, value.collection, lvalue)
			}
		}
		.iterator_next {
			effects << value_effect(.mutate_conditionally, value.iterator)
			effects << pair_effect(.create_from, value.collection, lvalue)
		}
		.jsx_expression, .jsx_fragment {
			effects << create_effect(lvalue, .frozen, .jsx_captured)
			for operand in each_instruction_value_operand(value) {
				effects << freeze_effect(operand, .jsx_captured)
				effects << pair_effect(.capture, operand, lvalue)
			}
			if value.kind == .jsx_expression {
				// The tag, the children and the props that return JSX are called during the render.
				if !isnil(value.tag) {
					effects << render_effect(value.tag)
				}
				for child in value.children {
					effects << render_effect(child)
				}
				for prop in value.props {
					t := prop.place.identifier.type_
					if !prop.is_spread && t.kind == .function && (is_jsx_type(t.return_)
						|| (t.return_.kind == .phi && t.return_.operands.any(is_jsx_type(it)))) {
						effects << render_effect(prop.place)
					}
				}
			}
		}
		.declare_local {
			effects << create_effect(value.lvalue.place, .primitive, .other)
			effects << create_effect(lvalue, .primitive, .other)
		}
		.destructure {
			for item in each_pattern_item(value.lvalue.pattern) {
				place := item.place
				if is_primitive_type(place.identifier) {
					effects << create_effect(place, .primitive, .other)
				} else if item.kind == .place {
					effects << pair_effect(.create_from, value.value, place)
				} else {
					// A spread is a new object.
					effects << create_effect(place, if place.identifier.id in c.non_mutating_spreads {
						ValueKind.frozen
					} else {
						ValueKind.mutable
					}, .other)
					effects << pair_effect(.capture, value.value, place)
				}
			}
			effects << pair_effect(.assign, value.value, lvalue)
		}
		// A context variable is a box: to load it is like loading a property, and to store in it is a
		// mutation, unless the box is made there.
		.load_context {
			effects << pair_effect(.create_from, value.place, lvalue)
		}
		.declare_context {
			place := value.lvalue.place
			if place.identifier.declaration_id !in c.hoisted
				|| value.lvalue.kind in [.hoisted_const, .hoisted_function, .hoisted_let] {
				effects << create_effect(place, .mutable, .other)
			} else {
				effects << value_effect(.mutate, place)
			}
			effects << create_effect(lvalue, .primitive, .other)
		}
		.store_context {
			place := value.lvalue.place
			if value.lvalue.kind == .reassign || place.identifier.declaration_id in c.hoisted {
				effects << value_effect(.mutate, place)
			} else {
				effects << create_effect(place, .mutable, .other)
			}
			effects << pair_effect(.capture, value.value, place)
			effects << pair_effect(.assign, value.value, lvalue)
		}
		.load_local {
			effects << pair_effect(.assign, value.place, lvalue)
		}
		.store_local {
			effects << pair_effect(.assign, value.value, value.lvalue.place)
			effects << pair_effect(.assign, value.value, lvalue)
		}
		.postfix_update, .prefix_update {
			effects << create_effect(lvalue, .primitive, .other)
			effects << create_effect(value.update_lvalue, .primitive, .other)
		}
		.store_global {
			variable := '`${value.text}`'
			effects << &AliasingEffect{
				kind:  .mutate_global
				place: value.value
				error: new_diagnostic(
					category:    .globals
					reason:      'Cannot reassign variables declared outside of the component/hook'
					description: 'Variable ${variable} is declared outside of the component/hook. Reassigning this value during render is a form of side effect, which can cause unpredictable behavior depending on when the component happens to re-render. If this variable is used in rendering, use useState instead. Otherwise, consider updating it in an effect. (https://react.dev/reference/rules/components-and-hooks-must-be-pure#side-effects-must-run-outside-of-render)'
				).with(instr.loc, '${variable} cannot be reassigned')
			}
			effects << pair_effect(.assign, value.value, lvalue)
		}
		.type_cast_expression {
			effects << pair_effect(.assign, value.value, lvalue)
		}
		.load_global {
			effects << create_effect(lvalue, .global, .global)
		}
		.start_memoize, .finish_memoize {
			if c.env.config.enable_preserve_existing_memoization_guarantees {
				for operand in each_instruction_value_operand(value) {
					effects << freeze_effect(operand, .hook_captured)
				}
			}
			effects << create_effect(lvalue, .primitive, .other)
		}
		.next_property_of, .tagged_template_expression, .binary_expression, .debugger, .jsx_text,
		.meta_property, .primitive, .reg_exp_literal, .template_literal, .unary_expression,
		.unsupported_node {
			effects << create_effect(lvalue, .primitive, .other)
		}
		.logical_expression, .sequence_expression, .conditional_expression, .optional_expression {}
	}
	return &InstructionSignature{
		effects: effects
	}
}

// compute_effects_for_legacy_signature gives the effects of a call to a function whose signature says the
// Effect of each parameter.
fn (mut c InferenceContext) compute_effects_for_legacy_signature(state &InferenceState, call &AliasingEffect) ![]&AliasingEffect {
	signature := call.signature
	lvalue := call.into
	receiver := call.receiver
	reason := if signature.has_return_value_reason {
		signature.return_value_reason
	} else {
		ValueReason.other
	}
	mut effects := [create_effect(lvalue, signature.return_value_kind, reason)]
	if signature.impure && c.env.config.validate_no_impure_functions_in_render {
		name := if signature.canonical_name != '' {
			'`${signature.canonical_name}` is an impure function. '
		} else {
			''
		}
		effects << &AliasingEffect{
			kind:  .impure
			place: receiver
			error: new_diagnostic(
				category:    .purity
				reason:      'Cannot call impure function during render'
				description: name +
					'Calling an impure function can produce unstable results that update unpredictably when the component happens to re-render. (https://react.dev/reference/rules/components-and-hooks-must-be-pure#components-and-hooks-must-be-idempotent)'
			).with(call.loc, 'Cannot call impure function')
		}
	}
	if signature.known_incompatible != '' {
		return throw_detail(new_diagnostic(
			category:    .incompatible_library
			reason:      'Use of incompatible library'
			description: 'This API returns functions which cannot be memoized without leading to stale UI. To prevent this, by default React Compiler will skip memoizing this component/hook. However, you may see issues if values from this API are passed to other components/hooks that are memoized'
		).with(receiver.loc, signature.known_incompatible))
	}
	if signature.mutable_only_if_operands_are_mutable
		&& c.are_arguments_immutable_and_non_mutating(state, call.args)! {
		effects << pair_effect(.alias, receiver, lvalue)
		for arg in call.args {
			if arg.kind != .hole {
				effects << pair_effect(.immutable_capture, arg.place, lvalue)
			}
		}
		return effects
	}
	if signature.callee_effect != .capture {
		// The receiver is in the result too: think of Array.prototype.pop.
		effects << pair_effect(.alias, receiver, lvalue)
	}
	mut stores := []&Place{}
	mut captures := []&Place{}
	for i in -1 .. call.args.len {
		mut place := receiver
		mut effect := signature.callee_effect
		if i >= 0 {
			arg := call.args[i]
			if arg.kind == .hole {
				continue
			}
			place = arg.place
			effect = if arg.kind == .place && i < signature.positional_params.len {
				signature.positional_params[i]
			} else if signature.has_rest_param {
				signature.rest_param
			} else {
				Effect.conditionally_mutate
			}
			if arg.kind == .spread && effect !in [.mutate, .conditionally_mutate] {
				if effect == .freeze {
					return todo_error('Support spread syntax for hook arguments', '', place.loc)
				}
				effect = .conditionally_mutate_iterator
			}
		}
		match effect {
			.store {
				effects << value_effect(.mutate, place)
				stores << place
			}
			.capture {
				captures << place
			}
			.conditionally_mutate {
				effects << value_effect(.mutate_transitive_conditionally, place)
			}
			.conditionally_mutate_iterator {
				if mutates_iterator(place) {
					effects << value_effect(.mutate_transitive_conditionally, place)
				}
				effects << pair_effect(.capture, place, lvalue)
			}
			.freeze {
				effects << freeze_effect(place, reason)
			}
			.mutate {
				effects << value_effect(.mutate_transitive, place)
			}
			.read {
				effects << pair_effect(.immutable_capture, place, lvalue)
			}
			.unknown {}
		}
	}
	for capture in captures {
		if stores.len == 0 {
			effects << pair_effect(.alias, capture, lvalue)
		}
		for store in stores {
			effects << pair_effect(.capture, capture, store)
		}
	}
	return effects
}

// are_arguments_immutable_and_non_mutating: no argument can change, and none is a function that changes
// what it is given.
fn (mut c InferenceContext) are_arguments_immutable_and_non_mutating(state &InferenceState, args []PlaceItem) !bool {
	for arg in args {
		if arg.kind == .hole {
			continue
		}
		place := arg.place
		if arg.kind == .place && place.identifier.type_.kind == .function {
			signature := unsafe { c.env.get_function_signature(place.identifier.type_)! }
			if !isnil(signature) {
				for effect in signature.positional_params {
					if is_known_mutable_effect(effect)! {
						return false
					}
				}
				return !signature.has_rest_param || !is_known_mutable_effect(signature.rest_param)!
			}
		}
		if abstract_value_kind(c.kind(state, place)!) !in [.primitive, .frozen] {
			return false
		}
		for value in c.values(state, place)!.items {
			func := c.functions[value]
			if !isnil(func) && func.kind == .function_expression {
				for param in func.lowered_func.params {
					range := param.place.identifier.mutable_range
					if range.end > range.start + 1 {
						return false
					}
				}
			}
		}
	}
	return true
}

fn build_signature_from_function_expression(mut env Environment, func &InstructionValue) &AliasingSignature {
	mut rest := no_id
	mut params := []int{}
	for param in func.lowered_func.params {
		if param.kind == .place {
			params << param.place.identifier.id
		} else {
			rest = param.place.identifier.id
		}
	}
	if rest == no_id {
		rest = create_temporary_place(mut env, func.loc).identifier.id
	}
	return &AliasingSignature{
		receiver: 0
		params:   params
		rest:     rest
		returns:  func.lowered_func.returns.identifier.id
		effects:  func.lowered_func.aliasing_effects
	}
}

const not_substituted = &SubstitutedEffects{}

// compute_effects_for_signature puts the places of a call in the effects of a signature. `context` are the
// variables that a function of the component captures.
fn (mut c InferenceContext) compute_effects_for_signature(signature &AliasingSignature, call &AliasingEffect, context []&Place) !&SubstitutedEffects {
	args := call.args
	if signature.params.len > args.len
		|| (args.len > signature.params.len && signature.rest == no_id) {
		return not_substituted
	}
	mut mutable_spreads := map[int]bool{}
	mut places := map[int][]&Place{}
	places[signature.receiver] = [call.receiver]
	places[signature.returns] = [call.into]
	for i, arg in args {
		if arg.kind == .hole {
			continue
		}
		if i >= signature.params.len || arg.kind == .spread {
			if signature.rest == no_id {
				return not_substituted
			}
			mut rest := places[signature.rest] or { []&Place{} }
			rest << arg.place
			places[signature.rest] = rest
			if arg.kind == .spread && mutates_iterator(arg.place) {
				mutable_spreads[arg.place.identifier.id] = true
			}
		} else {
			places[signature.params[i]] = [arg.place]
		}
	}
	for operand in context {
		places[operand.identifier.id] = [operand]
	}
	for temporary in signature.temporaries {
		places[temporary.identifier.id] = [create_temporary_place(mut c.env, call.receiver.loc)]
	}
	mut effects := []&AliasingEffect{}
	for effect in signature.effects {
		match effect.kind {
			.maybe_alias, .assign, .immutable_capture, .alias, .create_from, .capture {
				into := places[effect.into.identifier.id] or { continue }
				for from in places[effect.from.identifier.id] or { continue } {
					for to in into {
						effects << pair_effect(effect.kind, from, to)
					}
				}
			}
			.impure, .mutate_frozen, .mutate_global, .render {
				for place in places[effect.place.identifier.id] or { continue } {
					effects << &AliasingEffect{
						kind:  effect.kind
						place: place
						error: effect.error
					}
				}
			}
			.mutate, .mutate_transitive, .mutate_transitive_conditionally, .mutate_conditionally {
				for place in places[effect.value.identifier.id] or { continue } {
					effects << value_effect(effect.kind, place)
				}
			}
			.freeze {
				for place in places[effect.value.identifier.id] or { continue } {
					if place.identifier.id in mutable_spreads {
						return todo_error('Support spread syntax for hook arguments', '', place.loc)
					}
					effects << freeze_effect(place, effect.reason)
				}
			}
			.create {
				for place in places[effect.into.identifier.id] or { continue } {
					effects << create_effect(place, effect.value_kind, effect.reason)
				}
			}
			.apply {
				receiver := only_place(places, effect.receiver) or { return not_substituted }
				function := only_place(places, effect.function) or { return not_substituted }
				into := only_place(places, effect.into) or { return not_substituted }
				mut applied_args := []PlaceItem{cap: effect.args.len}
				for arg in effect.args {
					applied_args << PlaceItem{
						kind:  arg.kind
						place: if arg.kind == .hole {
							unsafe { &Place(nil) }
						} else {
							only_place(places, arg.place) or { return not_substituted }
						}
					}
				}
				effects << &AliasingEffect{
					kind:             .apply
					mutates_function: effect.mutates_function
					receiver:         receiver
					args:             applied_args
					function:         function
					into:             into
					signature:        effect.signature
					loc:              call.loc
				}
			}
			.create_function {
				return todo_error('Support CreateFrom effects in signatures', '', call.receiver.loc)
			}
		}
	}
	return &SubstitutedEffects{
		applies: true
		effects: effects
	}
}

fn only_place(places map[int][]&Place, place &Place) ?&Place {
	found := places[place.identifier.id] or { return none }
	if found.len != 1 {
		return none
	}
	return found[0]
}
