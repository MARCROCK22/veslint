module acorn

// acorn 8.19.2's lval.js.

const strict_bind_words = ['enum', 'await', 'implements', 'interface', 'let', 'package', 'private',
	'protected', 'public', 'static', 'yield', 'eval', 'arguments']

fn (p &Parser) is_reserved_strict_bind(name string) bool {
	return if p.strict { name in strict_bind_words } else { false }
}

fn (mut p Parser) to_assignable(node int, is_binding bool, refs DestructuringErrors) !int {
	if p.ts {
		return p.ts_to_assignable(node, is_binding, refs, false)!
	}
	return p.base_to_assignable(node, is_binding, refs)!
}

fn (mut p Parser) base_to_assignable(node int, is_binding bool, refs DestructuringErrors) !int {
	if node < 0 {
		p.check_pattern_errors(refs, true)!
		return node
	}
	match p.type_of(node) {
		'Identifier' {
			if p.in_async() && p.name_of(node) == 'await' {
				return p.error_at(p.start_of(node), "Cannot use 'await' as identifier inside an async function")
			}
		}
		'ObjectPattern', 'ArrayPattern', 'AssignmentPattern', 'RestElement' {}
		'ObjectExpression' {
			p.nodes[node].typ = 'ObjectPattern'
			p.check_pattern_errors(refs, true)!
			for prop in p.list(node, .properties) {
				p.to_assignable(prop, is_binding, p.no_refs)!
				// Early error:
				//   AssignmentRestProperty[Yield, Await] :
				//     `...` DestructuringAssignmentTarget[Yield, Await]
				if p.type_of(prop) == 'RestElement' {
					argument := p.get(prop, .argument)
					if p.type_of(argument) in ['ArrayPattern', 'ObjectPattern'] {
						return p.unexpected_at(p.start_of(argument))
					}
				}
			}
		}
		'Property' {
			if p.text(node, .kind) != 'init' {
				return p.error_at(p.start_of(p.get(node, .key)), "Object pattern can't contain getter or setter")
			}
			p.to_assignable(p.get(node, .value), is_binding, p.no_refs)!
		}
		'ArrayExpression' {
			p.nodes[node].typ = 'ArrayPattern'
			p.check_pattern_errors(refs, true)!
			p.set_list(node, .elements, p.to_assignable_list(p.list(node, .elements), is_binding)!)
		}
		'SpreadElement' {
			p.nodes[node].typ = 'RestElement'
			argument := p.get(node, .argument)
			p.to_assignable(argument, is_binding, p.no_refs)!
			if p.type_of(argument) == 'AssignmentPattern' {
				return p.error_at(p.start_of(argument), 'Rest elements cannot have a default value')
			}
		}
		'AssignmentExpression' {
			left := p.get(node, .left)
			if p.text(node, .operator) != '=' {
				return p.error_at(p.end_of(left), "Only '=' operator can be used for specifying default value.")
			}
			p.nodes[node].typ = 'AssignmentPattern'
			p.remove(node, .operator)
			p.to_assignable(left, is_binding, p.no_refs)!
		}
		'ParenthesizedExpression' {
			p.to_assignable(p.get(node, .expression), is_binding, refs)!
		}
		'ChainExpression' {
			return p.error_at(p.start_of(node), 'Optional chaining cannot appear in left-hand side')
		}
		else {
			if p.type_of(node) != 'MemberExpression' || is_binding {
				return p.error_at(p.start_of(node), 'Assigning to rvalue')
			}
		}
	}
	return node
}

fn (mut p Parser) to_assignable_list(list []int, is_binding bool) ![]int {
	mut result := list.clone()
	for i, elt in result {
		if p.type_of(elt) == 'TSTypeCastExpression' {
			result[i] = p.type_cast_to_parameter(elt)
		}
	}
	for elt in result {
		if elt >= 0 {
			p.to_assignable(elt, is_binding, p.no_refs)!
		}
	}
	return result
}

fn (mut p Parser) parse_spread(mut refs DestructuringErrors) !int {
	node := p.start_node()
	p.next(false)!
	p.set_node(node, .argument, p.parse_maybe_assign(.no, mut refs, false)!)
	return p.finish_node(node, 'SpreadElement')
}

fn (mut p Parser) parse_rest_binding() !int {
	node := p.start_node()
	p.next(false)!
	p.set_node(node, .argument, p.parse_binding_atom()!)
	return p.finish_node(node, 'RestElement')
}

fn (mut p Parser) parse_binding_atom() !int {
	if p.ts && p.typ == .k_this {
		return p.parse_ident(true)!
	}
	if p.typ == .bracket_l {
		node := p.start_node()
		p.next(false)!
		p.set_list(node, .elements, p.parse_binding_list(.bracket_r, true, true, false)!)
		return p.finish_node(node, 'ArrayPattern')
	}
	if p.typ == .brace_l {
		return p.parse_obj(true, mut p.no_refs)!
	}
	return p.parse_ident(false)!
}

fn (mut p Parser) parse_binding_list(close TT, allow_empty bool, allow_trailing_comma bool, allow_modifiers bool) ![]int {
	mut elts := []int{}
	mut first := true
	for !p.eat(close)! {
		if first {
			first = false
		} else {
			p.expect(.comma)!
		}
		if allow_empty && p.typ == .comma {
			elts << -1
		} else if allow_trailing_comma && p.after_trailing_comma(close, false)! {
			break
		} else if p.typ == .ellipsis {
			rest := p.parse_rest_binding()!
			if p.ts {
				p.ts_parse_binding_list_item(rest)!
			}
			elts << rest
			if p.typ == .comma {
				p.raise_rest_comma(p.start)!
			}
			p.expect(close)!
			break
		} else if p.ts {
			elts << p.ts_parse_assignable_list_item(allow_modifiers)!
		} else {
			elts << p.parse_maybe_default(p.start, -1)!
		}
	}
	return elts
}

fn (mut p Parser) parse_maybe_default(start int, left_ int) !int {
	mut left := left_
	if left < 0 {
		left = p.parse_binding_atom()!
	}
	if !p.eat(.eq)! {
		// acorn-typescript: a type after the default value.
		annotation := p.get(left, .type_annotation)
		if annotation >= 0 && p.type_of(left) == 'AssignmentPattern'
			&& p.start_of(p.get(left, .right)) < p.start_of(annotation) {
			return p.error_at(p.start_of(annotation), 'Type annotations must come before default assignments, e.g. instead of `age = 25: number` use `age: number = 25`.')
		}
		return left
	}
	node := p.start_node_at(start)
	p.set_node(node, .left, left)
	p.set_node(node, .right, p.parse_assign(.no)!)
	return p.finish_node(node, 'AssignmentPattern')
}

fn (mut p Parser) check_lval_simple(expr_ int, binding int, mut clashes NameHash) ! {
	expr := if p.ts { p.ts_unwrap(expr_) } else { expr_ }
	is_bind := binding != bind_none
	start := p.start_of(expr)
	match p.type_of(expr) {
		'Identifier' {
			name := p.name_of(expr)
			if p.is_reserved_strict_bind(name) {
				return p.error_at(start, (if is_bind { 'Binding ' } else { 'Assigning to ' }) + name +
					' in strict mode')
			}
			if is_bind {
				if binding == bind_lexical && name == 'let' {
					return p.error_at(start, 'let is disallowed as a lexically bound name')
				}
				if clashes.active {
					if name in clashes.names {
						return p.error_at(start, 'Argument name clash')
					}
					clashes.names << name
				}
				if binding != bind_outside {
					p.declare_name(name, binding, start)!
				}
			}
		}
		'ChainExpression' {
			return p.error_at(start, 'Optional chaining cannot appear in left-hand side')
		}
		'MemberExpression' {
			if is_bind {
				return p.error_at(start, 'Binding member expression')
			}
		}
		'ParenthesizedExpression' {
			if is_bind {
				return p.error_at(start, 'Binding parenthesized expression')
			}
			p.check_lval_simple(p.get(expr, .expression), binding, mut clashes)!
		}
		else {
			return p.error_at(start, (if is_bind { 'Binding' } else { 'Assigning to' }) + ' rvalue')
		}
	}
}

fn (mut p Parser) check_lval_pattern(expr int, binding int, mut clashes NameHash) ! {
	match p.type_of(expr) {
		'ObjectPattern' {
			for prop in p.list(expr, .properties) {
				p.check_lval_inner_pattern(prop, binding, mut clashes)!
			}
		}
		'ArrayPattern' {
			for elem in p.list(expr, .elements) {
				if elem >= 0 {
					p.check_lval_inner_pattern(elem, binding, mut clashes)!
				}
			}
		}
		else {
			p.check_lval_simple(expr, binding, mut clashes)!
		}
	}
}

fn (mut p Parser) check_lval_inner_pattern(expr_ int, binding int, mut clashes NameHash) ! {
	mut expr := expr_
	for p.type_of(expr) == 'TSParameterProperty' {
		expr = p.get(expr, .parameter)
	}
	match p.type_of(expr) {
		'Property' {
			p.check_lval_inner_pattern(p.get(expr, .value), binding, mut clashes)!
		}
		'AssignmentPattern' {
			p.check_lval_pattern(p.get(expr, .left), binding, mut clashes)!
		}
		'RestElement' {
			p.check_lval_pattern(p.get(expr, .argument), binding, mut clashes)!
		}
		else {
			p.check_lval_pattern(expr, binding, mut clashes)!
		}
	}
}
