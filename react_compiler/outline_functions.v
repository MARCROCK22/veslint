module react_compiler

// Ports of OutlineFunctions.ts and Transform/NameAnonymousFunctions.ts.

// outline_functions takes out the functions that use nothing of the component: a LoadGlobal of a new
// name is in their place, and env.outlined_functions has them.
fn outline_functions(func &HIRFunction, fbt_operands map[int]bool) ! {
	mut env := func.env
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			if value.kind in [.function_expression, .object_method] {
				outline_functions(value.lowered_func, fbt_operands)!
			}
			if value.kind != .function_expression {
				continue
			}
			mut lowered := value.lowered_func
			if lowered.context.len > 0 || lowered.id != '' || instr.lvalue.identifier.id in fbt_operands {
				continue
			}
			name := env.generate_globally_unique_identifier_name(lowered.name_hint)!
			lowered.id = name.value
			env.outline_function(lowered, none)
			mut changed := unsafe { instr }
			changed.value = &InstructionValue{
				kind:    .load_global
				binding: &NonLocalBinding{
					kind: .global
					name: name.value
				}
				loc:     value.loc
			}
		}
	}
}

// NamedFunction is a function expression with the name its use gives it.
@[heap]
struct NamedFunction {
	value &InstructionValue
	inner []&NamedFunction
mut:
	generated_name string // '' is null
}

// name_anonymous_functions gives the functions without a name a hint of what they are (`Component[onClick]`).
// Only with enableNameAnonymousFunctions.
fn name_anonymous_functions(func &HIRFunction) ! {
	if func.id == '' {
		return
	}
	for node in named_functions_of(func)! {
		node.set_hint('${func.id}[')
	}
}

fn (n &NamedFunction) set_hint(prefix string) {
	if n.generated_name != '' && n.value.name_hint == '' {
		name := '${prefix}${n.generated_name}]'
		mut value := unsafe { n.value }
		value.name_hint = name
		value.lowered_func.name_hint = name
	}
	own := if n.generated_name != '' {
		n.generated_name
	} else if n.value.name != '' {
		n.value.name
	} else {
		'<anonymous>'
	}
	for inner in n.inner {
		inner.set_hint('${prefix}${own} > ')
	}
}

struct FunctionNamer {
mut:
	// functions are the ones without a name yet, by the id of the value.
	functions map[int]&NamedFunction
	names     map[int]string
}

fn (mut f FunctionNamer) name(id int, generated_name string) {
	if mut node := f.functions[id] {
		if node.generated_name == '' {
			node.generated_name = generated_name
			f.functions.delete(id)
		}
	}
}

fn named_functions_of(func &HIRFunction) ![]&NamedFunction {
	mut f := FunctionNamer{}
	mut nodes := []&NamedFunction{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			id := instr.lvalue.identifier.id
			match value.kind {
				.load_global {
					f.names[id] = value.binding.name
				}
				.load_context, .load_local {
					name := value.place.identifier.name
					if name.kind == .named {
						f.names[id] = name.value
					}
					if node := f.functions[value.place.identifier.id] {
						f.functions[id] = node
					}
				}
				.property_load {
					if object := f.names[value.object.identifier.id] {
						f.names[id] = '${object}.${value.property_name.text()}'
					}
				}
				.function_expression {
					node := &NamedFunction{
						value: value
						inner: named_functions_of(value.lowered_func)!
					}
					nodes << node
					if value.name == '' {
						f.functions[id] = node
					}
				}
				.store_context, .store_local {
					name := value.lvalue.place.identifier.name
					if name.kind == .named {
						f.name(value.value.identifier.id, name.value)
					}
				}
				.call_expression, .method_call {
					callee := if value.kind == .method_call { value.property } else { value.callee }
					hook_kind := get_hook_kind(func.env, callee.identifier)!
					callee_name := if hook_kind !in [.none_, .custom] {
						hook_kind.text()
					} else {
						f.names[callee.identifier.id] or { '(anonymous)' }
					}
					count := value.args.count(it.kind == .place && it.place.identifier.id in f.functions)
					for i, arg in value.args {
						if arg.kind == .place {
							f.name(arg.place.identifier.id, if count > 1 {
								'${callee_name}(arg${i})'
							} else {
								'${callee_name}()'
							})
						}
					}
				}
				.jsx_expression {
					for attribute in value.props {
						if attribute.is_spread {
							continue
						}
						element := if isnil(value.tag) {
							value.tag_name
						} else {
							f.names[value.tag.identifier.id] or { '' }
						}
						f.name(attribute.place.identifier.id, if element == '' {
							attribute.name
						} else {
							'<${element}>.${attribute.name}'
						})
					}
				}
				else {}
			}
		}
	}
	return nodes
}
