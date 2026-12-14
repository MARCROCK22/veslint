module react_compiler

// Port of ValidateUseMemo.ts: what the callbacks of useMemo() may be. The rules `use-memo` and
// `void-use-memo` report it.

fn validate_use_memo(func &HIRFunction) ! {
	mut env := func.env
	mut void_memo_errors := []&Diagnostic{}
	mut use_memos := map[int]bool{}
	mut react := map[int]bool{}
	mut functions := map[int]&InstructionValue{}
	mut unused := map[int]SourceLocation{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			lvalue := instr.lvalue.identifier.id
			if unused.len != 0 {
				for operand in each_instruction_value_operand(value) {
					unused.delete(operand.identifier.id)
				}
			}
			match value.kind {
				.load_global {
					if value.binding.name == 'useMemo' {
						use_memos[lvalue] = true
					} else if value.binding.name == 'React' {
						react[lvalue] = true
					}
				}
				.property_load {
					if value.object.identifier.id in react && value.property_name.is_str('useMemo') {
						use_memos[lvalue] = true
					}
				}
				.function_expression {
					functions[lvalue] = value
				}
				.method_call, .call_expression {
					callee := if value.kind == .call_expression {
						value.callee
					} else {
						value.property
					}
					if callee.identifier.id !in use_memos || value.args.len == 0
						|| value.args[0].kind != .place {
						continue
					}
					body := functions[value.args[0].place.identifier.id] or { continue }
					callback := body.lowered_func
					if callback.params.len > 0 {
						env.record_error(new_diagnostic(
							category:    .use_memo
							reason:      'useMemo() callbacks may not accept parameters'
							description: 'useMemo() callbacks are called by React to cache calculations across re-renders. They should not take parameters. Instead, directly reference the props, state, or local variables needed for the computation'
						).with(callback.params[0].place.loc, 'Callbacks with parameters are not supported'))!
					}
					if callback.async || callback.generator {
						env.record_error(new_diagnostic(
							category:    .use_memo
							reason:      'useMemo() callbacks may not be async or generator functions'
							description: 'useMemo() callbacks are called once and must synchronously return a value'
						).with(body.loc, 'Async and generator functions are not supported'))!
					}
					validate_no_context_variable_assignment(callback, mut env)!
					if env.config.validate_no_void_use_memo {
						if has_non_void_return(callback) {
							unused[lvalue] = callee.loc
						} else {
							void_memo_errors << new_diagnostic(
								category:    .void_use_memo
								reason:      'useMemo() callbacks must return a value'
								description: "This useMemo() callback doesn't return a value. useMemo() is for computing and caching values, not for arbitrary side effects"
							).with(body.loc, 'useMemo() callbacks must return a value')
						}
					}
				}
				else {}
			}
		}
		if unused.len != 0 {
			for operand in each_terminal_operand(block.terminal) {
				unused.delete(operand.identifier.id)
			}
		}
	}
	for _, loc in unused {
		void_memo_errors << new_diagnostic(
			category:    .void_use_memo
			reason:      'useMemo() result is unused'
			description: 'This useMemo() value is unused. useMemo() is for computing and caching values, not for arbitrary side effects'
		).with(loc, 'useMemo() result is unused')
	}
	env.log_errors(void_memo_errors)
}

fn validate_no_context_variable_assignment(func &HIRFunction, mut env Environment) ! {
	context := func.context.map(it.identifier.id)
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			if value.kind == .store_context && value.lvalue.place.identifier.id in context {
				env.record_error(new_diagnostic(
					category:    .use_memo
					reason:      'useMemo() callbacks may not reassign variables declared outside of the callback'
					description: 'useMemo() callbacks must be pure functions and cannot reassign variables defined outside of the callback function'
				).with(value.lvalue.place.loc, 'Cannot reassign variable'))!
			}
		}
	}
}

fn has_non_void_return(func &HIRFunction) bool {
	for _, block in func.body.blocks {
		if block.terminal.kind == .return_ && block.terminal.return_variant != .void {
			return true
		}
	}
	return false
}
