module acorn

// acorn 8.19.2's statement.js.

// parse_top_level parses a whole program, whose node (`body` empty) is `node`.
fn (mut p Parser) parse_top_level(node int) !int {
	p.has_exports = true
	mut body := []int{}
	for p.typ != .eof {
		body << p.parse_statement('', true)!
	}
	p.adapt_directive_prologue(body)
	p.next(false)!
	p.set_list(node, .body, body)
	return p.finish_node(node, 'Program')
}

// word_end is where the identifier at `pos` ends, and the character after it.
fn (p &Parser) word_end(pos int) (int, int) {
	mut next := pos
	for {
		code, n := code_point_at(p.input, next)
		if n == 0 || !is_identifier_char(code) {
			return next, code
		}
		next += n
	}
	return next, -1
}

fn (p &Parser) is_let(context string) bool {
	if !p.is_contextual('let') {
		return false
	}
	next := skip_whitespace(p.input, p.pos)
	code, _ := code_point_at(p.input, next)
	if code == int(`[`) || code == int(`\\`) {
		return true
	}
	if context != '' {
		return false
	}
	if code == int(`{`) {
		return true
	}
	if is_identifier_start(code) {
		end, after := p.word_end(next)
		if after == int(`\\`) {
			return true
		}
		return p.input[next..end] !in ['in', 'instanceof']
	}
	return false
}

fn (p &Parser) is_async_function() bool {
	if !p.is_contextual('async') {
		return false
	}
	next := skip_whitespace(p.input, p.pos)
	if has_line_break(p.input, p.pos, next) || !starts_at(p.input, next, 'function') {
		return false
	}
	after, _ := code_point_at(p.input, next + 8)
	return !(is_identifier_char(after) || after == int(`\\`))
}

// parse_statement: `context` is '' for null.
fn (mut p Parser) parse_statement(context string, top_level bool) !int {
	if p.ts {
		return p.ts_parse_statement(context, top_level)!
	}
	return p.base_parse_statement(context, top_level)!
}

fn (mut p Parser) base_parse_statement(context string, top_level bool) !int {
	mut start_type := p.typ
	node := p.start_node()
	mut kind := ''
	p.statement_start = p.start
	if p.is_let(context) {
		start_type = .k_var
		kind = 'let'
	}
	match start_type {
		.k_break, .k_continue {
			return p.parse_break_continue_statement(node, start_type == .k_break)!
		}
		.k_debugger {
			p.next(false)!
			p.semicolon()!
			return p.finish_node(node, 'DebuggerStatement')
		}
		.k_do {
			return p.parse_do_statement(node)!
		}
		.k_for {
			return p.parse_for_statement(node)!
		}
		.k_function {
			if context != '' && (p.strict || (context != 'if' && context != 'label')) {
				return p.unexpected()
			}
			return p.parse_function_statement(node, false, context == '')!
		}
		.k_class {
			if context != '' {
				return p.unexpected()
			}
			return p.parse_class(node, class_statement)!
		}
		.k_if {
			return p.parse_if_statement(node)!
		}
		.k_return {
			return p.parse_return_statement(node)!
		}
		.k_switch {
			return p.parse_switch_statement(node)!
		}
		.k_throw {
			return p.parse_throw_statement(node)!
		}
		.k_try {
			return p.parse_try_statement(node)!
		}
		.k_const, .k_var {
			if kind == '' {
				kind = p.value.s
			}
			if context != '' && kind != 'var' {
				return p.unexpected()
			}
			return p.parse_var_statement(node, kind, false)!
		}
		.k_while {
			return p.parse_while_statement(node)!
		}
		.k_with {
			return p.parse_with_statement(node)!
		}
		.brace_l {
			return p.parse_block_at(node, true, false)!
		}
		.semi {
			p.next(false)!
			return p.finish_node(node, 'EmptyStatement')
		}
		.k_export, .k_import {
			if start_type == .k_import {
				next := p.byte_at(skip_whitespace(p.input, p.pos))
				if next == `(` || next == `.` {
					expr := p.parse_expression(.no, mut p.no_refs)!
					return p.parse_expression_statement(node, expr)!
				}
			}
			if !top_level {
				return p.error_at(p.start, "'import' and 'export' may only appear at the top level")
			}
			return if start_type == .k_import {
				p.parse_import(node)!
			} else {
				p.parse_export(node)!
			}
		}
		else {}
	}
	if p.is_async_function() {
		if context != '' {
			return p.unexpected()
		}
		p.next(false)!
		return p.parse_function_statement(node, true, context == '')!
	}
	maybe_name := p.value.s
	expr := p.parse_expression(.no, mut p.no_refs)!
	if start_type == .name && p.type_of(expr) == 'Identifier' && p.eat(.colon)! {
		return p.parse_labeled_statement(node, maybe_name, expr, context)!
	}
	return p.parse_expression_statement(node, expr)!
}

// ends_statement is eat(semi) || insertSemicolon().
fn (mut p Parser) ends_statement() !bool {
	return p.eat(.semi)! || p.can_insert_semicolon()
}

fn (mut p Parser) parse_break_continue_statement(node int, is_break bool) !int {
	p.next(false)!
	mut label := ''
	mut has_label := false
	if p.ends_statement()! {
		p.set_null(node, .label)
	} else if p.typ != .name {
		return p.unexpected()
	} else {
		id := p.parse_ident(true)!
		label = p.name_of(id)
		has_label = true
		p.set_node(node, .label, id)
		p.semicolon()!
	}
	mut found := false
	for lab in p.labels {
		if !has_label || lab.name == label {
			if (lab.kind != '' && (is_break || lab.kind == 'loop')) || (has_label && is_break) {
				found = true
				break
			}
		}
	}
	if !found {
		return p.error_at(p.start_of(node), 'Unsyntactic ' + if is_break {
			'break'
		} else {
			'continue'
		})
	}
	return p.finish_node(node, if is_break { 'BreakStatement' } else { 'ContinueStatement' })
}

fn (mut p Parser) parse_do_statement(node int) !int {
	p.next(false)!
	p.labels << Label{
		kind: 'loop'
	}
	p.set_node(node, .body, p.parse_statement('do', false)!)
	p.labels.pop()
	p.expect(.k_while)!
	p.set_node(node, .test, p.parse_paren_expression()!)
	p.eat(.semi)!
	return p.finish_node(node, 'DoWhileStatement')
}

fn (mut p Parser) parse_for_statement(node int) !int {
	p.next(false)!
	mut await_at := -1
	if p.can_await() && p.eat_contextual('await')! {
		await_at = p.last_tok_start
	}
	p.labels << Label{
		kind: 'loop'
	}
	p.enter_scope(0)
	p.expect(.paren_l)!
	if p.typ == .semi {
		if await_at > -1 {
			return p.unexpected_at(await_at)
		}
		return p.parse_for(node, -1)!
	}
	is_let := p.is_let('')
	if p.typ == .k_var || p.typ == .k_const || is_let {
		init := p.start_node()
		kind := if is_let { 'let' } else { p.value.s }
		p.next(false)!
		p.parse_var(init, true, kind, false)!
		p.finish_node(init, 'VariableDeclaration')
		return p.parse_for_after_init(node, init, await_at)!
	}
	starts_with_let := p.is_contextual('let')
	contains_esc := p.contains_esc
	mut refs := DestructuringErrors{}
	init_pos := p.start
	mut init := if await_at > -1 {
		p.parse_expr_subscripts(mut refs, .await_)!
	} else {
		p.parse_expression(.yes, mut refs)!
	}
	is_for_of := p.typ != .k_in && p.is_contextual('of')
	if p.typ == .k_in || is_for_of {
		if await_at > -1 {
			if p.typ == .k_in {
				return p.unexpected_at(await_at)
			}
			p.set_flag(node, .await_, true)
		} else if is_for_of {
			if p.start_of(init) == init_pos && !contains_esc && p.type_of(init) == 'Identifier'
				&& p.name_of(init) == 'async' {
				return p.unexpected()
			}
			p.set_flag(node, .await_, false)
		}
		if starts_with_let && is_for_of {
			return p.error_at(p.start_of(init), "The left-hand side of a for-of loop may not start with 'let'.")
		}
		p.to_assignable(init, false, refs)!
		p.check_lval_pattern(init, bind_none, mut p.no_clashes)!
		return p.parse_for_in(node, init)!
	}
	p.check_expression_errors(refs)!
	if await_at > -1 {
		return p.unexpected_at(await_at)
	}
	return p.parse_for(node, init)!
}

fn (mut p Parser) parse_for_after_init(node int, init int, await_at int) !int {
	if (p.typ == .k_in || p.is_contextual('of')) && p.list(init, .declarations).len == 1 {
		if p.typ == .k_in {
			if await_at > -1 {
				return p.unexpected_at(await_at)
			}
		} else {
			p.set_flag(node, .await_, await_at > -1)
		}
		return p.parse_for_in(node, init)!
	}
	if await_at > -1 {
		return p.unexpected_at(await_at)
	}
	return p.parse_for(node, init)!
}

fn (mut p Parser) parse_function_statement(node int, is_async bool, declaration_position bool) !int {
	p.next(false)!
	return p.parse_function(node, func_statement | (if declaration_position {
		0
	} else {
		func_hanging_statement
	}), false, is_async, .no)!
}

fn (mut p Parser) parse_if_statement(node int) !int {
	p.next(false)!
	p.set_node(node, .test, p.parse_paren_expression()!)
	p.set_node(node, .consequent, p.parse_statement('if', false)!)
	mut alternate := -1
	if p.eat(.k_else)! {
		alternate = p.parse_statement('if', false)!
	}
	p.set_node(node, .alternate, alternate)
	return p.finish_node(node, 'IfStatement')
}

fn (mut p Parser) parse_return_statement(node int) !int {
	if !p.in_function() {
		return p.error_at(p.start, "'return' outside of function")
	}
	p.next(false)!
	if p.ends_statement()! {
		p.set_null(node, .argument)
	} else {
		p.set_node(node, .argument, p.parse_expression(.no, mut p.no_refs)!)
		p.semicolon()!
	}
	return p.finish_node(node, 'ReturnStatement')
}

fn (mut p Parser) parse_switch_statement(node int) !int {
	p.next(false)!
	p.set_node(node, .discriminant, p.parse_paren_expression()!)
	mut cases := []int{}
	p.expect(.brace_l)!
	p.labels << Label{
		kind: 'switch'
	}
	p.enter_scope(scope_switch)
	mut cur := -1
	mut consequent := []int{}
	mut saw_default := false
	for p.typ != .brace_r {
		if p.typ == .k_case || p.typ == .k_default {
			is_case := p.typ == .k_case
			if cur >= 0 {
				p.set_list(cur, .consequent, consequent)
				p.finish_node(cur, 'SwitchCase')
			}
			cur = p.start_node()
			cases << cur
			consequent = []int{}
			p.set_list(cur, .consequent, consequent)
			p.next(false)!
			if is_case {
				p.set_node(cur, .test, p.parse_expression(.no, mut p.no_refs)!)
			} else {
				if saw_default {
					return p.error_at(p.last_tok_start, 'Multiple default clauses')
				}
				saw_default = true
				p.set_null(cur, .test)
			}
			p.expect(.colon)!
		} else {
			if cur < 0 {
				return p.unexpected()
			}
			consequent << p.parse_statement('', false)!
		}
	}
	p.exit_scope()
	if cur >= 0 {
		p.set_list(cur, .consequent, consequent)
		p.finish_node(cur, 'SwitchCase')
	}
	p.set_list(node, .cases, cases)
	p.next(false)!
	p.labels.pop()
	return p.finish_node(node, 'SwitchStatement')
}

fn (mut p Parser) parse_throw_statement(node int) !int {
	p.next(false)!
	if p.line_break_before() {
		return p.error_at(p.last_tok_end, 'Illegal newline after throw')
	}
	p.set_node(node, .argument, p.parse_expression(.no, mut p.no_refs)!)
	p.semicolon()!
	return p.finish_node(node, 'ThrowStatement')
}

fn (mut p Parser) parse_catch_clause_param() !int {
	param := p.parse_binding_atom()!
	simple := p.type_of(param) == 'Identifier'
	p.enter_scope(if simple { scope_simple_catch } else { 0 })
	p.check_lval_pattern(param, if simple { bind_simple_catch } else { bind_lexical }, mut
		p.no_clashes)!
	if p.ts {
		typ := p.ts_try_parse_type_annotation()!
		if typ >= 0 {
			p.set_node(param, .type_annotation, typ)
			p.nodes[param].end = p.last_tok_end
		}
	}
	p.expect(.paren_r)!
	return param
}

fn (mut p Parser) parse_try_statement(node int) !int {
	p.next(false)!
	p.set_node(node, .block, p.parse_block(true)!)
	mut handler := -1
	if p.typ == .k_catch {
		clause := p.start_node()
		p.next(false)!
		if p.eat(.paren_l)! {
			p.set_node(clause, .param, p.parse_catch_clause_param()!)
		} else {
			p.set_null(clause, .param)
			p.enter_scope(0)
		}
		p.set_node(clause, .body, p.parse_block(false)!)
		p.exit_scope()
		handler = p.finish_node(clause, 'CatchClause')
	}
	p.set_node(node, .handler, handler)
	mut finalizer := -1
	if p.eat(.k_finally)! {
		finalizer = p.parse_block(true)!
	}
	p.set_node(node, .finalizer, finalizer)
	if handler < 0 && finalizer < 0 {
		return p.error_at(p.start_of(node), 'Missing catch or finally clause')
	}
	return p.finish_node(node, 'TryStatement')
}

fn (mut p Parser) parse_var_statement(node int, kind string, allow_missing_initializer bool) !int {
	if p.ts {
		return p.ts_parse_var_statement(node, kind, allow_missing_initializer)!
	}
	p.next(false)!
	p.parse_var(node, false, kind, allow_missing_initializer)!
	p.semicolon()!
	return p.finish_node(node, 'VariableDeclaration')
}

fn (mut p Parser) parse_while_statement(node int) !int {
	p.next(false)!
	p.set_node(node, .test, p.parse_paren_expression()!)
	p.labels << Label{
		kind: 'loop'
	}
	p.set_node(node, .body, p.parse_statement('while', false)!)
	p.labels.pop()
	return p.finish_node(node, 'WhileStatement')
}

fn (mut p Parser) parse_with_statement(node int) !int {
	if p.strict {
		return p.error_at(p.start, "'with' in strict mode")
	}
	p.next(false)!
	p.set_node(node, .object, p.parse_paren_expression()!)
	p.set_node(node, .body, p.parse_statement('with', false)!)
	return p.finish_node(node, 'WithStatement')
}

fn (mut p Parser) parse_labeled_statement(node int, maybe_name string, expr int, context string) !int {
	for label in p.labels {
		if label.name == maybe_name {
			return p.error_at(p.start_of(expr), "Label '${maybe_name}' is already declared")
		}
	}
	kind := if p.typ.info().is_loop {
		'loop'
	} else if p.typ == .k_switch {
		'switch'
	} else {
		''
	}
	for i := p.labels.len - 1; i >= 0; i-- {
		if p.labels[i].statement_start != p.start_of(node) {
			break
		}
		p.labels[i].statement_start = p.start
		p.labels[i].kind = kind
	}
	p.labels << Label{
		name:            maybe_name
		kind:            kind
		statement_start: p.start
	}
	body := p.parse_statement(if context.contains('label') { context } else { context + 'label' },
		false)!
	p.set_node(node, .body, body)
	p.labels.pop()
	p.set_node(node, .label, expr)
	return p.finish_node(node, 'LabeledStatement')
}

fn (mut p Parser) parse_expression_statement(node int, expr int) !int {
	if p.ts && p.type_of(expr) == 'Identifier' {
		decl := p.ts_parse_expression_statement(node, expr)!
		if decl >= 0 {
			return decl
		}
	}
	p.set_node(node, .expression, expr)
	p.semicolon()!
	return p.finish_node(node, 'ExpressionStatement')
}

fn (mut p Parser) parse_block(new_scope bool) !int {
	node := p.start_node()
	return p.parse_block_at(node, new_scope, false)!
}

fn (mut p Parser) parse_block_at(node int, new_scope bool, exit_strict bool) !int {
	p.expect(.brace_l)!
	if new_scope {
		p.enter_scope(0)
	}
	mut body := []int{}
	for p.typ != .brace_r {
		body << p.parse_statement('', false)!
	}
	p.set_list(node, .body, body)
	if exit_strict {
		p.strict = false
	}
	p.next(false)!
	if new_scope {
		p.exit_scope()
	}
	return p.finish_node(node, 'BlockStatement')
}

fn (mut p Parser) parse_for(node int, init int) !int {
	p.set_node(node, .init, init)
	p.expect(.semi)!
	mut test := -1
	if p.typ != .semi {
		test = p.parse_expression(.no, mut p.no_refs)!
	}
	p.set_node(node, .test, test)
	p.expect(.semi)!
	mut update := -1
	if p.typ != .paren_r {
		update = p.parse_expression(.no, mut p.no_refs)!
	}
	p.set_node(node, .update, update)
	p.expect(.paren_r)!
	p.set_node(node, .body, p.parse_statement('for', false)!)
	p.exit_scope()
	p.labels.pop()
	return p.finish_node(node, 'ForStatement')
}

fn (mut p Parser) parse_for_in(node int, init int) !int {
	is_for_in := p.typ == .k_in
	p.next(false)!
	if p.type_of(init) == 'VariableDeclaration' {
		first := p.list(init, .declarations)[0]
		if p.get(first, .init) >= 0 && (!is_for_in || p.strict || p.text(init, .kind) != 'var'
			|| p.type_of(p.get(first, .id)) != 'Identifier') {
			return p.error_at(p.start_of(init), (if is_for_in { 'for-in' } else { 'for-of' }) +
				' loop variable declaration may not have an initializer')
		}
	}
	p.set_node(node, .left, init)
	right := if is_for_in {
		p.parse_expression(.no, mut p.no_refs)!
	} else {
		p.parse_assign(.no)!
	}
	p.set_node(node, .right, right)
	p.expect(.paren_r)!
	p.set_node(node, .body, p.parse_statement('for', false)!)
	p.exit_scope()
	p.labels.pop()
	return p.finish_node(node, if is_for_in { 'ForInStatement' } else { 'ForOfStatement' })
}

fn (mut p Parser) parse_var(node int, is_for bool, kind string, allow_missing_initializer bool) ! {
	mut declarations := []int{}
	p.set_str(node, .kind, kind)
	for {
		decl := p.start_node()
		p.parse_var_id(decl, kind)!
		id := p.get(decl, .id)
		if p.eat(.eq)! {
			init := p.parse_assign(if is_for { ForInit.yes } else { ForInit.no })!
			p.set_node(decl, .init, init)
		} else if !allow_missing_initializer && (kind == 'const' || p.type_of(id) != 'Identifier')
			&& !(is_for && (p.typ == .k_in || p.is_contextual('of'))) {
			return p.error_at(p.last_tok_end, if p.type_of(id) != 'Identifier' {
				'Complex binding patterns require an initialization value'
			} else {
				'Missing initializer in ${kind} declaration'
			})
		} else {
			p.set_null(decl, .init)
		}
		declarations << p.finish_node(decl, 'VariableDeclarator')
		if !p.eat(.comma)! {
			break
		}
	}
	p.set_list(node, .declarations, declarations)
}

fn (mut p Parser) parse_var_id(decl int, kind string) ! {
	id := p.parse_binding_atom()!
	p.set_node(decl, .id, id)
	p.check_lval_pattern(id, if kind == 'var' { bind_var } else { bind_lexical }, mut p.no_clashes)!
	if p.ts {
		p.ts_after_var_id(decl, id)!
	}
}

const func_statement = 1
const func_hanging_statement = 2
const func_nullable_id = 4

fn (mut p Parser) parse_function(node int, statement int, allow_expression_body bool, is_async bool, for_init ForInit) !int {
	if p.ts {
		return p.ts_parse_function(node, statement, allow_expression_body, is_async, for_init)!
	}
	p.init_function(node)
	if p.typ == .star && statement & func_hanging_statement != 0 {
		return p.unexpected()
	}
	generator := p.eat(.star)!
	p.set_flag(node, .generator, generator)
	p.set_flag(node, .async, is_async)
	if statement & func_statement != 0 {
		mut id := -1
		if statement & func_nullable_id == 0 || p.typ == .name {
			id = p.parse_ident(false)!
		}
		p.set_node(node, .id, id)
		if id >= 0 && statement & func_hanging_statement == 0 {
			p.check_lval_simple(id, p.function_binding(generator, is_async), mut p.no_clashes)!
		}
	}
	old_yield_pos, old_await_pos, old_await_ident_pos := p.yield_pos, p.await_pos, p.await_ident_pos
	p.yield_pos = 0
	p.await_pos = 0
	p.await_ident_pos = 0
	p.enter_scope(function_flags(is_async, generator))
	if statement & func_statement == 0 {
		mut id := -1
		if p.typ == .name {
			id = p.parse_ident(false)!
		}
		p.set_node(node, .id, id)
	}
	p.parse_function_params(node)!
	p.parse_function_body(node, allow_expression_body, false, for_init, .plain)!
	p.yield_pos = old_yield_pos
	p.await_pos = old_await_pos
	p.await_ident_pos = old_await_ident_pos
	return p.finish_node(node, if statement & func_statement != 0 {
		'FunctionDeclaration'
	} else {
		'FunctionExpression'
	})
}

// function_binding is what the name of a function declaration is bound as.
fn (p &Parser) function_binding(generator bool, is_async bool) int {
	if p.strict || generator || is_async {
		return if p.treat_functions_as_var() { bind_var } else { bind_lexical }
	}
	return bind_function
}

fn (mut p Parser) parse_function_params(node int) ! {
	if p.ts {
		type_parameters := p.ts_try_parse_type_parameters(.const_)!
		if type_parameters >= 0 {
			p.set_node(node, .type_parameters, type_parameters)
		}
	}
	p.base_parse_function_params(node)!
}

fn (mut p Parser) base_parse_function_params(node int) ! {
	p.expect(.paren_l)!
	p.set_list(node, .params, p.parse_binding_list(.paren_r, false, true, false)!)
	p.check_yield_await_in_default_params()!
}

// ---------------------------------------------------------------------------------------------
// Classes. The isStatement argument is one of these.

const class_expression = 0
const class_statement = 1
const class_nullable_id = 2

fn (mut p Parser) parse_class(node int, is_statement int) !int {
	if p.ts {
		return p.ts_parse_class(node, is_statement)!
	}
	p.next(false)!
	old_strict := p.strict
	p.strict = true
	p.parse_class_id(node, is_statement)!
	p.parse_class_super(node)!
	p.enter_class_body()
	class_body := p.start_node()
	mut had_constructor := false
	mut body := []int{}
	p.expect(.brace_l)!
	for p.typ != .brace_r {
		element := p.parse_class_element(p.get(node, .super_class) >= 0)!
		if element < 0 {
			continue
		}
		body << element
		if p.type_of(element) == 'MethodDefinition' && p.text(element, .kind) == 'constructor' {
			if had_constructor {
				return p.error_at(p.start_of(element), 'Duplicate constructor in the same class')
			}
			had_constructor = true
		} else {
			p.check_private_name(element)!
		}
	}
	p.strict = old_strict
	p.next(false)!
	p.set_list(class_body, .body, body)
	p.set_node(node, .body, p.finish_node(class_body, 'ClassBody'))
	p.exit_class_body()!
	return p.finish_node(node, if is_statement != class_expression {
		'ClassDeclaration'
	} else {
		'ClassExpression'
	})
}

// check_private_name is isPrivateNameConflicted, and the error it leads to.
fn (mut p Parser) check_private_name(element int) ! {
	key := p.get(element, .key)
	if key < 0 || p.type_of(key) != 'PrivateIdentifier' {
		return
	}
	name := p.name_of(key)
	top := p.private_names.len - 1
	curr := p.private_names[top].state(name)
	mut next := 'true'
	kind := p.text(element, .kind)
	if p.type_of(element) == 'MethodDefinition' && (kind == 'get' || kind == 'set') {
		next = (if p.flag(element, .static_) { 's' } else { 'i' }) + kind
	}
	if (curr == 'iget' && next == 'iset') || (curr == 'iset' && next == 'iget')
		|| (curr == 'sget' && next == 'sset') || (curr == 'sset' && next == 'sget') {
		next = 'true'
	} else if curr != '' {
		return p.error_at(p.start_of(key), "Identifier '#${name}' has already been declared")
	}
	p.private_names[top].declared << name
	p.private_names[top].states << next
}

fn (mut p Parser) parse_class_element(constructor_allows_super bool) !int {
	if p.ts {
		return p.ts_parse_class_element(constructor_allows_super)!
	}
	if p.eat(.semi)! {
		return -1
	}
	node := p.start_node()
	mut key_name := ''
	mut is_static := false
	if p.eat_contextual('static')! {
		if p.eat(.brace_l)! {
			p.parse_class_static_block(node)!
			return node
		}
		if p.is_class_element_name_start() || p.typ == .star {
			is_static = true
		} else {
			key_name = 'static'
		}
	}
	p.set_flag(node, .static_, is_static)
	kind, is_generator, is_async := p.parse_class_element_head(node, key_name)!
	if p.typ == .paren_l || kind != 'method' || is_generator || is_async {
		return p.parse_class_method_element(node, kind, is_generator, is_async, constructor_allows_super)!
	}
	p.parse_class_field(node)!
	return node
}

// parse_class_element_head reads `async`, `*`, `get`, `set` and the name of an element (`key_name`: the
// name, when a word before it was it): the kind of a method, and whether it is a generator and async.
fn (mut p Parser) parse_class_element_head(node int, key_name_ string) !(string, bool, bool) {
	mut key_name := key_name_
	mut kind := 'method'
	mut is_generator := false
	mut is_async := false
	if key_name == '' && p.eat_contextual('async')! {
		if (p.is_class_element_name_start() || p.typ == .star) && !p.can_insert_semicolon() {
			is_async = true
		} else {
			key_name = 'async'
		}
	}
	if key_name == '' && p.eat(.star)! {
		is_generator = true
	}
	if key_name == '' && !is_async && !is_generator {
		last_value := p.value.s
		if p.eat_contextual('get')! || p.eat_contextual('set')! {
			if p.is_class_element_name_start() {
				kind = last_value
			} else {
				key_name = last_value
			}
		}
	}
	if key_name != '' {
		p.set_flag(node, .computed, false)
		key := p.start_node_at(p.last_tok_start)
		p.set_str(key, .name, key_name)
		p.set_node(node, .key, p.finish_node(key, 'Identifier'))
	} else {
		p.parse_class_element_name(node)!
	}
	return kind, is_generator, is_async
}

fn (mut p Parser) parse_class_method_element(node int, kind string, is_generator bool, is_async bool, constructor_allows_super bool) !int {
	is_constructor := !p.flag(node, .static_) && p.check_key_name(node, 'constructor')
	if is_constructor && kind != 'method' {
		return p.error_at(p.start_of(p.get(node, .key)), "Constructor can't have get/set modifier")
	}
	p.set_str(node, .kind, if is_constructor { 'constructor' } else { kind })
	p.parse_class_method(node, is_generator, is_async, is_constructor && constructor_allows_super)!
	return node
}

fn (p &Parser) is_class_element_name_start() bool {
	return p.typ in [.name, .private_id, .num, .string_, .bracket_l] || p.typ.is_keyword()
		|| p.typ.is_ts_word()
}

fn (mut p Parser) parse_class_element_name(element int) ! {
	if p.typ == .private_id {
		if p.value.s == 'constructor' {
			return p.error_at(p.start, "Classes can't have an element named '#constructor'")
		}
		p.set_flag(element, .computed, false)
		p.set_node(element, .key, p.parse_private_ident()!)
	} else {
		p.parse_property_name(element)!
	}
}

fn (mut p Parser) parse_class_method(method int, is_generator bool, is_async bool, allows_direct_super bool) ! {
	if p.ts {
		p.ts_before_class_method(method)!
	}
	key := p.get(method, .key)
	kind := p.text(method, .kind)
	if kind == 'constructor' {
		if is_generator {
			return p.error_at(p.start_of(key), "Constructor can't be a generator")
		}
		if is_async {
			return p.error_at(p.start_of(key), "Constructor can't be an async method")
		}
	} else if p.flag(method, .static_) && p.check_key_name(method, 'prototype') {
		return p.error_at(p.start_of(key), 'Classes may not have a static property named prototype')
	}
	value := p.parse_method(is_generator, is_async, allows_direct_super, method)!
	p.set_node(method, .value, value)
	params := p.list(value, .params)
	if kind == 'get' && params.len != 0 {
		return p.error_at(p.start_of(value), 'getter should have no params')
	}
	if kind == 'set' && params.len != 1 {
		return p.error_at(p.start_of(value), 'setter should have exactly one param')
	}
	if kind == 'set' && p.type_of(params[0]) == 'RestElement' {
		return p.error_at(p.start_of(params[0]), 'Setter cannot use rest params')
	}
	p.finish_node(method, 'MethodDefinition')
}

fn (mut p Parser) parse_class_field(field int) ! {
	if p.ts {
		p.ts_before_class_field(field)!
	}
	key := p.get(field, .key)
	if p.check_key_name(field, 'constructor') {
		return p.error_at(p.start_of(key), "Classes can't have a field named 'constructor'")
	}
	if p.flag(field, .static_) && p.check_key_name(field, 'prototype') {
		return p.error_at(p.start_of(key), "Classes can't have a static field named 'prototype'")
	}
	if p.eat(.eq)! {
		p.enter_scope(scope_class_field_init | scope_super)
		p.set_node(field, .value, p.parse_assign(.no)!)
		p.exit_scope()
	} else {
		p.set_null(field, .value)
	}
	p.semicolon()!
	p.finish_node(field, 'PropertyDefinition')
}

fn (mut p Parser) parse_class_static_block(node int) ! {
	mut body := []int{}
	old_labels := p.labels
	p.labels = []
	p.enter_scope(scope_class_static_block | scope_super)
	for p.typ != .brace_r {
		body << p.parse_statement('', false)!
	}
	p.next(false)!
	p.exit_scope()
	p.labels = old_labels
	p.set_list(node, .body, body)
	p.finish_node(node, 'StaticBlock')
}

fn (mut p Parser) parse_class_id(node int, is_statement int) ! {
	if p.ts && is_statement == class_expression && p.is_contextual('implements') {
		return
	}
	if p.typ == .name {
		id := p.parse_ident(false)!
		p.set_node(node, .id, id)
		if is_statement != class_expression {
			p.check_lval_simple(id, bind_lexical, mut p.no_clashes)!
		} else if p.is_reserved_strict_bind(p.name_of(id)) {
			return p.error_at(p.start_of(id), 'Binding ${p.name_of(id)} in strict mode')
		}
	} else {
		if is_statement == class_statement {
			return p.unexpected()
		}
		p.set_null(node, .id)
	}
	if p.ts {
		type_parameters := p.ts_try_parse_type_parameters(.class_)!
		if type_parameters >= 0 {
			p.set_node(node, .type_parameters, type_parameters)
		}
	}
}

fn (mut p Parser) parse_class_super(node int) ! {
	mut super_class := -1
	if p.eat(.k_extends)! {
		super_class = p.parse_expr_subscripts(mut p.no_refs, .no)!
	}
	p.set_node(node, .super_class, super_class)
	if p.ts {
		p.ts_after_class_super(node, super_class)!
	}
}

fn (mut p Parser) enter_class_body() {
	p.private_names << PrivateNames{}
}

fn (mut p Parser) exit_class_body() ! {
	names := p.private_names.pop()
	for id in names.used {
		name := p.name_of(id)
		if name !in names.declared {
			if p.private_names.len > 0 {
				p.private_names[p.private_names.len - 1].used << id
			} else {
				return p.error_at(p.start_of(id), "Private field '#${name}' must be declared in an enclosing class")
			}
		}
	}
}

fn (p &Parser) check_key_name(node int, name string) bool {
	if p.flag(node, .computed) {
		return false
	}
	key := p.get(node, .key)
	return match p.type_of(key) {
		'Identifier' { p.name_of(key) == name }
		'Literal' { p.text(key, .value) == name }
		else { false }
	}
}

// ---------------------------------------------------------------------------------------------
// Modules. acorn passes `exports` to the statements of a program only (has_exports).

fn (mut p Parser) parse_export_all_declaration(node int) !int {
	if p.eat_contextual('as')! {
		exported := p.parse_module_export_name()!
		p.set_node(node, .exported, exported)
		p.check_export(p.export_name(exported), p.last_tok_start)!
	} else {
		p.set_null(node, .exported)
	}
	p.expect_contextual('from')!
	if p.typ != .string_ {
		return p.unexpected()
	}
	p.set_node(node, .source, p.parse_expr_atom(mut p.no_refs, .no, false)!)
	p.parse_with_clause(node)!
	p.semicolon()!
	return p.finish_node(node, 'ExportAllDeclaration')
}

fn (mut p Parser) parse_export(node int) !int {
	if p.ts {
		return p.ts_parse_export(node)!
	}
	p.next(false)!
	return p.parse_export_rest(node)!
}

// parse_export_rest is parseExport after the `export` (and `type`).
fn (mut p Parser) parse_export_rest(node int) !int {
	if p.eat(.star)! {
		return p.parse_export_all_declaration(node)!
	}
	if p.eat(.k_default)! {
		p.check_export('default', p.last_tok_start)!
		p.set_node(node, .declaration, p.parse_export_default_declaration()!)
		return p.finish_node(node, 'ExportDefaultDeclaration')
	}
	if p.should_parse_export_statement() {
		declaration := if p.ts {
			p.ts_parse_export_declaration(node)!
		} else {
			p.parse_statement('', false)!
		}
		p.set_node(node, .declaration, declaration)
		if p.type_of(declaration) == 'VariableDeclaration' {
			for decl in p.list(declaration, .declarations) {
				p.check_pattern_export(p.get(decl, .id))!
			}
		} else {
			id := p.get(declaration, .id)
			if id >= 0 {
				p.check_export(p.export_name(id), p.start_of(id))!
			}
		}
		p.set_list(node, .specifiers, [])
		p.set_null(node, .source)
	} else {
		p.set_null(node, .declaration)
		specifiers := p.parse_export_specifiers()!
		p.set_list(node, .specifiers, specifiers)
		if p.eat_contextual('from')! {
			if p.typ != .string_ {
				return p.unexpected()
			}
			p.set_node(node, .source, p.parse_expr_atom(mut p.no_refs, .no, false)!)
			p.parse_with_clause(node)!
		} else {
			for spec in specifiers {
				local := p.get(spec, .local)
				if p.type_of(local) == 'Literal' {
					return p.error_at(p.start_of(local), 'A string literal cannot be used as an exported binding without `from`.')
				}
				p.check_unreserved(local)!
			}
			p.set_null(node, .source)
		}
		p.semicolon()!
	}
	return p.finish_node(node, 'ExportNamedDeclaration')
}

fn (mut p Parser) parse_export_default_declaration() !int {
	if p.ts {
		declaration := p.ts_parse_export_default_declaration()!
		if declaration >= 0 {
			return declaration
		}
	}
	is_async := p.typ != .k_function && p.is_async_function()
	if p.typ == .k_function || is_async {
		node := p.start_node()
		p.next(false)!
		if is_async {
			p.next(false)!
		}
		return p.parse_function(node, func_statement | func_nullable_id, false, is_async, .no)!
	}
	if p.typ == .k_class {
		node := p.start_node()
		return p.parse_class(node, class_nullable_id)!
	}
	declaration := p.parse_assign(.no)!
	p.semicolon()!
	return declaration
}

fn (p &Parser) export_name(name int) string {
	return if p.type_of(name) == 'Identifier' { p.name_of(name) } else { p.text(name, .value) }
}

fn (mut p Parser) check_export(name string, pos int) ! {
	if !p.has_exports {
		return
	}
	// acorn-typescript lets a name be exported twice.
	if !p.ts && name in p.exports {
		return p.error_at(pos, "Duplicate export '${name}'")
	}
	p.exports[name] = true
}

fn (mut p Parser) check_pattern_export(pat int) ! {
	match p.type_of(pat) {
		'Identifier' {
			p.check_export(p.name_of(pat), p.start_of(pat))!
		}
		'ObjectPattern' {
			for prop in p.list(pat, .properties) {
				p.check_pattern_export(prop)!
			}
		}
		'ArrayPattern' {
			for elt in p.list(pat, .elements) {
				if elt >= 0 {
					p.check_pattern_export(elt)!
				}
			}
		}
		'Property' {
			p.check_pattern_export(p.get(pat, .value))!
		}
		'AssignmentPattern' {
			p.check_pattern_export(p.get(pat, .left))!
		}
		'RestElement' {
			p.check_pattern_export(p.get(pat, .argument))!
		}
		else {}
	}
}

fn (p &Parser) should_parse_export_statement() bool {
	if p.ts && (token_is_ts_declaration_start(p.typ) || p.typ == .at) {
		return true
	}
	return p.typ in [.k_var, .k_const, .k_class, .k_function] || p.is_let('')
		|| p.is_async_function()
}

fn (mut p Parser) parse_export_specifier() !int {
	if p.ts && p.typ == .ts_type && !p.contains_esc {
		return p.ts_parse_type_export_specifier()!
	}
	node := p.start_node()
	local := p.parse_module_export_name()!
	p.set_node(node, .local, local)
	mut exported := local
	if p.eat_contextual('as')! {
		exported = p.parse_module_export_name()!
	}
	p.set_node(node, .exported, exported)
	p.check_export(p.export_name(exported), p.start_of(exported))!
	return p.finish_node(node, 'ExportSpecifier')
}

fn (mut p Parser) parse_export_specifiers() ![]int {
	mut nodes := []int{}
	mut first := true
	p.expect(.brace_l)!
	for !p.eat(.brace_r)! {
		if first {
			first = false
		} else {
			p.expect(.comma)!
			if p.after_trailing_comma(.brace_r, false)! {
				break
			}
		}
		nodes << p.parse_export_specifier()!
	}
	return nodes
}

fn (mut p Parser) parse_import(node int) !int {
	if p.ts {
		return p.ts_parse_import(node)!
	}
	p.next(false)!
	p.parse_import_rest(node)!
	return p.finish_node(node, 'ImportDeclaration')
}

// parse_import_rest is parseImport after the `import` (and `type`), without finishing the node.
fn (mut p Parser) parse_import_rest(node int) ! {
	if p.typ == .string_ {
		p.set_list(node, .specifiers, [])
	} else {
		p.set_list(node, .specifiers, p.parse_import_specifiers()!)
		p.expect_contextual('from')!
		if p.typ != .string_ {
			return p.unexpected()
		}
	}
	p.set_node(node, .source, p.parse_expr_atom(mut p.no_refs, .no, false)!)
	p.parse_with_clause(node)!
	p.semicolon()!
}

fn (mut p Parser) parse_import_specifier() !int {
	if p.ts && p.typ == .ts_type && !p.contains_esc {
		return p.ts_parse_type_import_specifier()!
	}
	node := p.start_node()
	imported := p.parse_module_export_name()!
	p.set_node(node, .imported, imported)
	mut local := imported
	if p.eat_contextual('as')! {
		local = p.parse_ident(false)!
	} else {
		p.check_unreserved(imported)!
	}
	p.set_node(node, .local, local)
	p.check_lval_simple(local, bind_lexical, mut p.no_clashes)!
	return p.finish_node(node, 'ImportSpecifier')
}

fn (mut p Parser) parse_import_binding(node int, typ string) !int {
	local := p.parse_ident(false)!
	p.set_node(node, .local, local)
	p.check_lval_simple(local, bind_lexical, mut p.no_clashes)!
	return p.finish_node(node, typ)
}

fn (mut p Parser) parse_import_specifiers() ![]int {
	mut nodes := []int{}
	if p.typ == .name || p.typ.is_ts_word() {
		node := p.start_node()
		nodes << p.parse_import_binding(node, 'ImportDefaultSpecifier')!
		if !p.eat(.comma)! {
			return nodes
		}
	}
	if p.typ == .star {
		node := p.start_node()
		p.next(false)!
		p.expect_contextual('as')!
		nodes << p.parse_import_binding(node, 'ImportNamespaceSpecifier')!
		return nodes
	}
	p.expect(.brace_l)!
	mut first := true
	for !p.eat(.brace_r)! {
		if first {
			first = false
		} else {
			p.expect(.comma)!
			if p.after_trailing_comma(.brace_r, false)! {
				break
			}
		}
		nodes << p.parse_import_specifier()!
	}
	return nodes
}

fn (mut p Parser) parse_with_clause(node int) ! {
	if p.ts {
		p.ts_parse_import_attributes(node)!
		return
	}
	mut attributes := []int{}
	if p.eat(.k_with)! {
		p.expect(.brace_l)!
		mut keys := []string{}
		mut first := true
		for !p.eat(.brace_r)! {
			if first {
				first = false
			} else {
				p.expect(.comma)!
				if p.after_trailing_comma(.brace_r, false)! {
					break
				}
			}
			attribute := p.parse_import_attribute()!
			key := p.get(attribute, .key)
			name := p.export_name(key)
			if name in keys {
				return p.error_at(p.start_of(key), "Duplicate attribute key '${name}'")
			}
			keys << name
			attributes << attribute
		}
	}
	p.set_list(node, .attributes, attributes)
}

fn (mut p Parser) parse_import_attribute() !int {
	node := p.start_node()
	key := if p.typ == .string_ {
		p.parse_expr_atom(mut p.no_refs, .no, false)!
	} else {
		p.parse_ident(true)!
	}
	p.set_node(node, .key, key)
	p.expect(.colon)!
	if p.typ != .string_ {
		return p.unexpected()
	}
	p.set_node(node, .value, p.parse_expr_atom(mut p.no_refs, .no, false)!)
	return p.finish_node(node, 'ImportAttribute')
}

fn (mut p Parser) parse_module_export_name() !int {
	if p.typ == .string_ {
		value := p.value.s
		node := p.parse_literal()!
		if has_lone_surrogate(value) {
			return p.error_at(p.start_of(node), 'An export name cannot include a lone surrogate.')
		}
		return node
	}
	return p.parse_ident(true)!
}

// adapt_directive_prologue marks the directives a body starts with.
fn (mut p Parser) adapt_directive_prologue(statements []int) {
	for statement in statements {
		if p.type_of(statement) != 'ExpressionStatement' {
			break
		}
		expression := p.get(statement, .expression)
		value := p.prop(expression, .value) or { break }
		quote := p.byte_at(p.start_of(statement))
		if p.type_of(expression) != 'Literal' || value.kind != .str || (quote != `"` && quote != `'`) {
			break
		}
		raw := p.text(expression, .raw)
		p.set_str(statement, .directive, raw[1..raw.len - 1])
	}
}
