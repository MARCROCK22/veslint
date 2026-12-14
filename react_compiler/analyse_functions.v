module react_compiler

// Port of AnalyseFunctions.ts: the functions inside a function are analysed first, up to their scopes, so
// that the function knows what each one captures and mutates.

fn analyse_functions(mut func HIRFunction) ! {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			if instr.value.kind !in [.object_method, .function_expression] {
				continue
			}
			mut nested := instr.value.lowered_func
			lower_with_mutation_aliasing(mut nested)!
			// The ranges and scopes of the nested function are not the ones of this function. The range
			// can be shared with other identifiers: these keep it.
			for operand in nested.context {
				mut identifier := operand.identifier
				identifier.mutable_range = &MutableRange{}
				identifier.scope = unsafe { nil }
			}
		}
	}
}

fn lower_with_mutation_aliasing(mut func HIRFunction) ! {
	analyse_functions(mut func)!
	infer_mutation_aliasing_effects(mut func, true)!
	dead_code_elimination(mut func)!
	effects := infer_mutation_aliasing_ranges(mut func, true)!
	rewrite_instruction_kinds_based_on_reassignment(mut func)!
	infer_reactive_scope_variables(mut func)!
	func.aliasing_effects = effects
	func.has_aliasing_effects = true

	// The effect of a context variable says whether the function captures or mutates it.
	mut captured := map[int]bool{}
	for effect in effects {
		match effect.kind {
			.assign, .alias, .capture, .create_from, .maybe_alias {
				captured[effect.from.identifier.id] = true
			}
			.apply {
				return invariant_error('[AnalyzeFunctions] Expected Apply effects to be replaced with more precise effects',
					'', effect.function.loc)
			}
			.mutate, .mutate_conditionally, .mutate_transitive, .mutate_transitive_conditionally {
				captured[effect.value.identifier.id] = true
			}
			.impure, .render, .mutate_frozen, .mutate_global, .create_function, .create, .freeze,
			.immutable_capture {
			}
		}
	}
	for mut operand in func.context {
		operand.effect = if operand.identifier.id in captured || operand.effect == .capture {
			Effect.capture
		} else {
			Effect.read
		}
	}
	mut env := func.env
	env.log_hir('AnalyseFunction (inner)', func)
}
