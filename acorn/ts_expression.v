module acorn

// The expressions of @sveltejs/acorn-typescript 1.0.13 (index.ts).

const type_wrappers = ['TSNonNullExpression', 'TSAsExpression', 'TSSatisfiesExpression',
	'TSTypeAssertion']

// ts_unwrap takes the type operators off an assignment target.
fn (p &Parser) ts_unwrap(expr_ int) int {
	mut expr := expr_
	for p.type_of(expr) in type_wrappers {
		expr = p.get(expr, .expression)
	}
	return expr
}

fn (mut p Parser) ts_parse_expr_op(left int, left_start int, min_prec int, for_init ForInit) !int {
	if min_prec < 7 && !p.line_break_before() {
		is_as := p.is_contextual('as')
		if is_as || p.is_contextual('satisfies') {
			node := p.start_node_at(left_start)
			p.set_node(node, .expression, left)
			mut typ := p.ts_try_next_parse_constant_context()!
			if typ < 0 {
				typ = p.ts_next_then_parse_type()!
			}
			p.set_node(node, .type_annotation, typ)
			p.finish_node(node, if is_as { 'TSAsExpression' } else { 'TSSatisfiesExpression' })
			p.re_scan_lt_gt()
			return p.parse_expr_op(node, left_start, min_prec, for_init)!
		}
	}
	return p.base_parse_expr_op(left, left_start, min_prec, for_init)!
}

// ts_parse_type_assertion is tsParseTypeAssertion: what fails to be one is type parameters.
fn (mut p Parser) ts_parse_type_assertion() !int {
	state := p.checkpoint()
	return p.ts_try_type_assertion() or {
		p.rollback(state, err)!
		p.ts_parse_type_parameters(.const_)!
	}
}

fn (mut p Parser) ts_try_type_assertion() !int {
	node := p.start_node()
	mut typ := p.ts_try_next_parse_constant_context()!
	if typ < 0 {
		typ = p.ts_next_then_parse_type()!
	}
	p.set_node(node, .type_annotation, typ)
	p.expect(.relational)!
	p.set_node(node, .expression, p.parse_maybe_unary(mut p.no_refs, false, false, .no)!)
	return p.finish_node(node, 'TSTypeAssertion')
}

// ts_parse_generic_arrow_or_assertion is parseMaybeAssign at a `<`.
fn (mut p Parser) ts_parse_generic_arrow_or_assertion(for_init ForInit, mut refs DestructuringErrors, paren_item bool) !int {
	state := p.checkpoint()
	mut failed := false
	mut arrow_error := SyntaxError{}
	arrow := p.ts_try_generic_arrow(for_init, mut refs, paren_item) or {
		if err is SyntaxError {
			arrow_error = SyntaxError{
				pos:     err.pos
				message: err.message
			}
			failed = true
			-1
		} else {
			return err
		}
	}
	if arrow >= 0 {
		return arrow
	}
	p.restore(state)
	return p.parse_maybe_assign_origin(for_init, mut refs, paren_item) or {
		if err is Crash || !failed {
			return err
		}
		return arrow_error
	}
}

// ts_try_generic_arrow gives -1 where parseMaybeAssign aborts: the parameters are not an arrow's.
fn (mut p Parser) ts_try_generic_arrow(for_init ForInit, mut refs DestructuringErrors, paren_item bool) !int {
	type_parameters := p.ts_parse_type_parameters(.const_)!
	expr := p.parse_maybe_assign_origin(for_init, mut refs, paren_item)!
	if p.type_of(expr) != 'ArrowFunctionExpression' {
		return -1
	}
	p.nodes[expr].start = p.start_of(type_parameters)
	p.set_node(expr, .type_parameters, type_parameters)
	return expr
}

fn (mut p Parser) ts_parse_paren_item(node int) !int {
	start := p.start
	if p.eat(.question)! {
		p.set_flag(node, .optional, true)
		p.nodes[node].end = p.last_tok_end
	}
	if p.typ != .colon {
		return node
	}
	cast := p.start_node_at(start)
	p.set_node(cast, .expression, node)
	p.set_node(cast, .type_annotation, p.ts_parse_type_annotation()!)
	return p.finish_node(cast, 'TSTypeCastExpression')
}

fn (mut p Parser) type_cast_to_parameter(node int) int {
	expression := p.get(node, .expression)
	annotation := p.get(node, .type_annotation)
	p.set_node(expression, .type_annotation, annotation)
	p.nodes[expression].end = p.end_of(annotation)
	return expression
}

fn (p &Parser) is_assignable(node int, is_binding bool) bool {
	match p.type_of(node) {
		'TSTypeCastExpression' {
			return p.is_assignable(p.get(node, .expression), is_binding)
		}
		'TSParameterProperty', 'Identifier', 'ObjectPattern', 'ArrayPattern', 'AssignmentPattern',
		'RestElement' {
			return true
		}
		'ObjectExpression' {
			properties := p.list(node, .properties)
			for i, prop in properties {
				if (i < properties.len - 1 && p.type_of(prop) == 'SpreadElement')
					|| !p.is_assignable(prop, false) {
					return false
				}
			}
			return true
		}
		'Property' {
			return p.is_assignable(p.get(node, .value), false)
		}
		'SpreadElement' {
			return p.is_assignable(p.get(node, .argument), false)
		}
		'ArrayExpression' {
			for element in p.list(node, .elements) {
				if element >= 0 && !p.is_assignable(element, false) {
					return false
				}
			}
			return true
		}
		'AssignmentExpression' {
			return p.text(node, .operator) == '='
		}
		'ParenthesizedExpression' {
			return p.is_assignable(p.get(node, .expression), false)
		}
		'MemberExpression' {
			return !is_binding
		}
		else {
			return false
		}
	}
}

// ts_to_assignable is toAssignable: `preserve` is preserveTypeScriptWrapper.
fn (mut p Parser) ts_to_assignable(node int, is_binding bool, refs DestructuringErrors, preserve bool) !int {
	typ := p.type_of(node)
	if typ in type_wrappers || (typ == 'ParenthesizedExpression'
		&& (p.type_of(p.get(node, .expression)) in type_wrappers
			|| p.type_of(p.get(node, .expression)) == 'ParenthesizedExpression')) {
		if typ != 'ParenthesizedExpression' && !is_binding {
			return p.error_at(p.start_of(node), 'Unexpected type cast in parameter position.')
		}
		expression := p.ts_to_assignable(p.get(node, .expression), is_binding, refs, preserve)!
		if preserve {
			p.set_node(node, .expression, expression)
			return node
		}
		return expression
	}
	if typ == 'MemberExpression' {
		return node
	}
	if typ == 'TSTypeCastExpression' {
		return p.type_cast_to_parameter(node)
	}
	if typ == 'AssignmentExpression' && !is_binding {
		left := p.get(node, .left)
		if p.type_of(left) == 'TSTypeCastExpression' {
			p.set_node(node, .left, p.type_cast_to_parameter(left))
		}
	}
	return p.base_to_assignable(node, is_binding, refs)!
}

// ts_try_return_type is the tryParse of shouldParseArrow and shouldParseAsyncArrow: the return type before
// an arrow, -1 when no arrow follows it, -2 when it is not a type.
fn (mut p Parser) ts_try_return_type() !int {
	state := p.checkpoint()
	typ := p.ts_parse_type_or_type_predicate_annotation(.colon) or {
		p.rollback(state, err)!
		return -2
	}
	if p.can_insert_semicolon() || p.typ != .arrow {
		p.restore(state)
		return -1
	}
	return typ
}

fn (mut p Parser) ts_should_parse_arrow(expr_list []int) !bool {
	if p.typ == .colon {
		for expr in expr_list {
			if !p.is_assignable(expr, true) {
				p.arrow_return_type = -1
				return false
			}
		}
		typ := p.ts_try_return_type()!
		if typ == -1 {
			p.arrow_return_type = -1
			return false
		}
		if typ >= 0 {
			p.arrow_return_type = typ
		}
	} else if p.can_insert_semicolon() {
		p.arrow_return_type = -1
		return false
	}
	if p.typ != .arrow {
		p.arrow_return_type = -1
		return false
	}
	return true
}

fn (mut p Parser) ts_should_parse_async_arrow() !bool {
	typ := p.ts_try_return_type()!
	if typ == -1 {
		p.async_arrow_return_type = -1
	}
	if typ < 0 {
		return false
	}
	p.async_arrow_return_type = typ
	return !p.can_insert_semicolon() && p.eat(.arrow)!
}

// ts_parse_type_arguments_subscript is what parseSubscript does at a `<` (-1: it is an operator).
fn (mut p Parser) ts_parse_type_arguments_subscript(base int, start int, no_calls bool, is_optional_call bool, optional_chained bool, for_init ForInit) !int {
	state := p.checkpoint()
	p.missing_paren = false
	result := p.ts_try_type_arguments_subscript(base, start, no_calls, is_optional_call, optional_chained,
		for_init) or {
		p.rollback(state, err)!
		return -1
	}
	if result < 0 {
		p.restore(state)
		return -1
	}
	if p.missing_paren {
		// acorn-typescript raises this at a line and column, which are no position.
		return p.unexpected_at(no_pos)
	}
	if p.type_of(result) == 'TSInstantiationExpression' && (p.typ == .dot
		|| (p.typ == .question_dot && p.lookahead_char_code() != int(`(`))) {
		return p.error_at(p.start, 'Invalid property access after an instantiation expression. You can either wrap the instantiation expression in parentheses, or delete the type arguments.')
	}
	return result
}

fn (mut p Parser) ts_try_type_arguments_subscript(base int, start int, no_calls bool, is_optional_call bool, optional_chained bool, for_init ForInit) !int {
	if !no_calls && p.type_of(base) == 'Identifier' && p.name_of(base) == 'async'
		&& p.last_tok_end == p.end_of(base) && !p.can_insert_semicolon()
		&& p.end_of(base) - p.start_of(base) == 5 && p.start_of(base) == p.potential_arrow_at {
		arrow := p.ts_try_generic_async_arrow_function(start, for_init)!
		if arrow >= 0 {
			return arrow
		}
	}
	type_arguments := p.ts_parse_type_arguments_in_expression()!
	if type_arguments < 0 {
		return base
	}
	if is_optional_call && p.typ != .paren_l {
		p.missing_paren = true
		return base
	}
	if p.typ == .invalid_template || p.typ == .back_quote {
		node := p.start_node_at(start)
		p.set_node(node, .tag, base)
		p.set_node(node, .quasi, p.parse_template(true)!)
		if optional_chained {
			return p.error_at(start, 'Tagged Template Literals are not allowed in optionalChain.')
		}
		p.set_node(node, .type_arguments, type_arguments)
		return p.finish_node(node, 'TaggedTemplateExpression')
	}
	if !no_calls && p.eat(.paren_l)! {
		mut refs := DestructuringErrors{}
		node := p.start_node_at(start)
		p.set_node(node, .callee, base)
		args := p.parse_expr_list(.paren_r, true, false, mut refs)!
		for argument in args {
			if p.type_of(argument) == 'TSTypeCastExpression' {
				return p.error_at(p.start_of(p.get(argument, .type_annotation)), 'Did not expect a type annotation here.')
			}
		}
		p.set_list(node, .arguments, args)
		p.set_node(node, .type_arguments, type_arguments)
		if optional_chained {
			p.set_flag(node, .optional, is_optional_call)
		}
		p.check_expression_errors(refs)!
		return p.finish_node(node, 'CallExpression')
	}
	if p.ts_match_right_relational() || p.typ == .bit_shift || (p.typ != .paren_l
		&& p.typ.info().starts_expr && !p.line_break_before()) {
		return -1
	}
	node := p.start_node_at(start)
	p.set_node(node, .expression, base)
	p.set_node(node, .type_arguments, type_arguments)
	return p.finish_node(node, 'TSInstantiationExpression')
}

// ts_try_generic_async_arrow_function is tsTryParseGenericAsyncArrowFunction (-1: undefined).
fn (mut p Parser) ts_try_generic_async_arrow_function(start int, for_init ForInit) !int {
	if !p.ts_match_left_relational() {
		return -1
	}
	old_maybe_in_arrow_params := p.maybe_in_arrow_params
	p.maybe_in_arrow_params = true
	state := p.checkpoint()
	node := p.ts_generic_async_arrow_head(start) or {
		p.rollback(state, err)!
		-1
	}
	p.maybe_in_arrow_params = old_maybe_in_arrow_params
	if node < 0 {
		return -1
	}
	return p.parse_arrow_expression(node, p.list(node, .params), true, for_init)!
}

fn (mut p Parser) ts_generic_async_arrow_head(start int) !int {
	node := p.start_node_at(start)
	p.set_node(node, .type_parameters, p.ts_parse_type_parameters(.const_)!)
	p.base_parse_function_params(node)!
	if p.typ == .colon {
		p.set_node(node, .return_type, p.ts_parse_type_or_type_predicate_annotation(.colon)!)
	}
	p.expect(.arrow)!
	return node
}
