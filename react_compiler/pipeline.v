module react_compiler

// Port of Pipeline.ts: the passes a function goes through, in order.

fn (mut c ProgramContext) new_environment(item FunctionToCompile) &Environment {
	if isnil(c.default_shapes) {
		c.default_shapes = default_shapes()
	}
	c.logged_errors = 0
	return &Environment{
		fn_type:             item.fn_type
		config:              &c.options.environment
		parent_function:     item.func
		program_context:     c
		shapes:              c.default_shapes
		last_pass:           'start'
		context_identifiers: map[voidptr]bool{}
	}
}

// compile compiles the function of the environment and gives the name of the result. The errors of the
// passes are in env.errors; what a pass throws is the error here.
fn (mut env Environment) compile() !string {
	env.context_identifiers = find_context_identifiers(env.parent_function)!
	if env.program_context.options.trace {
		env.program_context.dump.write_string('@@fn ${env.program_context.compiled}\n')
		env.program_context.compiled++
	}
	mut hir := lower_function_to_hir(env.parent_function, mut env, unsafe { nil }, map[voidptr]SourceLocation{})!
	env.log_hir('HIR', hir)
	prune_maybe_throws(mut hir)!
	env.log_hir('PruneMaybeThrows', hir)
	validate_context_variable_lvalues(hir)!
	validate_use_memo(hir)!
	drop_manual_memoization(mut hir)!
	env.log_hir('DropManualMemoization', hir)
	inline_immediately_invoked_function_expressions(mut hir)!
	env.log_hir('InlineImmediatelyInvokedFunctionExpressions', hir)
	merge_consecutive_blocks(mut hir)!
	env.log_hir('MergeConsecutiveBlocks', hir)
	assert_consistent_identifiers(hir)!
	assert_terminal_successors_exist(hir)!
	enter_ssa(mut hir)!
	env.log_hir('SSA', hir)
	eliminate_redundant_phi(mut hir)!
	env.log_hir('EliminateRedundantPhi', hir)
	assert_consistent_identifiers(hir)!
	constant_propagation(mut hir)!
	env.log_hir('ConstantPropagation', hir)
	infer_types(mut hir)!
	env.log_hir('InferTypes', hir)
	if env.config.validate_hooks_usage {
		validate_hooks_usage(hir)!
	}
	if env.config.validate_capitalized_calls {
		validate_no_capitalized_calls(hir)!
	}
	optimize_props_method_calls(hir)
	env.log_hir('OptimizePropsMethodCalls', hir)
	analyse_functions(mut hir)!
	env.log_hir('AnalyseFunctions', hir)
	infer_mutation_aliasing_effects(mut hir, false)!
	env.log_hir('InferMutationAliasingEffects', hir)
	dead_code_elimination(mut hir)!
	env.log_hir('DeadCodeElimination', hir)
	prune_maybe_throws(mut hir)!
	env.log_hir('PruneMaybeThrows', hir)
	infer_mutation_aliasing_ranges(mut hir, false)!
	env.log_hir('InferMutationAliasingRanges', hir)
	validate_locals_not_reassigned_after_render(hir)!
	if env.config.assert_valid_mutable_ranges {
		assert_valid_mutable_ranges(hir)!
	}
	if env.config.validate_ref_access_during_render {
		validate_no_ref_access_in_render(hir)!
	}
	if env.config.validate_no_set_state_in_render {
		validate_no_set_state_in_render(hir)!
	}
	if env.config.validate_no_derived_computations_in_effects_exp {
		env.log_errors(validate_no_derived_computations_in_effects_exp(hir)!)
	} else if env.config.validate_no_derived_computations_in_effects {
		validate_no_derived_computations_in_effects(hir)!
	}
	if env.config.validate_no_set_state_in_effects {
		env.log_errors(validate_no_set_state_in_effects(hir)!)
	}
	if env.config.validate_no_jsx_in_try_statements {
		env.log_errors(validate_no_jsx_in_try_statement(hir))
	}
	validate_no_freezing_known_mutable_functions(hir)!
	infer_reactive_places(mut hir)!
	env.log_hir('InferReactivePlaces', hir)
	// Upstream's condition is always true: 'off' is a string that is not empty.
	validate_exhaustive_dependencies(hir)!
	rewrite_instruction_kinds_based_on_reassignment(mut hir)!
	env.log_hir('RewriteInstructionKindsBasedOnReassignment', hir)
	if env.config.validate_static_components {
		env.log_errors(validate_static_components(hir))
	}
	infer_reactive_scope_variables(mut hir)!
	env.log_hir('InferReactiveScopeVariables', hir)
	env.compile_scopes(mut hir)!
	return hir.id
}

// log_hir notes that a pass ended and, with options.trace, writes its result as the oracle does: the
// errors recorded since the last one, and the IR.
fn (mut env Environment) log_hir(name string, func &HIRFunction) {
	env.log_pass(name, fn [func] () string {
		return print_function_with_outlined(func)
	})
}

// log_reactive is log_hir for a reactive function.
fn (mut env Environment) log_reactive(name string, func &ReactiveFunction) {
	env.log_pass(name, fn [func] () string {
		return print_reactive_function_with_outlined(func)
	})
}

fn (mut env Environment) log_pass(pass string, text fn () string) {
	// PruneMaybeThrows runs twice.
	env.passes[pass]++
	name := if env.passes[pass] == 1 { pass } else { '${pass} (${env.passes[pass]})' }
	env.last_pass = name
	mut c := env.program_context
	if !c.options.trace {
		return
	}
	// An error can be recorded twice (a function called in two places): the oracle prints it once.
	mut fresh := []&Diagnostic{}
	for i in c.logged_errors .. env.errors.len {
		d := env.errors[i]
		if !env.errors[..i].any(voidptr(it) == voidptr(d)) {
			fresh << d
		}
	}
	c.logged_errors = env.errors.len
	if fresh.len > 0 {
		c.dump.write_string('@@errors ${name}\n')
		for d in fresh {
			c.dump.write_string('{${c.diagnostic_json(d)}}\n')
		}
	}
	c.dump.write_string('@@pass ${name}\n')
	c.dump.write_string(text())
	c.dump.write_string('\n')
}

fn loc_json(loc SourceLocation) string {
	if loc.is_generated() {
		return 'null'
	}
	return '[${loc.start_line},${loc.start_column},${loc.end_line},${loc.end_column}]'
}

fn (mut c ProgramContext) diagnostic_json(d &Diagnostic) string {
	if c.lines.len == 0 {
		c.lines = split_lines(c.source)
	}
	mut suggestions := []string{}
	for s in d.suggestions {
		suggestions << '{"op":${int(s.op)},"range":[${utf16_len(c.source[..s.start])},${utf16_len(c.source[..s.end])}],"text":${json_string(s.text)},"description":${json_string(s.description)}}'
	}
	return '"category":"${d.category.text()}","loc":${loc_json(d.primary_location())},"message":${json_string(d.message(c.lines, c.filename))},"suggestions":[${suggestions.join(',')}]'
}

// dump_events writes the events as the oracle does, one JSON per line.
fn (mut c ProgramContext) dump_events() {
	c.dump.write_string('@@events\n')
	for e in c.events {
		c.dump.write_string(match e.kind {
			.compile_error {
				'{"kind":"CompileError","after":"${e.detail.after}",${c.diagnostic_json(e.detail)}}\n'
			}
			.compile_success {
				'{"kind":"CompileSuccess","loc":${loc_json(e.loc)},"name":${if e.name == '' {
					'null'
				} else {
					json_string(e.name)
				}}}\n'
			}
			.compile_skip {
				'{"kind":"CompileSkip","loc":${loc_json(e.loc)},"reason":${json_string(e.reason)}}\n'
			}
			.compile_unexpected_throw {
				'{"kind":"CompileUnexpectedThrow","loc":${loc_json(e.loc)}}\n'
			}
			.pipeline_error {
				'{"kind":"PipelineError","loc":${loc_json(e.loc)},"data":${json_string(e.reason)}}\n'
			}
		})
	}
}
