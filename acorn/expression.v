module acorn

// acorn 8.19.2's expression.js.

// parse_assign is parseMaybeAssign(forInit) without the other arguments.
fn (mut p Parser) parse_assign(for_init ForInit) !int {
	return p.parse_maybe_assign(for_init, mut p.no_refs, false)!
}

fn (mut p Parser) check_prop_clash(prop int, has_proto bool, mut refs DestructuringErrors) !bool {
	if p.type_of(prop) == 'SpreadElement' || p.flag(prop, .computed) || p.flag(prop, .method)
		|| p.flag(prop, .shorthand) {
		return has_proto
	}
	key := p.get(prop, .key)
	if p.text(prop, .kind) != 'init' || p.export_name(key) != '__proto__' {
		return has_proto
	}
	if has_proto {
		if refs.absent {
			return p.error_at(p.start_of(key), 'Redefinition of __proto__ property')
		}
		if refs.double_proto < 0 {
			refs.double_proto = p.start_of(key)
		}
	}
	return true
}

fn (mut p Parser) parse_expression(for_init ForInit, mut refs DestructuringErrors) !int {
	start := p.start
	expr := p.parse_maybe_assign(for_init, mut refs, false)!
	if p.typ == .comma {
		node := p.start_node_at(start)
		mut expressions := [expr]
		for p.eat(.comma)! {
			expressions << p.parse_maybe_assign(for_init, mut refs, false)!
		}
		p.set_list(node, .expressions, expressions)
		return p.finish_node(node, 'SequenceExpression')
	}
	return expr
}

// parse_maybe_assign: `paren_item` is parseParenItem as the afterLeftParse argument.
fn (mut p Parser) parse_maybe_assign(for_init ForInit, mut refs DestructuringErrors, paren_item bool) !int {
	if p.ts && p.ts_match_left_relational() {
		return p.ts_parse_generic_arrow_or_assertion(for_init, mut refs, paren_item)!
	}
	return p.parse_maybe_assign_origin(for_init, mut refs, paren_item)!
}

fn (mut p Parser) parse_maybe_assign_origin(for_init ForInit, mut refs DestructuringErrors, paren_item bool) !int {
	if p.is_contextual('yield') {
		if p.in_generator() {
			return p.parse_yield(for_init)!
		}
		p.expr_allowed = false
	}
	if refs.absent {
		mut own := DestructuringErrors{}
		return p.parse_maybe_assign_with(for_init, mut own, true, paren_item)!
	}
	return p.parse_maybe_assign_with(for_init, mut refs, false, paren_item)!
}

fn (mut p Parser) parse_maybe_assign_with(for_init ForInit, mut refs DestructuringErrors, own bool, paren_item bool) !int {
	old_paren_assign := refs.parenthesized_assign
	old_trailing_comma := refs.trailing_comma
	old_double_proto := refs.double_proto
	refs.parenthesized_assign = -1
	refs.trailing_comma = -1
	start := p.start
	if p.typ == .paren_l || token_is_identifier(p.typ) {
		p.potential_arrow_at = p.start
		p.potential_arrow_in_for_await = for_init == .await_
	}
	mut left := p.parse_maybe_conditional(for_init, mut refs)!
	if paren_item && p.ts {
		left = p.ts_parse_paren_item(left)!
	}
	if p.typ.info().is_assign {
		node := p.start_node_at(start)
		p.set_str(node, .operator, p.value.s)
		if p.typ == .eq {
			left = if p.ts {
				p.ts_to_assignable(left, true, refs, true)!
			} else {
				p.to_assignable(left, false, refs)!
			}
		}
		if p.ts {
			if !own {
				refs.parenthesized_assign = -1
				refs.trailing_comma = -1
				refs.double_proto = -1
			}
			if refs.shorthand_assign >= p.start_of(left) {
				refs.shorthand_assign = -1
			}
		} else if !own {
			refs.parenthesized_assign = -1
			refs.trailing_comma = -1
			if refs.shorthand_assign >= p.start_of(left) {
				refs.shorthand_assign = -1
			}
			if refs.double_proto >= p.start_of(left) {
				refs.double_proto = -1
			}
		}
		if !p.maybe_in_arrow_params {
			if p.typ == .eq {
				p.check_lval_pattern(left, bind_none, mut p.no_clashes)!
			} else {
				p.check_lval_simple(left, bind_none, mut p.no_clashes)!
			}
		}
		p.set_node(node, .left, left)
		p.next(false)!
		p.set_node(node, .right, p.parse_assign(for_init)!)
		if old_double_proto > -1 {
			refs.double_proto = old_double_proto
		}
		if !p.ts {
			if old_trailing_comma > -1 {
				refs.trailing_comma = old_trailing_comma
			}
			if old_paren_assign > -1 {
				refs.parenthesized_assign = old_paren_assign
			}
		}
		return p.finish_node(node, 'AssignmentExpression')
	}
	if own {
		p.check_expression_errors(refs)!
	}
	if old_paren_assign > -1 {
		refs.parenthesized_assign = old_paren_assign
	}
	if old_trailing_comma > -1 {
		refs.trailing_comma = old_trailing_comma
	}
	return left
}

fn (mut p Parser) parse_maybe_conditional(for_init ForInit, mut refs DestructuringErrors) !int {
	start := p.start
	expr := p.parse_expr_ops(for_init, mut refs)!
	if p.has_expression_errors(refs) {
		return expr
	}
	if p.ts {
		if !p.maybe_in_arrow_params || p.typ != .question {
			return p.parse_conditional(expr, start, for_init)!
		}
		// acorn-typescript's tryParse: a `?` that makes no conditional is one of an optional parameter.
		state := p.checkpoint()
		return p.parse_conditional(expr, start, for_init) or {
			p.rollback(state, err)!
			expr
		}
	}
	if p.type_of(expr) == 'ArrowFunctionExpression' && p.start_of(expr) == start {
		return expr
	}
	return p.parse_conditional(expr, start, for_init)!
}

fn (mut p Parser) parse_conditional(expr int, start int, for_init ForInit) !int {
	if !p.eat(.question)! {
		return expr
	}
	node := p.start_node_at(start)
	p.set_node(node, .test, expr)
	p.set_node(node, .consequent, p.parse_assign(.no)!)
	p.expect(.colon)!
	p.set_node(node, .alternate, p.parse_assign(for_init)!)
	return p.finish_node(node, 'ConditionalExpression')
}

fn (mut p Parser) parse_expr_ops(for_init ForInit, mut refs DestructuringErrors) !int {
	start := p.start
	expr := p.parse_maybe_unary(mut refs, false, false, for_init)!
	if p.has_expression_errors(refs) || (p.start_of(expr) == start
		&& p.type_of(expr) == 'ArrowFunctionExpression') {
		return expr
	}
	return p.parse_expr_op(expr, start, -1, for_init)!
}

fn (mut p Parser) parse_expr_op(left int, left_start int, min_prec int, for_init ForInit) !int {
	if p.each && p.is_contextual('as') {
		// The Svelte compiler's TSParser: in `{#each x as { y = z }}` the expression ends before the
		// `as` when no type follows it.
		state := p.checkpoint()
		return p.ts_parse_expr_op(left, left_start, min_prec, for_init) or {
			p.rollback(state, err)!
			left
		}
	}
	if p.ts {
		return p.ts_parse_expr_op(left, left_start, min_prec, for_init)!
	}
	return p.base_parse_expr_op(left, left_start, min_prec, for_init)!
}

fn (mut p Parser) base_parse_expr_op(left int, left_start int, min_prec int, for_init ForInit) !int {
	mut prec := p.typ.info().binop
	if prec == 0 || (for_init != .no && p.typ == .k_in) || prec <= min_prec {
		return left
	}
	logical := p.typ == .logical_or || p.typ == .logical_and
	coalesce := p.typ == .coalesce
	if coalesce {
		prec = TT.logical_and.info().binop
	}
	op := p.value.s
	p.next(false)!
	start := p.start
	unary := p.parse_maybe_unary(mut p.no_refs, false, false, for_init)!
	right := p.parse_expr_op(unary, start, prec, for_init)!
	node := p.build_binary(left_start, left, right, op, logical || coalesce)!
	if (logical && p.typ == .coalesce) || (coalesce && (p.typ == .logical_or
		|| p.typ == .logical_and)) {
		return p.error_at(p.start, 'Logical expressions and coalesce expressions cannot be mixed. Wrap either by parentheses')
	}
	return p.parse_expr_op(node, left_start, min_prec, for_init)!
}

fn (mut p Parser) build_binary(start int, left int, right int, op string, logical bool) !int {
	if p.type_of(right) == 'PrivateIdentifier' {
		return p.error_at(p.start_of(right), 'Private identifier can only be left side of binary expression')
	}
	node := p.start_node_at(start)
	p.set_node(node, .left, left)
	p.set_str(node, .operator, op)
	p.set_node(node, .right, right)
	return p.finish_node(node, if logical { 'LogicalExpression' } else { 'BinaryExpression' })
}

fn (mut p Parser) parse_maybe_unary(mut refs DestructuringErrors, saw_unary_ bool, inc_dec bool, for_init ForInit) !int {
	if p.ts && p.ts_match_left_relational() {
		return p.ts_parse_type_assertion()!
	}
	mut saw_unary := saw_unary_
	start := p.start
	mut expr := -1
	if p.is_contextual('await') && p.can_await() {
		expr = p.parse_await(for_init)!
		saw_unary = true
	} else if p.typ.info().prefix {
		node := p.start_node()
		update := p.typ == .inc_dec
		operator := p.value.s
		p.set_str(node, .operator, operator)
		p.set_flag(node, .prefix, true)
		p.next(false)!
		argument := p.parse_maybe_unary(mut p.no_refs, true, update, for_init)!
		p.set_node(node, .argument, argument)
		p.check_expression_errors(refs)!
		if update {
			p.check_lval_simple(argument, bind_none, mut p.no_clashes)!
		} else if p.strict && operator == 'delete' && p.is_local_variable_access(argument) {
			return p.error_at(p.start_of(node), 'Deleting local variable in strict mode')
		} else if operator == 'delete' && p.is_private_field_access(argument) {
			return p.error_at(p.start_of(node), 'Private fields can not be deleted')
		} else {
			saw_unary = true
		}
		expr = p.finish_node(node, if update { 'UpdateExpression' } else { 'UnaryExpression' })
	} else if !saw_unary && p.typ == .private_id {
		if for_init != .no || p.private_names.len == 0 {
			return p.unexpected()
		}
		expr = p.parse_private_ident()!
		if p.typ != .k_in {
			return p.unexpected()
		}
	} else {
		expr = p.parse_expr_subscripts(mut refs, for_init)!
		if p.has_expression_errors(refs) {
			return expr
		}
		for p.typ.info().postfix && !p.can_insert_semicolon() {
			node := p.start_node_at(start)
			p.set_str(node, .operator, p.value.s)
			p.set_flag(node, .prefix, false)
			p.set_node(node, .argument, expr)
			p.check_lval_simple(expr, bind_none, mut p.no_clashes)!
			p.next(false)!
			expr = p.finish_node(node, 'UpdateExpression')
		}
	}
	if inc_dec || (p.type_of(expr) == 'ArrowFunctionExpression' && p.start_of(expr) == start)
		|| p.typ != .starstar {
		return expr
	}
	p.next(false)!
	if saw_unary {
		return p.unexpected_at(p.last_tok_start)
	}
	right := p.parse_maybe_unary(mut p.no_refs, false, false, for_init)!
	return p.build_binary(start, expr, right, '**', false)!
}

fn (p &Parser) is_local_variable_access(node int) bool {
	return p.type_of(node) == 'Identifier' || (p.type_of(node) == 'ParenthesizedExpression'
		&& p.is_local_variable_access(p.get(node, .expression)))
}

fn (p &Parser) is_private_field_access(node int) bool {
	return match p.type_of(node) {
		'MemberExpression' { p.type_of(p.get(node, .property)) == 'PrivateIdentifier' }
		'ChainExpression', 'ParenthesizedExpression' {
			p.is_private_field_access(p.get(node, .expression))
		}
		else { false }
	}
}

fn (mut p Parser) parse_expr_subscripts(mut refs DestructuringErrors, for_init ForInit) !int {
	start := p.start
	old_double_proto := refs.double_proto
	old_shorthand_assign := refs.shorthand_assign
	if !refs.absent {
		refs.double_proto = -1
		refs.shorthand_assign = -1
	}
	expr := p.parse_expr_atom(mut refs, for_init, false)!
	if p.type_of(expr) == 'ArrowFunctionExpression'
		&& p.input[p.last_tok_start..p.last_tok_end] != ')' {
		return expr
	}
	expr_end := p.end_of(expr)
	result := p.parse_subscripts(expr, start, false, for_init)!
	if !refs.absent {
		// parseSubscripts gives `expr` itself back when nothing follows it.
		if result != expr && p.end_of(result) > expr_end {
			p.check_expression_errors(refs)!
			result_start := p.start_of(result)
			if refs.parenthesized_assign >= result_start {
				refs.parenthesized_assign = -1
			}
			if refs.parenthesized_bind >= result_start {
				refs.parenthesized_bind = -1
			}
			if refs.trailing_comma >= result_start {
				refs.trailing_comma = -1
			}
		}
		if old_double_proto > -1 {
			refs.double_proto = old_double_proto
		}
		if old_shorthand_assign > -1 {
			refs.shorthand_assign = old_shorthand_assign
		}
	}
	return result
}

fn (mut p Parser) parse_subscripts(base_ int, start int, no_calls bool, for_init ForInit) !int {
	mut base := base_
	mut maybe_async_arrow := p.type_of(base) == 'Identifier' && p.name_of(base) == 'async'
		&& p.last_tok_end == p.end_of(base) && !p.can_insert_semicolon()
		&& p.end_of(base) - p.start_of(base) == 5 && p.potential_arrow_at == p.start_of(base)
	mut optional_chained := false
	for {
		element := p.parse_subscript(base, start, no_calls, maybe_async_arrow, optional_chained, for_init)!
		if p.flag(element, .optional) {
			optional_chained = true
		}
		if p.end_of(element) == p.end_of(base) || p.type_of(element) == 'ArrowFunctionExpression' {
			if optional_chained {
				chain := p.start_node_at(start)
				p.set_node(chain, .expression, element)
				return p.finish_node(chain, 'ChainExpression')
			}
			return element
		}
		base = element
		maybe_async_arrow = false
	}
	return base
}

fn (mut p Parser) should_parse_async_arrow() !bool {
	if p.ts && p.typ == .colon {
		return p.ts_should_parse_async_arrow()!
	}
	return !p.can_insert_semicolon() && p.eat(.arrow)!
}

fn (mut p Parser) parse_subscript(base_ int, start int, no_calls bool, maybe_async_arrow bool, optional_chained_ bool, for_init ForInit) !int {
	mut base := base_
	mut optional_chained := optional_chained_
	if p.ts {
		if !p.line_break_before() && p.value.s == '!' && p.typ == .prefix {
			p.expr_allowed = false
			p.next(false)!
			node := p.start_node_at(start)
			p.set_node(node, .expression, base)
			return p.finish_node(node, 'TSNonNullExpression')
		}
		mut is_optional_call := false
		if p.typ == .question_dot && p.lookahead_char_code() == int(`<`) {
			if no_calls {
				return base
			}
			p.set_flag(base, .optional, true)
			optional_chained = true
			is_optional_call = true
			p.next(false)!
		}
		if p.ts_match_left_relational() || p.typ == .bit_shift {
			result := p.ts_parse_type_arguments_subscript(base, start, no_calls, is_optional_call,
				optional_chained, for_init)!
			if result >= 0 {
				return result
			}
		}
	}
	optional := p.eat(.question_dot)!
	if no_calls && optional {
		return p.error_at(p.last_tok_start, 'Optional chaining cannot appear in the callee of new expressions')
	}
	computed := p.eat(.bracket_l)!
	mut is_member := computed || (optional && p.typ != .paren_l && p.typ != .back_quote)
	if !is_member {
		is_member = p.eat(.dot)!
	}
	if is_member {
		node := p.start_node_at(start)
		p.set_node(node, .object, base)
		if computed {
			p.set_node(node, .property, p.parse_expression(.no, mut p.no_refs)!)
			p.expect(.bracket_r)!
		} else if p.typ == .private_id && p.type_of(base) != 'Super' {
			p.set_node(node, .property, p.parse_private_ident()!)
		} else {
			p.set_node(node, .property, p.parse_ident(true)!)
		}
		p.set_flag(node, .computed, computed)
		p.set_flag(node, .optional, optional)
		return p.finish_node(node, 'MemberExpression')
	}
	mut is_call := !no_calls
	if is_call {
		is_call = p.eat(.paren_l)!
	}
	if is_call {
		old_maybe_in_arrow_params := p.maybe_in_arrow_params
		p.maybe_in_arrow_params = p.ts
		mut refs := DestructuringErrors{}
		old_yield_pos, old_await_pos, old_await_ident_pos := p.yield_pos, p.await_pos, p.await_ident_pos
		p.yield_pos = 0
		p.await_pos = 0
		p.await_ident_pos = 0
		expr_list := p.parse_expr_list(.paren_r, true, false, mut refs)!
		mut is_arrow := maybe_async_arrow && !optional
		if is_arrow {
			is_arrow = p.should_parse_async_arrow()!
		}
		if is_arrow {
			p.check_pattern_errors(refs, false)!
			p.check_yield_await_in_default_params()!
			if p.await_ident_pos > 0 {
				return p.error_at(p.await_ident_pos, "Cannot use 'await' as identifier inside an async function")
			}
			p.yield_pos = old_yield_pos
			p.await_pos = old_await_pos
			p.await_ident_pos = old_await_ident_pos
			node := p.start_node_at(start)
			if p.async_arrow_return_type >= 0 {
				p.set_node(node, .return_type, p.async_arrow_return_type)
				p.async_arrow_return_type = -1
			}
			base = p.parse_arrow_expression(node, expr_list, true, for_init)!
		} else {
			p.check_expression_errors(refs)!
			if old_yield_pos != 0 {
				p.yield_pos = old_yield_pos
			}
			if old_await_pos != 0 {
				p.await_pos = old_await_pos
			}
			if old_await_ident_pos != 0 {
				p.await_ident_pos = old_await_ident_pos
			}
			node := p.start_node_at(start)
			p.set_node(node, .callee, base)
			p.set_list(node, .arguments, expr_list)
			p.set_flag(node, .optional, optional)
			base = p.finish_node(node, 'CallExpression')
		}
		p.maybe_in_arrow_params = old_maybe_in_arrow_params
		return base
	}
	if p.typ == .back_quote {
		if optional || optional_chained {
			return p.error_at(p.start, 'Optional chaining cannot appear in the tag of tagged template expressions')
		}
		node := p.start_node_at(start)
		p.set_node(node, .tag, base)
		p.set_node(node, .quasi, p.parse_template(true)!)
		return p.finish_node(node, 'TaggedTemplateExpression')
	}
	return base
}

fn (mut p Parser) parse_expr_atom(mut refs DestructuringErrors, for_init ForInit, for_new bool) !int {
	if p.ts && p.typ == .at {
		p.parse_decorators(false)!
		return p.parse_expr_atom(mut p.no_refs, .no, false)!
	}
	if p.typ == .slash {
		p.read_regexp()!
	}
	can_be_arrow := p.potential_arrow_at == p.start
	match p.typ {
		.k_super {
			if !p.allow_super() {
				return p.error_at(p.start, "'super' keyword outside a method")
			}
			node := p.start_node()
			p.next(false)!
			if p.typ == .paren_l && !p.allow_direct_super() {
				return p.error_at(p.start_of(node), 'super() call outside constructor of a subclass')
			}
			if p.typ !in [.dot, .bracket_l, .paren_l] {
				return p.unexpected()
			}
			return p.finish_node(node, 'Super')
		}
		.k_this {
			node := p.start_node()
			p.next(false)!
			return p.finish_node(node, 'ThisExpression')
		}
		.regexp {
			value := p.value
			node := p.start_node()
			p.set_null(node, .value)
			p.set_str(node, .raw, p.input[p.start..p.end])
			p.set_str(node, .regex, value.s + '/' + value.flags)
			p.next(false)!
			return p.finish_node(node, 'Literal')
		}
		.num, .string_ {
			return p.parse_literal()!
		}
		.k_null, .k_true, .k_false {
			node := p.start_node()
			if p.typ == .k_null {
				p.set_null(node, .value)
			} else {
				p.set_flag(node, .value, p.typ == .k_true)
			}
			p.set_str(node, .raw, p.typ.keyword())
			p.next(false)!
			return p.finish_node(node, 'Literal')
		}
		.paren_l {
			start := p.start
			expr := p.parse_paren_and_distinguish_expression(can_be_arrow, for_init)!
			if !refs.absent {
				if refs.parenthesized_assign < 0 && !p.is_simple_assign_target(expr) {
					refs.parenthesized_assign = start
				}
				if refs.parenthesized_bind < 0 {
					refs.parenthesized_bind = start
				}
			}
			return expr
		}
		.bracket_l {
			node := p.start_node()
			p.next(false)!
			p.set_list(node, .elements, p.parse_expr_list(.bracket_r, true, true, mut refs)!)
			return p.finish_node(node, 'ArrayExpression')
		}
		.brace_l {
			p.override_context(.b_expr)
			return p.parse_obj(false, mut refs)!
		}
		.k_function {
			node := p.start_node()
			p.next(false)!
			return p.parse_function(node, 0, false, false, .no)!
		}
		.k_class {
			node := p.start_node()
			return p.parse_class(node, class_expression)!
		}
		.k_new {
			return p.parse_new()!
		}
		.back_quote {
			return p.parse_template(false)!
		}
		.k_import {
			return p.parse_expr_import(for_new)!
		}
		else {}
	}
	if token_is_identifier(p.typ) {
		return p.parse_ident_atom(can_be_arrow, for_init)!
	}
	return p.unexpected()
}

// parse_ident_atom is what parseExprAtom does at a name.
fn (mut p Parser) parse_ident_atom(can_be_arrow bool, for_init ForInit) !int {
	start := p.start
	contains_esc := p.contains_esc
	mut id := p.parse_ident(false)!
	is_async := p.name_of(id) == 'async' && !contains_esc
	if is_async && !p.can_insert_semicolon() && p.typ == .k_function {
		// acorn-typescript replaces the context of the token after `function`.
		if p.ts {
			p.next(false)!
			p.override_context(.f_expr)
		} else {
			p.override_context(.f_expr)
			p.next(false)!
		}
		node := p.start_node_at(start)
		return p.parse_function(node, 0, false, true, for_init)!
	}
	if can_be_arrow && !p.can_insert_semicolon() {
		if p.eat(.arrow)! {
			node := p.start_node_at(start)
			return p.parse_arrow_expression(node, [id], false, for_init)!
		}
		if is_async && p.typ == .name && (!p.potential_arrow_in_for_await || p.value.s != 'of'
			|| p.contains_esc) {
			id = p.parse_ident(false)!
			if p.can_insert_semicolon() || p.typ != .arrow {
				return p.unexpected()
			}
			p.next(false)!
			node := p.start_node_at(start)
			return p.parse_arrow_expression(node, [id], true, for_init)!
		}
	}
	return id
}

fn (mut p Parser) parse_expr_import(for_new bool) !int {
	node := p.start_node()
	if p.contains_esc {
		return p.error_at(p.start, 'Escape sequence in keyword import')
	}
	p.next(false)!
	if p.typ == .paren_l && !for_new {
		return p.parse_dynamic_import(node)!
	}
	if p.typ != .dot {
		return p.unexpected()
	}
	meta := p.start_node_at(p.start_of(node))
	p.set_str(meta, .name, 'import')
	p.set_node(node, .meta, p.finish_node(meta, 'Identifier'))
	p.next(false)!
	contains_esc := p.contains_esc
	property := p.parse_ident(true)!
	p.set_node(node, .property, property)
	if p.name_of(property) != 'meta' {
		return p.error_at(p.start_of(property), "The only valid meta property for import is 'import.meta'")
	}
	if contains_esc {
		return p.error_at(p.start_of(node), "'import.meta' must not contain escaped characters")
	}
	return p.finish_node(node, 'MetaProperty')
}

fn (mut p Parser) parse_dynamic_import(node int) !int {
	p.next(false)!
	p.set_node(node, .source, p.parse_assign(.no)!)
	if p.ts {
		if p.eat(.comma)! {
			p.set_list(node, .arguments, [p.parse_expression(.no, mut p.no_refs)!])
		}
		if !p.eat(.paren_r)! {
			error_pos := p.start
			if p.eat(.comma)! && p.eat(.paren_r)! {
				return p.error_at(error_pos, 'Trailing comma is not allowed in import()')
			}
			return p.unexpected_at(error_pos)
		}
		return p.finish_node(node, 'ImportExpression')
	}
	mut options := -1
	if !p.eat(.paren_r)! {
		p.expect(.comma)!
		if !p.after_trailing_comma(.paren_r, false)! {
			options = p.parse_assign(.no)!
			if !p.eat(.paren_r)! {
				p.expect(.comma)!
				if !p.after_trailing_comma(.paren_r, false)! {
					return p.unexpected()
				}
			}
		}
	}
	p.set_node(node, .options, options)
	return p.finish_node(node, 'ImportExpression')
}

// parse_literal is parseLiteral(this.value) at a number or a string.
fn (mut p Parser) parse_literal() !int {
	node := p.start_node()
	value := p.value
	if p.typ == .num {
		if value.bigint != '' {
			p.set_str(node, .bigint, value.bigint)
		} else {
			p.set(node, P{
				key:  .value
				kind: .num
				n:    value.n
			})
		}
	} else {
		p.set_str(node, .value, value.s)
	}
	p.set_str(node, .raw, p.input[p.start..p.end])
	p.next(false)!
	return p.finish_node(node, 'Literal')
}

fn (mut p Parser) parse_paren_expression() !int {
	p.expect(.paren_l)!
	val := p.parse_expression(.no, mut p.no_refs)!
	p.expect(.paren_r)!
	return val
}

fn (mut p Parser) should_parse_arrow(expr_list []int) !bool {
	if p.ts {
		return p.ts_should_parse_arrow(expr_list)!
	}
	return !p.can_insert_semicolon()
}

fn (mut p Parser) parse_paren_and_distinguish_expression(can_be_arrow bool, for_init ForInit) !int {
	start := p.start
	old_maybe_in_arrow_params := p.maybe_in_arrow_params
	p.maybe_in_arrow_params = p.ts
	p.next(false)!
	inner_start := p.start
	mut expr_list := []int{}
	mut first := true
	mut last_is_comma := false
	mut refs := DestructuringErrors{}
	old_yield_pos, old_await_pos := p.yield_pos, p.await_pos
	mut spread_start := 0
	p.yield_pos = 0
	p.await_pos = 0
	for p.typ != .paren_r {
		if first {
			first = false
		} else {
			p.expect(.comma)!
		}
		if p.after_trailing_comma(.paren_r, true)! {
			last_is_comma = true
			break
		}
		if p.typ == .ellipsis {
			spread_start = p.start
			mut rest := p.parse_rest_binding()!
			if p.ts {
				rest = p.ts_parse_paren_item(rest)!
			}
			expr_list << rest
			if p.typ == .comma {
				p.raise_rest_comma(p.start)!
			}
			break
		}
		expr_list << p.parse_maybe_assign(.no, mut refs, true)!
	}
	inner_end := p.last_tok_end
	p.expect(.paren_r)!
	p.maybe_in_arrow_params = old_maybe_in_arrow_params
	mut is_arrow := can_be_arrow
	if is_arrow {
		is_arrow = p.should_parse_arrow(expr_list)!
	}
	if is_arrow {
		is_arrow = p.eat(.arrow)!
	}
	if is_arrow {
		p.check_pattern_errors(refs, false)!
		p.check_yield_await_in_default_params()!
		p.yield_pos = old_yield_pos
		p.await_pos = old_await_pos
		node := p.start_node_at(start)
		if p.arrow_return_type >= 0 {
			p.set_node(node, .return_type, p.arrow_return_type)
			p.arrow_return_type = -1
		}
		return p.parse_arrow_expression(node, expr_list, false, for_init)!
	}
	if expr_list.len == 0 || last_is_comma {
		return p.unexpected_at(p.last_tok_start)
	}
	if spread_start != 0 {
		return p.unexpected_at(spread_start)
	}
	p.check_expression_errors(refs)!
	if old_yield_pos != 0 {
		p.yield_pos = old_yield_pos
	}
	if old_await_pos != 0 {
		p.await_pos = old_await_pos
	}
	mut val := expr_list[0]
	if expr_list.len > 1 {
		val = p.start_node_at(inner_start)
		p.set_list(val, .expressions, expr_list)
		p.finish_node_at(val, 'SequenceExpression', inner_end)
	}
	if p.preserve_parens {
		par := p.start_node_at(start)
		p.set_node(par, .expression, val)
		p.parenthesized = true
		return p.finish_node(par, 'ParenthesizedExpression')
	}
	return val
}

fn (mut p Parser) parse_new() !int {
	if p.contains_esc {
		return p.error_at(p.start, 'Escape sequence in keyword new')
	}
	node := p.start_node()
	p.next(false)!
	if p.typ == .dot {
		meta := p.start_node_at(p.start_of(node))
		p.set_str(meta, .name, 'new')
		p.set_node(node, .meta, p.finish_node_at(meta, 'Identifier', p.last_tok_end))
		p.next(false)!
		contains_esc := p.contains_esc
		property := p.parse_ident(true)!
		p.set_node(node, .property, property)
		if p.name_of(property) != 'target' {
			return p.error_at(p.start_of(property), "The only valid meta property for new is 'new.target'")
		}
		if contains_esc {
			return p.error_at(p.start_of(node), "'new.target' must not contain escaped characters")
		}
		if !p.allow_new_dot_target() {
			return p.error_at(p.start_of(node), "'new.target' can only be used in functions and class static block")
		}
		return p.finish_node(node, 'MetaProperty')
	}
	start := p.start
	is_import := p.typ == .k_import
	atom := p.parse_expr_atom(mut p.no_refs, .no, !p.ts)!
	mut callee := p.parse_subscripts(atom, start, true, .no)!
	if p.ts {
		if is_import && p.type_of(callee) == 'ImportExpression' {
			return p.error_at(start, 'Cannot use new with import()')
		}
		if p.type_of(callee) == 'TSInstantiationExpression' {
			type_arguments := p.get(callee, .type_arguments)
			callee = p.get(callee, .expression)
			p.set_node(node, .callee, callee)
			p.set_node(node, .type_arguments, type_arguments)
		}
	} else if p.type_of(callee) == 'Super' {
		return p.error_at(start, "Invalid use of 'super'")
	}
	p.set_node(node, .callee, callee)
	mut args := []int{}
	if p.eat(.paren_l)! {
		args = p.parse_expr_list(.paren_r, true, false, mut p.no_refs)!
	}
	p.set_list(node, .arguments, args)
	return p.finish_node(node, 'NewExpression')
}

fn (mut p Parser) parse_template_element(is_tagged bool) !int {
	elem := p.start_node()
	raw := if p.typ == .invalid_template { p.value.s } else { p.input[p.start..p.end] }
	if p.typ == .invalid_template {
		if !is_tagged {
			return p.error_at(p.start, 'Bad escape sequence in untagged template literal')
		}
		p.set_null(elem, .cooked)
	} else {
		p.set_str(elem, .cooked, p.value.s)
	}
	p.set_str(elem, .raw, if raw.contains_u8(`\r`) {
		raw.replace('\r\n', '\n').replace('\r', '\n')
	} else {
		raw
	})
	p.next(false)!
	p.set_flag(elem, .tail, p.typ == .back_quote)
	return p.finish_node(elem, 'TemplateElement')
}

fn (mut p Parser) parse_template(is_tagged bool) !int {
	node := p.start_node()
	p.next(false)!
	mut expressions := []int{}
	mut cur := p.parse_template_element(is_tagged)!
	mut quasis := [cur]
	for !p.flag(cur, .tail) {
		if p.typ == .eof {
			return p.error_at(p.pos, 'Unterminated template literal')
		}
		p.expect(.dollar_brace_l)!
		expressions << if p.in_type {
			p.ts_parse_type()!
		} else {
			p.parse_expression(.no, mut p.no_refs)!
		}
		p.expect(.brace_r)!
		cur = p.parse_template_element(is_tagged)!
		quasis << cur
	}
	p.next(false)!
	p.set_list(node, .expressions, expressions)
	p.set_list(node, .quasis, quasis)
	return p.finish_node(node, 'TemplateLiteral')
}

fn (p &Parser) is_async_prop(prop int) bool {
	if p.flag(prop, .computed) {
		return false
	}
	key := p.get(prop, .key)
	return p.type_of(key) == 'Identifier' && p.name_of(key) == 'async'
		&& (p.typ in [.name, .num, .string_, .bracket_l, .star] || p.typ.is_keyword())
		&& !p.line_break_before()
}

fn (mut p Parser) parse_obj(is_pattern bool, mut refs DestructuringErrors) !int {
	node := p.start_node()
	mut first := true
	mut has_proto := false
	mut properties := []int{}
	p.next(false)!
	for !p.eat(.brace_r)! {
		if first {
			first = false
		} else {
			p.expect(.comma)!
			if p.after_trailing_comma(.brace_r, false)! {
				break
			}
		}
		prop := p.parse_property(is_pattern, mut refs)!
		if !is_pattern {
			has_proto = p.check_prop_clash(prop, has_proto, mut refs)!
		}
		properties << prop
	}
	p.set_list(node, .properties, properties)
	return p.finish_node(node, if is_pattern { 'ObjectPattern' } else { 'ObjectExpression' })
}

fn (mut p Parser) parse_property(is_pattern bool, mut refs DestructuringErrors) !int {
	mut decorators := []int{}
	if p.ts && !is_pattern {
		for p.typ == .at {
			decorators << p.parse_decorator()!
		}
	}
	prop := p.start_node()
	if p.eat(.ellipsis)! {
		if is_pattern {
			p.set_node(prop, .argument, p.parse_ident(false)!)
			if p.typ == .comma {
				p.raise_rest_comma(p.start)!
			}
			return p.finish_node(prop, 'RestElement')
		}
		p.set_node(prop, .argument, p.parse_maybe_assign(.no, mut refs, false)!)
		if p.typ == .comma && !refs.absent && refs.trailing_comma < 0 {
			refs.trailing_comma = p.start
		}
		if decorators.len > 0 {
			return p.error_at(p.start_of(prop), "Decorators can't be used with SpreadElement")
		}
		return p.finish_node(prop, 'SpreadElement')
	}
	p.set_flag(prop, .method, false)
	p.set_flag(prop, .shorthand, false)
	start := p.start
	mut is_generator := false
	if !is_pattern {
		is_generator = p.eat(.star)!
	}
	contains_esc := p.contains_esc
	p.parse_property_name(prop)!
	mut is_async := false
	if !is_pattern && !contains_esc && !is_generator && p.is_async_prop(prop) {
		is_async = true
		is_generator = p.eat(.star)!
		p.parse_property_name(prop)!
	}
	p.parse_property_value(prop, is_pattern, is_generator, is_async, start, mut refs, contains_esc)!
	if decorators.len > 0 {
		p.set_list(prop, .decorators, decorators)
	}
	return p.finish_node(prop, 'Property')
}

fn (mut p Parser) parse_getter_setter(prop int) ! {
	kind := p.name_of(p.get(prop, .key))
	p.parse_property_name(prop)!
	mut type_parameters := -1
	if p.ts {
		type_parameters = p.ts_try_parse_type_parameters(.const_)!
	}
	value := p.parse_method(false, false, false, -1)!
	if type_parameters >= 0 {
		p.set_node(value, .type_parameters, type_parameters)
	}
	p.set_node(prop, .value, value)
	p.set_str(prop, .kind, kind)
	params := p.list(value, .params)
	mut count := if kind == 'get' { 0 } else { 1 }
	if p.ts && params.len > 0 && p.is_this_param(params[0]) {
		count++
	}
	if params.len != count {
		return p.error_at(p.start_of(value), if kind == 'get' {
			'getter should have no params'
		} else {
			'setter should have exactly one param'
		})
	}
	if kind == 'set' && p.type_of(params[0]) == 'RestElement' {
		return p.error_at(p.start_of(params[0]), 'Setter cannot use rest params')
	}
}

fn (mut p Parser) parse_property_value(prop int, is_pattern bool, is_generator bool, is_async bool, start int, mut refs DestructuringErrors, contains_esc bool) ! {
	if p.ts && p.ts_match_left_relational() {
		if is_pattern {
			return p.unexpected()
		}
		p.set_str(prop, .kind, 'init')
		p.set_flag(prop, .method, true)
		type_parameters := p.ts_try_parse_type_parameters(.const_)!
		value := p.parse_method(is_generator, is_async, false, -1)!
		p.set_node(prop, .value, value)
		p.set_node(value, .type_parameters, type_parameters)
		return
	}
	if (is_generator || is_async) && p.typ == .colon {
		return p.unexpected()
	}
	key := p.get(prop, .key)
	is_name := !p.flag(prop, .computed) && p.type_of(key) == 'Identifier'
	if p.eat(.colon)! {
		value := if is_pattern {
			p.parse_maybe_default(p.start, -1)!
		} else {
			p.parse_maybe_assign(.no, mut refs, false)!
		}
		p.set_node(prop, .value, value)
		p.set_str(prop, .kind, 'init')
	} else if p.typ == .paren_l {
		if is_pattern {
			return p.unexpected()
		}
		p.set_flag(prop, .method, true)
		p.set_node(prop, .value, p.parse_method(is_generator, is_async, false, -1)!)
		p.set_str(prop, .kind, 'init')
	} else if !is_pattern && !contains_esc && is_name && p.name_of(key) in ['get', 'set']
		&& p.typ !in [.comma, .brace_r, .eq] {
		if is_generator || is_async {
			return p.unexpected()
		}
		p.parse_getter_setter(prop)!
	} else if is_name {
		if is_generator || is_async {
			return p.unexpected()
		}
		p.check_unreserved(key)!
		if p.name_of(key) == 'await' && p.await_ident_pos == 0 {
			p.await_ident_pos = start
		}
		mut value := p.copy_node(key)
		if is_pattern {
			value = p.parse_maybe_default(start, value)!
		} else if p.typ == .eq && !refs.absent {
			if refs.shorthand_assign < 0 {
				refs.shorthand_assign = p.start
			}
			value = p.parse_maybe_default(start, value)!
		}
		p.set_node(prop, .value, value)
		p.set_str(prop, .kind, 'init')
		p.set_flag(prop, .shorthand, true)
	} else {
		return p.unexpected()
	}
}

fn (mut p Parser) parse_property_name(prop int) ! {
	if p.eat(.bracket_l)! {
		p.set_flag(prop, .computed, true)
		p.set_node(prop, .key, p.parse_assign(.no)!)
		p.expect(.bracket_r)!
		return
	}
	p.set_flag(prop, .computed, false)
	key := if p.typ == .num || p.typ == .string_ {
		p.parse_expr_atom(mut p.no_refs, .no, false)!
	} else {
		p.parse_ident(true)!
	}
	p.set_node(prop, .key, key)
}

fn (mut p Parser) init_function(node int) {
	p.set_null(node, .id)
	p.set_flag(node, .generator, false)
	p.set_flag(node, .async, false)
}

// Body is acorn-typescript's tsConfig argument of parseFunctionBody.
enum Body as u8 {
	plain
	declaration
	class_method
}

// parse_method: `method` is the class element the method is of (-1: a property of an object).
fn (mut p Parser) parse_method(is_generator bool, is_async bool, allow_direct_super bool, method int) !int {
	node := p.start_node()
	old_yield_pos, old_await_pos, old_await_ident_pos := p.yield_pos, p.await_pos, p.await_ident_pos
	p.init_function(node)
	p.set_flag(node, .generator, is_generator)
	p.set_flag(node, .async, is_async)
	p.yield_pos = 0
	p.await_pos = 0
	p.await_ident_pos = 0
	p.enter_scope(function_flags(is_async, is_generator) | scope_super | (if allow_direct_super {
		scope_direct_super
	} else {
		0
	}))
	p.expect(.paren_l)!
	if p.ts {
		p.ts_try_parse_type_parameters(.no_modifiers)!
	}
	p.set_list(node, .params, p.parse_binding_list(.paren_r, false, true, true)!)
	p.check_yield_await_in_default_params()!
	p.parse_function_body(node, false, true, .no, if method >= 0 {
		Body.class_method
	} else {
		Body.plain
	})!
	p.yield_pos = old_yield_pos
	p.await_pos = old_await_pos
	p.await_ident_pos = old_await_ident_pos
	if method >= 0 && p.flag(method, .abstract_) && p.has(node, .body) {
		return p.error_at(p.start_of(method), "Method '${p.member_name(method)}' cannot have an implementation because it is marked abstract.")
	}
	return p.finish_node(node, 'FunctionExpression')
}

fn (mut p Parser) parse_arrow_expression(node int, params []int, is_async bool, for_init ForInit) !int {
	if p.ts && p.typ == .colon {
		p.set_node(node, .return_type, p.ts_parse_type_annotation()!)
	}
	old_yield_pos, old_await_pos, old_await_ident_pos := p.yield_pos, p.await_pos, p.await_ident_pos
	p.enter_scope(function_flags(is_async, false) | scope_arrow)
	p.init_function(node)
	p.set_flag(node, .async, is_async)
	old_maybe_in_arrow_params := p.maybe_in_arrow_params
	p.yield_pos = 0
	p.await_pos = 0
	p.await_ident_pos = 0
	p.maybe_in_arrow_params = p.ts
	p.set_list(node, .params, p.to_assignable_list(params, true)!)
	p.maybe_in_arrow_params = false
	p.parse_function_body(node, true, false, for_init, .plain)!
	p.yield_pos = old_yield_pos
	p.await_pos = old_await_pos
	p.await_ident_pos = old_await_ident_pos
	p.maybe_in_arrow_params = old_maybe_in_arrow_params
	return p.finish_node(node, 'ArrowFunctionExpression')
}

fn (mut p Parser) parse_function_body(node int, is_arrow bool, is_method bool, for_init ForInit, kind Body) ! {
	if p.ts && p.ts_before_function_body(node, kind)! {
		return
	}
	is_expression := is_arrow && p.typ != .brace_l
	old_strict := p.strict
	if is_expression {
		p.set_node(node, .body, p.parse_assign(for_init)!)
		p.set_flag(node, .expression, true)
		p.check_params(node, false)!
	} else {
		mut use_strict := false
		simple := p.is_simple_param_list(node)
		if !old_strict || !simple {
			use_strict = p.strict_directive(p.end)
			if use_strict && !simple {
				return p.error_at(p.start_of(node), "Illegal 'use strict' directive in function with non-simple parameter list")
			}
		}
		old_labels := p.labels
		p.labels = []
		if use_strict {
			p.strict = true
		}
		p.check_params(node, !old_strict && !use_strict && !is_arrow && !is_method && simple)!
		id := p.get(node, .id)
		if p.strict && id >= 0 {
			p.check_lval_simple(id, bind_outside, mut p.no_clashes)!
		}
		body := p.start_node()
		p.parse_block_at(body, false, use_strict && !old_strict)!
		p.set_node(node, .body, body)
		p.set_flag(node, .expression, false)
		p.adapt_directive_prologue(p.list(body, .body))
		p.labels = old_labels
	}
	p.exit_scope()
}

fn (p &Parser) is_simple_param_list(node int) bool {
	for param in p.list(node, .params) {
		if p.type_of(param) != 'Identifier' {
			return false
		}
	}
	return true
}

fn (mut p Parser) check_params(node int, allow_duplicates bool) ! {
	mut hash := NameHash{
		active: !allow_duplicates
	}
	for param in p.list(node, .params) {
		p.check_lval_inner_pattern(param, bind_var, mut hash)!
	}
}

fn (mut p Parser) parse_expr_list(close TT, allow_trailing_comma bool, allow_empty bool, mut refs DestructuringErrors) ![]int {
	mut elts := []int{}
	mut first := true
	for !p.eat(close)! {
		if first {
			first = false
		} else {
			p.expect(.comma)!
			if allow_trailing_comma && p.after_trailing_comma(close, false)! {
				break
			}
		}
		if allow_empty && p.typ == .comma {
			elts << -1
		} else if p.typ == .ellipsis {
			elt := p.parse_spread(mut refs)!
			if p.maybe_in_arrow_params && p.typ == .colon {
				p.set_node(elt, .type_annotation, p.ts_parse_type_annotation()!)
			}
			if p.typ == .comma && !refs.absent && refs.trailing_comma < 0 {
				refs.trailing_comma = p.start
			}
			elts << elt
		} else {
			elts << p.parse_maybe_assign(.no, mut refs, true)!
		}
	}
	return elts
}

fn (mut p Parser) check_unreserved(node int) ! {
	name := p.name_of(node)
	start := p.start_of(node)
	if name == 'yield' && p.in_generator() {
		return p.error_at(start, "Cannot use 'yield' as identifier inside a generator")
	}
	if name == 'await' && p.in_async() {
		return p.error_at(start, "Cannot use 'await' as identifier inside an async function")
	}
	is_arguments := name == 'arguments' && !(start == p.statement_start && p.typ == .colon)
	if is_arguments && p.current_this_scope().flags & scope_var == 0 {
		return p.error_at(start, "Cannot use 'arguments' in class field initializer")
	}
	if (is_arguments || name == 'await') && p.in_class_static_block() {
		return p.error_at(start, 'Cannot use ${name} in class static initialization block')
	}
	if name in keyword_types {
		return p.error_at(start, "Unexpected keyword '${name}'")
	}
	if name in reserved_words || (p.strict && name in strict_reserved_words) {
		if name == 'await' && !p.in_async() {
			return p.error_at(start, "Cannot use keyword 'await' outside an async function")
		}
		return p.error_at(start, "The keyword '${name}' is reserved")
	}
}

const reserved_words = ['enum', 'await']
const strict_reserved_words = ['implements', 'interface', 'let', 'package', 'private', 'protected',
	'public', 'static', 'yield']

fn (mut p Parser) parse_ident(liberal bool) !int {
	node := p.start_node()
	if p.typ == .name || p.typ.is_ts_word() {
		p.set_str(node, .name, p.value.s)
	} else if p.typ.is_keyword() {
		p.set_str(node, .name, p.typ.keyword())
		// `class` and `function` put a context on the stack that nothing takes away when they are a
		// name, except after a `.`.
		pops := (p.typ == .k_class || p.typ == .k_function)
			&& !(p.last_tok_end == p.last_tok_start + 1 && p.byte_at(p.last_tok_start) == `.`)
		if p.ts && !pops {
			// acorn-typescript keeps the type of the token.
		} else {
			if pops && p.input[p.last_tok_start..p.last_tok_end] != '?.' {
				p.context.pop()
			}
			p.typ = .name
		}
	} else {
		return p.unexpected()
	}
	p.next(liberal)!
	p.finish_node(node, 'Identifier')
	if !liberal {
		p.check_unreserved(node)!
		if p.name_of(node) == 'await' && p.await_ident_pos == 0 {
			p.await_ident_pos = p.start_of(node)
		}
	}
	return node
}

fn (mut p Parser) parse_private_ident() !int {
	node := p.start_node()
	if p.typ != .private_id {
		return p.unexpected()
	}
	name := p.value.s
	p.set_str(node, .name, name)
	p.next(false)!
	p.finish_node(node, 'PrivateIdentifier')
	if p.private_names.len == 0 {
		return p.error_at(p.start_of(node), "Private field '#${name}' must be declared in an enclosing class")
	}
	p.private_names[p.private_names.len - 1].used << node
	return node
}

fn (mut p Parser) parse_yield(for_init ForInit) !int {
	if p.yield_pos == 0 {
		p.yield_pos = p.start
	}
	node := p.start_node()
	p.next(false)!
	if p.typ == .semi || p.can_insert_semicolon() || (p.typ != .star && !p.typ.info().starts_expr
		&& !(p.ts && p.ts_match_left_relational())) {
		p.set_flag(node, .delegate, false)
		p.set_null(node, .argument)
	} else {
		p.set_flag(node, .delegate, p.eat(.star)!)
		p.set_node(node, .argument, p.parse_assign(for_init)!)
	}
	return p.finish_node(node, 'YieldExpression')
}

fn (mut p Parser) parse_await(for_init ForInit) !int {
	if p.await_pos == 0 {
		p.await_pos = p.start
	}
	node := p.start_node()
	p.next(false)!
	p.set_node(node, .argument, p.parse_maybe_unary(mut p.no_refs, true, false, for_init)!)
	return p.finish_node(node, 'AwaitExpression')
}
