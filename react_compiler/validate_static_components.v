module react_compiler

// Port of ValidateStaticComponents.ts: a component that is created during the render loses its state.

fn validate_static_components(func &HIRFunction) []&Diagnostic {
	mut errors := []&Diagnostic{}
	mut dynamic := map[int]SourceLocation{}
	for _, block in func.body.blocks {
		for phi in block.phis {
			for _, operand in phi.operands {
				if loc := dynamic[operand.identifier.id] {
					dynamic[phi.place.identifier.id] = loc
					break
				}
			}
		}
		for instr in block.instructions {
			id := instr.lvalue.identifier.id
			value := instr.value
			match value.kind {
				.function_expression, .new_expression, .method_call, .call_expression {
					dynamic[id] = value.loc
				}
				.load_local {
					if loc := dynamic[value.place.identifier.id] {
						dynamic[id] = loc
					}
				}
				.store_local {
					if loc := dynamic[value.value.identifier.id] {
						dynamic[id] = loc
						dynamic[value.lvalue.place.identifier.id] = loc
					}
				}
				.jsx_expression {
					if isnil(value.tag) {
						continue
					}
					if loc := dynamic[value.tag.identifier.id] {
						errors << new_diagnostic(
							category:    .static_components
							reason:      'Cannot create components during render'
							description: 'Components created during render will reset their state each time they are created. Declare components outside of render'
						).with(value.tag.loc, 'This component is created during render').with(loc,
							'The component is created during render here')
					}
				}
				else {}
			}
		}
	}
	return errors
}
