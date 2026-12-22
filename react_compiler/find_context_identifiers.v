module react_compiler

// Port of FindContextIdentifiers.ts: the variables that a nested function reassigns, or that it reads
// and somebody reassigns. They are the "context" variables: their value is in a box that several
// functions share.

struct IdentifierInfo {
mut:
	reassigned             bool
	reassigned_by_inner_fn bool
	referenced_by_inner_fn bool
}

struct ContextFinder {
mut:
	current_fn  []&Node
	identifiers map[voidptr]IdentifierInfo
}

// find_context_identifiers gives the Identifier nodes of those bindings.
fn find_context_identifiers(func &Node) !map[voidptr]bool {
	mut f := ContextFinder{}
	f.children(func)!
	mut result := map[voidptr]bool{}
	for id, info in f.identifiers {
		if info.reassigned_by_inner_fn || (info.reassigned && info.referenced_by_inner_fn) {
			result[id] = true
		}
	}
	return result
}

fn (mut f ContextFinder) children(node &Node) ! {
	for p in node.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					f.visit(item)!
				}
			}
		} else if !isnil(p.node) {
			f.visit(p.node)!
		}
	}
}

fn (mut f ContextFinder) visit(node &Node) ! {
	match node.typ {
		.function_declaration, .function_expression, .arrow_function_expression, .object_method {
			f.current_fn << node
			f.children(node)!
			f.current_fn.pop()
			return
		}
		.assignment_expression {
			left := unsafe { node.get(.left) }
			if !left.is(.l_val) {
				return todo_error('Unsupported syntax on the left side of an AssignmentExpression',
					'Expected an LVal, got: ${left.typ.name()}', left.loc)
			}
			f.assignment(left)!
		}
		.update_expression {
			argument := unsafe { node.get(.argument) }
			if argument.is(.l_val) {
				f.assignment(argument)!
			}
		}
		.identifier {
			if node.is_referenced_identifier() {
				binding := unsafe { node.scope_of().get_binding(node.name) }
				if !isnil(binding) {
					mut info := f.identifiers[voidptr(binding.identifier)] or { IdentifierInfo{} }
					if f.is_outer(node.name, binding) {
						info.referenced_by_inner_fn = true
					}
					f.identifiers[voidptr(binding.identifier)] = info
				}
			}
		}
		else {}
	}
	f.children(node)!
}

// is_outer: the binding is the one the name has out of the innermost nested function.
fn (f &ContextFinder) is_outer(name string, binding &Binding) bool {
	if f.current_fn.len == 0 {
		return false
	}
	parent := unsafe { f.current_fn.last().scope.parent() }
	above := unsafe { parent.get_binding(name) }
	return voidptr(above) == voidptr(binding)
}

fn (mut f ContextFinder) assignment(target &Node) ! {
	match target.typ {
		.identifier {
			binding := unsafe { target.scope_of().get_binding(target.name) }
			if isnil(binding) {
				return
			}
			mut info := f.identifiers[voidptr(binding.identifier)] or { IdentifierInfo{} }
			info.reassigned = true
			if f.is_outer(target.name, binding) {
				info.reassigned_by_inner_fn = true
			}
			f.identifiers[voidptr(binding.identifier)] = info
		}
		.array_pattern {
			for element in target.list(.elements) {
				if !isnil(element) {
					f.assignment(element)!
				}
			}
		}
		.object_pattern {
			for property in target.list(.properties) {
				if property.typ == .object_property {
					value := unsafe { property.get(.value) }
					if !value.is(.l_val) {
						return invariant_error('[FindContextIdentifiers] Expected object property value to be an LVal, got: ${value.typ.name()}',
							'', value.loc)
					}
					f.assignment(value)!
				} else if property.typ == .rest_element {
					f.assignment(property)!
				} else {
					return invariant_error('[FindContextIdentifiers] Invalid assumptions for babel types.',
						'', property.loc)
				}
			}
		}
		.assignment_pattern {
			f.assignment(unsafe { target.get(.left) })!
		}
		.rest_element {
			f.assignment(unsafe { target.get(.argument) })!
		}
		.member_expression {}
		else {
			return todo_error('[FindContextIdentifiers] Cannot handle Object destructuring assignment target ${target.typ.name()}',
				'', target.loc)
		}
	}
}
