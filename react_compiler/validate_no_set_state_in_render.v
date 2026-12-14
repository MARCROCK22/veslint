module react_compiler

// Port of ValidateNoSetStateInRender.ts: a component that always sets a state when it renders never ends.

fn validate_no_set_state_in_render(func &HIRFunction) ! {
	mut setters := map[int]bool{}
	mut env := func.env
	env.record_errors(set_state_in_render_errors(func, mut setters)!)!
}

// set_state_in_render_errors; `setters` are the functions that always set a state.
fn set_state_in_render_errors(func &HIRFunction, mut setters map[int]bool) ![]&Diagnostic {
	unconditional := compute_unconditional_blocks(func)!
	mut memo_id := no_id
	mut in_memo := false
	mut errors := []&Diagnostic{}
	for id, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.load_local {
					if value.place.identifier.id in setters {
						setters[instr.lvalue.identifier.id] = true
					}
				}
				.store_local {
					if value.value.identifier.id in setters {
						setters[value.lvalue.place.identifier.id] = true
						setters[instr.lvalue.identifier.id] = true
					}
				}
				.object_method, .function_expression {
					mut uses_setter := false
					for operand in each_instruction_value_operand(value) {
						if is_set_state_type(operand.identifier) || operand.identifier.id in setters {
							uses_setter = true
							break
						}
					}
					if uses_setter && set_state_in_render_errors(value.lowered_func, mut setters)!.len > 0 {
						setters[instr.lvalue.identifier.id] = true
					}
				}
				.start_memoize {
					if in_memo {
						return invariant_error('Unexpected nested StartMemoize instructions',
							'', value.loc)
					}
					in_memo = true
					memo_id = value.manual_memo_id
				}
				.finish_memoize {
					if !in_memo || memo_id != value.manual_memo_id {
						return invariant_error('Expected FinishMemoize to align with previous StartMemoize instruction',
							'', value.loc)
					}
					in_memo = false
				}
				.call_expression {
					callee := value.callee
					if !is_set_state_type(callee.identifier) && callee.identifier.id !in setters {
						continue
					}
					if in_memo {
						errors << new_diagnostic(
							category:    .render_set_state
							reason:      'Calling setState from useMemo may trigger an infinite loop'
							description: 'Each time the memo callback is evaluated it will change state. This can cause a memoization dependency to change, running the memo function again and causing an infinite loop. Instead of setting state in useMemo(), prefer deriving the value during render. (https://react.dev/reference/react/useState)'
						).with(callee.loc, 'Found setState() within useMemo()')
					} else if id in unconditional {
						advice := if func.env.config.enable_use_keyed_state {
							'use `const [state, setState] = useKeyedState(initialState, key)` to reset `state` when `key` changes.'
						} else {
							'store the previous value in state and update conditionally: https://react.dev/reference/react/useState#storing-information-from-previous-renders'
						}
						errors << new_diagnostic(
							category:    .render_set_state
							reason:      'Cannot call setState during render'
							description:
								'Calling setState during render may trigger an infinite loop.\n* To reset state when other state/props change, ${advice}\n' +
								'* To derive data from other state/props, compute the derived data during render without using state'
						).with(callee.loc, 'Found setState() in render')
					}
				}
				else {}
			}
		}
	}
	return errors
}
