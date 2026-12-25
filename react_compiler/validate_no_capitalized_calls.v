module react_compiler

import jsregexp

// Port of ValidateNoCapitalizedCalls.ts, for the rule `capitalized-calls`.

fn validate_no_capitalized_calls(func &HIRFunction) ! {
	mut env := func.env
	mut globals := map[int]string{}
	mut properties := map[int]string{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.load_global {
					name := value.binding.name
					if is_capitalized(name) && jsregexp.upper_case(name) != name
						&& name !in env.shapes.globals
						&& name !in env.config.capitalized_calls_allowed {
						globals[instr.lvalue.identifier.id] = name
					}
				}
				.call_expression {
					if name := globals[value.callee.identifier.id] {
						env.record_capitalized_call(name, value.loc)!
					}
				}
				.property_load {
					if !value.property_name.is_number && is_capitalized(value.property_name.str) {
						properties[instr.lvalue.identifier.id] = value.property_name.str
					}
				}
				.method_call {
					if name := properties[value.property.identifier.id] {
						env.record_capitalized_call(name, value.loc)!
					}
				}
				else {}
			}
		}
	}
}

fn is_capitalized(name string) bool {
	return name != '' && name[0] >= `A` && name[0] <= `Z`
}

fn (mut env Environment) record_capitalized_call(name string, loc SourceLocation) ! {
	env.record_error(new_error_detail(
		category:    .capitalized_calls
		reason:      'Capitalized functions are reserved for components, which must be invoked with JSX. If this is a component, render it with JSX. Otherwise, ensure that it has no hook calls and rename it to begin with a lowercase letter. Alternatively, if you know for a fact that this function is not a component, you can allowlist it via the compiler config'
		description: '${name} may be a component'
		loc:         loc
	))!
}
