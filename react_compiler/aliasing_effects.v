module react_compiler

// Port of AliasingEffects.ts: what an instruction or a terminal does to values (mutate, freeze,
// capture…). The comments upstream explain every kind at length.

pub enum AliasingEffectKind {
	freeze                          // value, reason
	mutate                          // value, assigns_current
	mutate_conditionally            // value
	mutate_transitive               // value
	mutate_transitive_conditionally // value
	capture                         // from, into
	alias             // from, into
	maybe_alias       // from, into
	assign            // from, into
	create            // into, value_kind, reason
	create_from       // from, into
	immutable_capture // from, into
	apply             // receiver, function, mutates_function, args, into, signature, loc
	create_function   // captures, function_value, into
	mutate_frozen     // place, error
	mutate_global     // place, error
	impure            // place, error
	render            // place
}

pub fn (k AliasingEffectKind) text() string {
	return match k {
		.freeze { 'Freeze' }
		.mutate { 'Mutate' }
		.mutate_conditionally { 'MutateConditionally' }
		.mutate_transitive { 'MutateTransitive' }
		.mutate_transitive_conditionally { 'MutateTransitiveConditionally' }
		.capture { 'Capture' }
		.alias { 'Alias' }
		.maybe_alias { 'MaybeAlias' }
		.assign { 'Assign' }
		.create { 'Create' }
		.create_from { 'CreateFrom' }
		.immutable_capture { 'ImmutableCapture' }
		.apply { 'Apply' }
		.create_function { 'CreateFunction' }
		.mutate_frozen { 'MutateFrozen' }
		.mutate_global { 'MutateGlobal' }
		.impure { 'Impure' }
		.render { 'Render' }
	}
}

@[heap]
pub struct AliasingEffect {
pub mut:
	kind             AliasingEffectKind
	value            &Place = unsafe { nil }
	from             &Place = unsafe { nil }
	into             &Place = unsafe { nil }
	place            &Place = unsafe { nil }
	reason           ValueReason // freeze, create
	value_kind       ValueKind   // create: upstream's `value`
	assigns_current  bool        // mutate: `reason.kind == 'AssignCurrentProperty'`
	receiver         &Place = unsafe { nil }
	function         &Place = unsafe { nil } // apply
	mutates_function bool
	args             []PlaceItem
	signature        &FunctionSignature = unsafe { nil } // apply; nil is null
	loc              SourceLocation
	captures         []&Place
	function_value   &InstructionValue = unsafe { nil } // create_function: upstream's `function`
	error            &Diagnostic       = unsafe { nil }
}

// hash_effect is hashEffect: the key with which the inference interns effects.
pub fn hash_effect(effect &AliasingEffect) string {
	kind := effect.kind.text()
	return match effect.kind {
		.apply {
			args := effect.args.map(match it.kind {
				.hole { '' }
				.place { it.place.identifier.id.str() }
				.spread { '...${it.place.identifier.id}' }
			}).join(',')
			'${kind}:${effect.receiver.identifier.id}:${effect.function.identifier.id}:${effect.mutates_function}:${args}:${effect.into.identifier.id}'
		}
		.create_from, .immutable_capture, .assign, .alias, .capture, .maybe_alias {
			'${kind}:${effect.from.identifier.id}:${effect.into.identifier.id}'
		}
		.create {
			'${kind}:${effect.into.identifier.id}:${effect.value_kind.text()}:${effect.reason.text()}'
		}
		.freeze {
			'${kind}:${effect.value.identifier.id}:${effect.reason.text()}'
		}
		.impure, .render {
			'${kind}:${effect.place.identifier.id}'
		}
		.mutate_frozen, .mutate_global {
			e := effect.error
			'${kind}:${effect.place.identifier.id}:${e.category.severity()}:${e.reason}:${e.description}:${print_source_location(e.primary_location())}'
		}
		.mutate, .mutate_conditionally, .mutate_transitive, .mutate_transitive_conditionally {
			'${kind}:${effect.value.identifier.id}'
		}
		.create_function {
			'${kind}:${effect.into.identifier.id}:${effect.function_value.lowered_func.returns.identifier.id}:${effect.captures.map(it.identifier.id.str()).join(',')}'
		}
	}
}

// AliasingSignature is the signature of a function in terms of effects; its ids are the ones of its
// own places, which the inference replaces with the places of a call.
@[heap]
pub struct AliasingSignature {
pub mut:
	receiver    int
	params      []int
	rest        int = no_id // no_id is null
	returns     int
	effects     []&AliasingEffect
	temporaries []&Place
}
