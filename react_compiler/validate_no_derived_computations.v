module react_compiler

// Port of ValidateNoDerivedComputationsInEffects.ts: an effect that only computes a state from its
// dependencies is not needed: the render can compute it.

fn validate_no_derived_computations_in_effects(func &HIRFunction) ! {
	mut arrays := map[int]&InstructionValue{}
	mut functions := map[int]&InstructionValue{}
	mut locals := map[int]int{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			id := instr.lvalue.identifier.id
			value := instr.value
			match value.kind {
				.load_local {
					locals[id] = value.place.identifier.id
				}
				.array_expression {
					arrays[id] = value
				}
				.function_expression {
					functions[id] = value
				}
				.call_expression, .method_call {
					callee := if value.kind == .call_expression {
						value.callee
					} else {
						value.property
					}
					if !is_use_effect_hook_type(callee.identifier) || value.args.len != 2
						|| value.args.any(it.kind != .place) {
						continue
					}
					effect := functions[value.args[0].place.identifier.id] or { continue }
					deps := arrays[value.args[1].place.identifier.id] or { continue }
					if deps.elements.len == 0 || deps.elements.any(it.kind != .place) {
						continue
					}
					mut ids := []int{cap: deps.elements.len}
					for element in deps.elements {
						dep := element.place.identifier.id
						ids << locals[dep] or { dep }
					}
					validate_derived_effect(effect.lowered_func, ids)!
				}
				else {}
			}
		}
	}
}

fn validate_derived_effect(func &HIRFunction, deps []int) ! {
	// The function reads its dependencies and setters, and nothing else.
	for operand in func.context {
		if !is_set_state_type(operand.identifier) && operand.identifier.id !in deps {
			return
		}
	}
	for dep in deps {
		if !func.context.any(it.identifier.id == dep) {
			return
		}
	}
	mut seen := map[int]bool{}
	mut values := map[int][]int{} // the dependencies every value comes from
	for dep in deps {
		values[dep] = [dep]
	}
	mut locations := []SourceLocation{}
	for id, block in func.body.blocks {
		if block.preds.any(it !in seen) {
			return // a loop
		}
		for phi in block.phis {
			from := sources_of(phi.operands.values(), values)
			if from.len > 0 {
				values[phi.place.identifier.id] = from
			}
		}
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.primitive, .jsx_text, .load_global {}
				.load_local {
					if from := values[value.place.identifier.id] {
						values[instr.lvalue.identifier.id] = from
					}
				}
				.computed_load, .property_load, .binary_expression, .template_literal,
				.call_expression, .method_call {
					from := sources_of(each_instruction_value_operand(value), values)
					if from.len > 0 {
						values[instr.lvalue.identifier.id] = from
					}
					if value.kind == .call_expression && is_set_state_type(value.callee.identifier)
						&& value.args.len == 1 && value.args[0].kind == .place {
						set := values[value.args[0].place.identifier.id] or { return }
						if set.len != deps.len {
							return
						}
						locations << value.callee.loc
					}
				}
				else {
					return
				}
			}
		}
		for operand in each_terminal_operand(block.terminal) {
			if operand.identifier.id in values {
				return
			}
		}
		seen[id] = true
	}
	mut env := func.env
	for loc in locations {
		env.record_error(new_error_detail(
			category: .effect_derivations_of_state
			reason:   'Values derived from props and state should be calculated during render, not in an effect. (https://react.dev/learn/you-might-not-need-an-effect#updating-state-based-on-props-or-state)'
			loc:      loc
		))!
	}
}

// sources_of are the dependencies of the places, each one once.
fn sources_of(places []&Place, values map[int][]int) []int {
	mut sources := []int{}
	for place in places {
		for source in values[place.identifier.id] or { continue } {
			if source !in sources {
				sources << source
			}
		}
	}
	return sources
}
