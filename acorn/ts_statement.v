module acorn

// The statements, declarations and classes of @sveltejs/acorn-typescript 1.0.13 (index.ts, decorators.ts,
// import-assertions.ts).

const scope_ts_other = 1 << 20
const scope_ts_module = 1 << 21

const bind_ts_type = 6
const bind_ts_interface = 7
const bind_flags_ts_export_only = 1024
const bind_ts_namespace = 8 | bind_flags_ts_export_only
const bind_flags_ts_enum = 256
const bind_ts_enum = bind_lexical | bind_flags_ts_enum

fn (mut p Parser) ts_declare_name(name string, binding int, pos int) ! {
	if binding & bind_flags_ts_export_only != 0 {
		return
	}
	top := p.scopes.len - 1
	if binding == bind_ts_type || binding == bind_ts_interface {
		if binding == bind_ts_type && name in p.scopes[top].types {
			return p.error_at(pos, "type '${name}' has already been declared.")
		}
		p.scopes[top].types << name
	} else if binding & bind_flags_ts_enum != 0 {
		if name in p.scopes[top].enums {
			return
		}
		p.base_declare_name(name, bind_lexical, pos)!
		p.scopes[top].enums << name
	} else {
		p.base_declare_name(name, binding, pos)!
	}
}

// ---------------------------------------------------------------------------------------------
// Decorators.

fn (mut p Parser) take_decorators(node int) {
	top := p.decorators.len - 1
	if p.decorators[top].len > 0 {
		p.set_list(node, .decorators, p.decorators[top])
		p.nodes[node].start = p.start_of(p.decorators[top][0])
		p.decorators[top] = []int{}
	}
}

fn (mut p Parser) parse_decorators(allow_export bool) ! {
	top := p.decorators.len - 1
	for p.typ == .at {
		decorator := p.parse_decorator()!
		p.decorators[top] << decorator
	}
	if p.typ == .k_export {
		if !allow_export {
			return p.unexpected()
		}
	} else if !p.can_have_leading_decorator()! {
		return p.error_at(p.start, 'Leading decorators must be attached to a class declaration.')
	}
}

fn (mut p Parser) is_abstract_class() !bool {
	if !p.is_ts_word(.ts_abstract) {
		return false
	}
	ahead := p.lookahead(1)!
	return ahead.typ == .k_class
}

fn (mut p Parser) can_have_leading_decorator() !bool {
	if p.typ == .k_class || p.is_abstract_class()! {
		return true
	}
	if !p.is_ts_word(.ts_declare) {
		return false
	}
	after := p.next_token_start()
	return p.is_unparsed_contextual(after, 'class') || (p.is_unparsed_contextual(after, 'abstract')
		&& p.is_unparsed_contextual(skip_whitespace(p.input, after + 8), 'class'))
}

fn (mut p Parser) parse_decorator() !int {
	node := p.start_node()
	p.next(false)!
	p.decorators << []int{}
	start := p.start
	mut expr := -1
	if p.typ == .paren_l {
		p.next(false)!
		expr = p.parse_expression(.no, mut p.no_refs)!
		p.expect(.paren_r)!
		if p.preserve_parens {
			par := p.start_node_at(start)
			p.set_node(par, .expression, expr)
			expr = p.finish_node(par, 'ParenthesizedExpression')
		}
	} else {
		expr = p.parse_ident(false)!
		for p.eat(.dot)! {
			member := p.start_node_at(start)
			p.set_node(member, .object, expr)
			p.set_node(member, .property, p.parse_ident(true)!)
			p.set_flag(member, .computed, false)
			expr = p.finish_node(member, 'MemberExpression')
		}
	}
	p.set_node(node, .expression, p.parse_maybe_decorator_arguments(expr)!)
	p.decorators.pop()
	return p.finish_node(node, 'Decorator')
}

fn (mut p Parser) parse_maybe_decorator_arguments(expr int) !int {
	mut type_arguments := -1
	if p.ts_match_left_relational() || p.typ == .bit_shift {
		type_arguments = p.ts_parse_type_arguments_in_expression()!
	}
	if p.eat(.paren_l)! {
		node := p.start_node_at(p.start_of(expr))
		p.set_node(node, .callee, expr)
		p.set_list(node, .arguments, p.parse_expr_list(.paren_r, false, false, mut p.no_refs)!)
		if type_arguments >= 0 {
			p.set_node(node, .type_arguments, type_arguments)
		}
		return p.finish_node(node, 'CallExpression')
	}
	if type_arguments >= 0 {
		node := p.start_node_at(p.start_of(expr))
		p.set_node(node, .expression, expr)
		p.set_node(node, .type_arguments, type_arguments)
		return p.finish_node(node, 'TSInstantiationExpression')
	}
	return expr
}

// ---------------------------------------------------------------------------------------------
// Statements.

fn (mut p Parser) ts_parse_statement(context string, top_level bool) !int {
	if p.typ == .at {
		p.parse_decorators(true)!
	}
	if p.typ == .k_const && p.is_lookahead_contextual('enum') {
		node := p.start_node()
		p.next(false)!
		return p.ts_parse_enum_declaration(node, true, false)!
	}
	if p.is_ts_word(.ts_enum) {
		node := p.start_node()
		return p.ts_parse_enum_declaration(node, false, false)!
	}
	if p.is_ts_word(.ts_interface) && !p.has_following_line_break() {
		node := p.start_node()
		return p.ts_parse_interface_declaration(node, false)!
	}
	return p.base_parse_statement(context, top_level)!
}

fn (mut p Parser) ts_parse_enum_member() !int {
	node := p.start_node()
	id := if p.typ == .string_ { p.parse_literal()! } else { p.parse_ident(true)! }
	p.set_node(node, .id, id)
	if p.eat(.eq)! {
		p.set_node(node, .initializer, p.parse_assign(.no)!)
	}
	return p.finish_node(node, 'TSEnumMember')
}

fn (mut p Parser) ts_parse_enum_declaration(node int, is_const bool, declare bool) !int {
	if is_const {
		p.set_flag(node, .const_, true)
	}
	if declare {
		p.set_flag(node, .declare, true)
	}
	p.expect_contextual('enum')!
	id := p.parse_ident(false)!
	p.set_node(node, .id, id)
	p.check_lval_simple(id, bind_ts_enum, mut p.no_clashes)!
	p.expect(.brace_l)!
	p.set_list(node, .members, p.ts_parse_delimited_list(.enum_member, .no_modifiers)!)
	p.expect(.brace_r)!
	return p.finish_node(node, 'TSEnumDeclaration')
}

fn (mut p Parser) ts_parse_module_block() !int {
	node := p.start_node()
	p.enter_scope(scope_ts_other)
	p.expect(.brace_l)!
	mut body := []int{}
	for p.typ != .brace_r {
		body << p.parse_statement('', true)!
	}
	p.next(false)!
	p.exit_scope()
	p.set_list(node, .body, body)
	return p.finish_node(node, 'TSModuleBlock')
}

// ts_parse_module_body is the block of a module, in the scope of one.
fn (mut p Parser) ts_parse_module_body(node int) ! {
	p.enter_scope(scope_ts_module | scope_class_static_block)
	p.set_node(node, .body, p.ts_parse_module_block()!)
	p.exit_scope()
}

fn (mut p Parser) ts_parse_ambient_external_module_declaration(node int) !int {
	if p.is_ts_word(.ts_global) {
		p.set_flag(node, .global, true)
		p.set_node(node, .id, p.parse_ident(false)!)
	} else if p.typ == .string_ {
		p.set_node(node, .id, p.parse_literal()!)
	} else {
		return p.unexpected()
	}
	if p.typ == .brace_l {
		p.ts_parse_module_body(node)!
	} else {
		p.semicolon()!
	}
	return p.finish_node(node, 'TSModuleDeclaration')
}

fn (mut p Parser) ts_parse_module_or_namespace_declaration(node int, nested bool) !int {
	id := p.parse_ident(false)!
	p.set_node(node, .id, id)
	if !nested {
		p.check_lval_simple(id, bind_ts_namespace, mut p.no_clashes)!
	}
	if p.eat(.dot)! {
		inner := p.start_node()
		p.ts_parse_module_or_namespace_declaration(inner, true)!
		p.set_node(node, .body, inner)
	} else {
		p.ts_parse_module_body(node)!
	}
	return p.finish_node(node, 'TSModuleDeclaration')
}

// ts_try_parse_declare is tsTryParseDeclare (-1: undefined).
fn (mut p Parser) ts_try_parse_declare(node int) !int {
	if p.is_line_terminator()! {
		return -1
	}
	old_is_ambient := p.is_ambient
	p.is_ambient = true
	declaration := p.ts_parse_declared(node)!
	p.is_ambient = old_is_ambient
	return declaration
}

fn (mut p Parser) ts_parse_declared(node int) !int {
	is_let := p.is_contextual('let')
	match p.typ {
		.k_function {
			p.set_flag(node, .declare, true)
			return p.parse_function_statement(node, false, true)!
		}
		.k_class {
			p.set_flag(node, .declare, true)
			return p.parse_class(node, class_statement)!
		}
		.ts_enum {
			return p.ts_parse_enum_declaration(node, false, true)!
		}
		.ts_global {
			return p.ts_parse_ambient_external_module_declaration(node)!
		}
		else {}
	}
	if is_let || p.typ == .k_const || p.typ == .k_var {
		if p.typ != .k_const || !p.is_lookahead_contextual('enum') {
			p.set_flag(node, .declare, true)
			return p.parse_var_statement(node, if is_let { 'let' } else { p.value.s }, true)!
		}
		p.next(false)!
		return p.ts_parse_enum_declaration(node, true, true)!
	}
	if p.typ == .ts_interface && !p.has_following_line_break() {
		return p.ts_parse_interface_declaration(node, true)!
	}
	if token_is_identifier(p.typ) {
		return p.ts_parse_declaration(node, p.value.s, true)!
	}
	return -1
}

fn (mut p Parser) ts_parse_heritage() !int {
	node := p.start_node()
	p.set_node(node, .expression, p.ts_parse_entity_name(true)!)
	if p.ts_match_left_relational() {
		p.set_node(node, .type_parameters, p.ts_parse_type_arguments(false)!)
	}
	return p.finish_node(node, 'TSExpressionWithTypeArguments')
}

fn (mut p Parser) ts_parse_heritage_clause(token string) ![]int {
	start := p.start
	list := p.ts_parse_delimited_list(.heritage, .no_modifiers)!
	if list.len == 0 {
		return p.error_at(start, "'${token}' list cannot be empty.")
	}
	return list
}

// ts_parse_interface_declaration is tsParseInterfaceDeclaration, where no line break follows the word.
fn (mut p Parser) ts_parse_interface_declaration(node int, declare bool) !int {
	p.expect_contextual('interface')!
	if declare {
		p.set_flag(node, .declare, true)
	}
	if !token_is_identifier(p.typ) {
		return p.error_at(p.start, "'interface' declarations must be followed by an identifier.")
	}
	id := p.parse_ident(false)!
	p.set_node(node, .id, id)
	p.check_lval_simple(id, bind_ts_interface, mut p.no_clashes)!
	p.ts_set_type_parameters(node, .in_out)!
	if p.eat(.k_extends)! {
		p.set_list(node, .extends_, p.ts_parse_heritage_clause('extends')!)
	}
	body := p.start_node()
	p.expect(.brace_l)!
	old_in_type := p.in_type
	p.in_type = true
	p.set_list(body, .body, p.ts_parse_type_members()!)
	p.in_type = old_in_type
	p.expect(.brace_r)!
	p.set_node(node, .body, p.finish_node(body, 'TSInterfaceBody'))
	return p.finish_node(node, 'TSInterfaceDeclaration')
}

fn (mut p Parser) ts_set_type_parameters(node int, modifiers ParameterModifiers) ! {
	type_parameters := p.ts_try_parse_type_parameters(modifiers)!
	if type_parameters >= 0 {
		p.set_node(node, .type_parameters, type_parameters)
	}
}

fn (mut p Parser) ts_parse_expression_statement(node int, expr int) !int {
	name := p.name_of(expr)
	match name {
		'declare' {
			declaration := p.ts_try_parse_declare(node)!
			if declaration >= 0 {
				p.set_flag(declaration, .declare, true)
			}
			return declaration
		}
		'global' {
			if p.typ != .brace_l {
				return -1
			}
			p.set_flag(node, .global, true)
			p.set_node(node, .id, expr)
			p.ts_parse_module_body(node)!
			return p.finish_node(node, 'TSModuleDeclaration')
		}
		else {
			return p.ts_parse_declaration(node, name, false)!
		}
	}
}

fn (mut p Parser) ts_check_line_terminator(next bool) !bool {
	if next {
		if p.has_following_line_break() {
			return false
		}
		p.next(false)!
		return true
	}
	return !p.is_line_terminator()!
}

// ts_parse_declaration is tsParseDeclaration (-1: undefined).
fn (mut p Parser) ts_parse_declaration(node int, value string, next bool) !int {
	if value !in ['abstract', 'module', 'namespace', 'type'] || !p.ts_check_line_terminator(next)! {
		return -1
	}
	match value {
		'abstract' {
			if p.typ == .k_class {
				p.set_flag(node, .abstract_, true)
				return p.parse_class(node, class_statement)!
			}
			if !token_is_identifier(p.typ) {
				return -1
			}
			if !p.is_ts_word(.ts_interface) {
				return p.unexpected_at(p.start_of(node))
			}
			if p.has_following_line_break() {
				return -1
			}
			p.set_flag(node, .abstract_, true)
			return p.ts_parse_interface_declaration(node, false)!
		}
		'module', 'namespace' {
			if value == 'module' && p.typ == .string_ {
				return p.ts_parse_ambient_external_module_declaration(node)!
			}
			if token_is_identifier(p.typ) {
				return p.ts_parse_module_or_namespace_declaration(node, false)!
			}
		}
		else {
			if token_is_identifier(p.typ) {
				return p.ts_parse_type_alias_declaration(node)!
			}
		}
	}
	return -1
}

fn (mut p Parser) ts_parse_type_alias_declaration(node int) !int {
	id := p.parse_ident(false)!
	p.set_node(node, .id, id)
	p.check_lval_simple(id, bind_ts_type, mut p.no_clashes)!
	old_in_type := p.in_type
	p.in_type = true
	p.ts_set_type_parameters(node, .in_out)!
	p.expect(.eq)!
	mut is_intrinsic := p.is_ts_word(.ts_interface)
	if is_intrinsic {
		ahead := p.lookahead(1)!
		is_intrinsic = ahead.typ != .dot
	}
	if is_intrinsic {
		keyword := p.start_node()
		p.next(false)!
		p.set_node(node, .type_annotation, p.finish_node(keyword, 'TSIntrinsicKeyword'))
	} else {
		p.set_node(node, .type_annotation, p.ts_parse_type()!)
	}
	p.in_type = old_in_type
	p.semicolon()!
	return p.finish_node(node, 'TSTypeAliasDeclaration')
}

fn (mut p Parser) ts_parse_import_equals_declaration(node int, is_export bool) !int {
	p.set_flag(node, .is_export, is_export)
	id := p.parse_ident(false)!
	p.set_node(node, .id, id)
	p.check_lval_simple(id, bind_lexical, mut p.no_clashes)!
	p.expect(.eq)!
	mut reference := -1
	if p.is_contextual('require') && p.lookahead_char_code() == int(`(`) {
		reference = p.start_node()
		p.next(false)!
		p.expect(.paren_l)!
		if p.typ != .string_ {
			return p.unexpected()
		}
		p.set_node(reference, .expression, p.parse_expr_atom(mut p.no_refs, .no, false)!)
		p.expect(.paren_r)!
		p.finish_node(reference, 'TSExternalModuleReference')
	} else {
		reference = p.ts_parse_entity_name(false)!
		if p.text(node, .import_kind) == 'type' {
			return p.error_at(p.start_of(reference), "An import alias can not use 'import type'.")
		}
	}
	p.set_node(node, .module_reference, reference)
	p.semicolon()!
	return p.finish_node(node, 'TSImportEqualsDeclaration')
}

fn (p &Parser) is_ambient_numeric_unary_expression(expr int) bool {
	argument := p.get(expr, .argument)
	if p.type_of(expr) != 'UnaryExpression' || p.text(expr, .operator) !in ['-', '+']
		|| p.type_of(argument) != 'Literal' {
		return false
	}
	if p.has(argument, .bigint) {
		return true
	}
	value := p.prop(argument, .value) or { return false }
	return value.kind == .num
}

fn (p &Parser) is_uncomputed_member_expression_chain(expr int) bool {
	return p.type_of(expr) == 'Identifier' || (p.type_of(expr) == 'MemberExpression'
		&& !p.flag(expr, .computed)
		&& p.is_uncomputed_member_expression_chain(p.get(expr, .object)))
}

fn (p &Parser) is_possibly_literal_enum(expr int) bool {
	if p.type_of(expr) != 'MemberExpression' {
		return false
	}
	property := p.get(expr, .property)
	if p.flag(expr, .computed) && (p.type_of(property) != 'TemplateLiteral'
		|| p.list(property, .expressions).len > 0) {
		return false
	}
	return p.is_uncomputed_member_expression_chain(p.get(expr, .object))
}

fn (mut p Parser) ts_parse_var_statement(node int, kind string, allow_missing_initializer bool) !int {
	is_ambient := p.is_ambient
	p.next(false)!
	p.parse_var(node, false, kind, allow_missing_initializer || is_ambient)!
	p.semicolon()!
	p.finish_node(node, 'VariableDeclaration')
	if !is_ambient {
		return node
	}
	for declarator in p.list(node, .declarations) {
		init := p.get(declarator, .init)
		if init < 0 {
			continue
		}
		typ := p.type_of(init)
		if kind != 'const' || p.has(p.get(declarator, .id), .type_annotation) {
			return p.error_at(p.start_of(init), 'Initializers are not allowed in ambient contexts.')
		}
		if typ != 'Literal'
			&& (typ != 'TemplateLiteral' || p.list(init, .expressions).len > 0)
			&& !p.is_ambient_numeric_unary_expression(init) && !p.is_possibly_literal_enum(init) {
			return p.error_at(p.start_of(init), "A 'const' initializer in an ambient context must be a string or numeric literal or literal enum reference.")
		}
	}
	return node
}

// ts_after_var_id is parseVarId after the name.
fn (mut p Parser) ts_after_var_id(decl int, id int) ! {
	if p.type_of(id) == 'Identifier' && !p.line_break_before() && p.value.s == '!'
		&& p.eat(.prefix)! {
		p.set_flag(decl, .definite, true)
	}
	annotation := p.ts_try_parse_type_annotation()!
	if annotation >= 0 {
		p.set_node(id, .type_annotation, annotation)
		p.nodes[id].end = p.last_tok_end
	}
}

// ---------------------------------------------------------------------------------------------
// Functions.

fn (mut p Parser) ts_parse_function(node int, statement int, allow_expression_body bool, is_async bool, for_init ForInit) !int {
	p.init_function(node)
	if p.typ == .star && statement & func_hanging_statement != 0 {
		return p.unexpected()
	}
	generator := p.eat(.star)!
	p.set_flag(node, .generator, generator)
	p.set_flag(node, .async, is_async)
	is_statement := statement & func_statement != 0
	if is_statement {
		mut name := -1
		if statement & func_nullable_id == 0 || p.typ == .name {
			name = p.parse_ident(false)!
		}
		p.set_node(node, .id, name)
	}
	old_yield_pos, old_await_pos, old_await_ident_pos := p.yield_pos, p.await_pos, p.await_ident_pos
	old_maybe_in_arrow_params := p.maybe_in_arrow_params
	p.maybe_in_arrow_params = false
	p.yield_pos = 0
	p.await_pos = 0
	p.await_ident_pos = 0
	p.enter_scope(function_flags(is_async, generator))
	if !is_statement {
		mut name := -1
		if p.typ == .name {
			name = p.parse_ident(false)!
		}
		p.set_node(node, .id, name)
	}
	p.parse_function_params(node)!
	p.parse_function_body(node, allow_expression_body, false, for_init, if is_statement {
		Body.declaration
	} else {
		Body.plain
	})!
	p.yield_pos = old_yield_pos
	p.await_pos = old_await_pos
	p.await_ident_pos = old_await_ident_pos
	id := p.get(node, .id)
	if is_statement && id >= 0 && statement & func_hanging_statement == 0 {
		p.check_lval_simple(id, if p.has(node, .body) {
			p.function_binding(generator, is_async)
		} else {
			bind_none
		}, mut p.no_clashes)!
	}
	p.maybe_in_arrow_params = old_maybe_in_arrow_params
	return p.finish_node(node, if is_statement {
		'FunctionDeclaration'
	} else {
		'FunctionExpression'
	})
}

// ts_before_function_body is parseFunctionBody before acorn's: true when the function has no body.
fn (mut p Parser) ts_before_function_body(node int, kind Body) !bool {
	if p.typ == .colon {
		p.set_node(node, .return_type, p.ts_parse_type_or_type_predicate_annotation(.colon)!)
	}
	if kind != .plain && p.typ != .brace_l && p.is_line_terminator()! {
		p.exit_scope()
		p.finish_node(node, if kind == .declaration {
			'TSDeclareFunction'
		} else {
			'TSDeclareMethod'
		})
		return true
	}
	if kind == .declaration && p.is_ambient {
		return p.error_at(p.start_of(node), 'An implementation cannot be declared in ambient contexts.')
	}
	return false
}

fn (mut p Parser) ts_parse_binding_list_item(param int) ! {
	if p.eat(.question)! {
		if p.type_of(param) != 'Identifier' && !p.is_ambient && !p.in_type {
			return p.error_at(p.start_of(param), 'A binding pattern parameter cannot be optional in an implementation signature.')
		}
		p.set_flag(param, .optional, true)
	}
	annotation := p.ts_try_parse_type_annotation()!
	if annotation >= 0 {
		p.set_node(param, .type_annotation, annotation)
	}
	p.nodes[param].end = p.last_tok_end
}

fn (mut p Parser) ts_parse_assignable_list_item(allow_modifiers bool) !int {
	mut decorators := []int{}
	for p.typ == .at {
		decorators << p.parse_decorator()!
	}
	start := p.start
	mut m := Modifiers{}
	if allow_modifiers {
		m = p.ts_parse_modifiers(['public', 'private', 'protected', 'override', 'readonly'], [], false,
			'')!
	}
	left := p.parse_maybe_default(start, -1)!
	p.ts_parse_binding_list_item(left)!
	elt := p.parse_maybe_default(p.start_of(left), left)!
	if decorators.len > 0 {
		p.set_list(elt, .decorators, decorators)
	}
	if m.accessibility == '' && m.names.len == 0 {
		return elt
	}
	property := p.start_node_at(start)
	p.set_modifiers(property, m)
	if p.type_of(elt) !in ['Identifier', 'AssignmentPattern'] {
		return p.error_at(start, 'A parameter property may not be declared using a binding pattern.')
	}
	p.set_node(property, .parameter, elt)
	return p.finish_node(property, 'TSParameterProperty')
}

// ---------------------------------------------------------------------------------------------
// Classes.

fn (mut p Parser) ts_parse_class(node int, is_statement int) !int {
	old_in_abstract_class := p.in_abstract_class
	p.in_abstract_class = p.flag(node, .abstract_)
	p.next(false)!
	p.take_decorators(node)
	old_strict := p.strict
	p.strict = true
	p.parse_class_id(node, is_statement)!
	p.parse_class_super(node)!
	p.enter_class_body()
	class_body := p.start_node()
	mut had_constructor := false
	mut body := []int{}
	mut decorators := []int{}
	p.expect(.brace_l)!
	for p.typ != .brace_r {
		if p.typ == .at {
			decorators << p.parse_decorator()!
			continue
		}
		element := p.parse_class_element(p.get(node, .super_class) >= 0)!
		if element < 0 {
			if decorators.len > 0 {
				return Crash{
					message: "Cannot set properties of null (setting 'decorators')"
				}
			}
			continue
		}
		if decorators.len > 0 {
			p.set_list(element, .decorators, decorators)
			p.nodes[element].start = p.start_of(decorators[0])
			decorators = []int{}
		}
		body << element
		value := p.get(element, .value)
		if p.type_of(element) == 'MethodDefinition' && p.text(element, .kind) == 'constructor'
			&& p.type_of(value) == 'FunctionExpression' {
			if had_constructor {
				return p.error_at(p.start_of(element), 'Duplicate constructor in the same class')
			}
			had_constructor = true
			if p.has(element, .decorators) {
				return p.error_at(p.start_of(element), "Decorators can't be used with a constructor. Did you mean '@dec class { ... }'?")
			}
		} else if p.type_of(value) != 'TSDeclareMethod' {
			p.check_private_name(element)!
		}
	}
	p.strict = old_strict
	p.next(false)!
	if decorators.len > 0 {
		return p.error_at(p.start, 'Decorators must be attached to a class element.')
	}
	p.set_list(class_body, .body, body)
	p.set_node(node, .body, p.finish_node(class_body, 'ClassBody'))
	p.exit_class_body()!
	p.in_abstract_class = old_in_abstract_class
	return p.finish_node(node, if is_statement != class_expression {
		'ClassDeclaration'
	} else {
		'ClassExpression'
	})
}

fn (mut p Parser) ts_after_class_super(node int, super_class int) ! {
	if super_class >= 0 && (p.ts_match_left_relational() || p.typ == .bit_shift) {
		p.set_node(node, .super_type_parameters, p.ts_parse_type_arguments_in_expression()!)
	}
	if p.eat_contextual('implements')! {
		p.set_list(node, .implements, p.ts_parse_heritage_clause('implements')!)
	}
}

const class_modifiers = ['declare', 'private', 'public', 'protected', 'accessor', 'override', 'abstract',
	'readonly', 'static']

fn (mut p Parser) ts_parse_class_element(constructor_allows_super bool) !int {
	if p.eat(.semi)! {
		return -1
	}
	node := p.start_node()
	m := p.ts_parse_modifiers(class_modifiers, ['in', 'out'], true, modifier_on_type_parameter_positions)!
	p.set_modifiers(node, m)
	old_is_ambient := p.is_ambient
	p.is_ambient = p.is_ambient || m.has('declare')
	p.ts_parse_class_member(node, m, constructor_allows_super)!
	p.is_ambient = old_is_ambient
	return node
}

fn (mut p Parser) ts_parse_class_member(node int, m Modifiers, constructor_allows_super bool) ! {
	start := p.start_of(node)
	if p.ts_is_start_of_static_blocks() {
		p.next(false)!
		p.next(false)!
		if m.accessibility != '' || m.names.len > 0 {
			return p.error_at(p.start, 'Static class blocks cannot have any modifier.')
		}
		p.parse_class_static_block(node)!
		return
	}
	if p.ts_try_parse_index_signature(node)! {
		if m.has('abstract') {
			return p.error_at(start, "Index signatures cannot have the 'abstract' modifier.")
		}
		if m.accessibility != '' {
			return p.error_at(start, "Index signatures cannot have an accessibility modifier ('${m.accessibility}').")
		}
		if m.has('declare') {
			return p.error_at(start, "Index signatures cannot have the 'declare' modifier.")
		}
		if m.has('override') {
			return p.error_at(start, "'override' modifier cannot appear on an index signature.")
		}
		return
	}
	if !p.in_abstract_class && m.has('abstract') {
		return p.error_at(start, 'Abstract methods can only appear within an abstract class.')
	}
	if m.has('override') && !constructor_allows_super {
		return p.error_at(start, "This member cannot have an 'override' modifier because its containing class does not extend another class.")
	}
	is_static := m.has('static')
	p.set_flag(node, .static_, is_static)
	key_name := if is_static && !p.is_class_element_name_start() && p.typ != .star {
		'static'
	} else {
		''
	}
	kind, is_generator, is_async := p.parse_class_element_head(node, key_name)!
	if p.eat(.question)! {
		p.set_flag(node, .optional, true)
	}
	if m.has('readonly') && p.typ == .paren_l {
		return p.error_at(start, "Class methods cannot have the 'readonly' modifier.")
	}
	if m.has('declare') && p.typ == .paren_l {
		return p.error_at(start, "Class methods cannot have the 'declare' modifier.")
	}
	if p.typ == .relational || p.typ == .paren_l || kind != 'method' || is_generator || is_async {
		p.parse_class_method_element(node, kind, is_generator, is_async, constructor_allows_super)!
	} else {
		p.parse_class_field(node)!
	}
}

// member_name is how a message tells the name of a class element.
fn (p &Parser) member_name(node int) string {
	key := p.get(node, .key)
	return if p.type_of(key) == 'Identifier' && !p.flag(node, .computed) {
		p.name_of(key)
	} else {
		'[' + p.input[p.start_of(key)..p.end_of(key)] + ']'
	}
}

// ts_before_class_field is parseClassField before acorn's.
fn (mut p Parser) ts_before_class_field(field int) ! {
	is_private := p.type_of(p.get(field, .key)) == 'PrivateIdentifier'
	accessibility := p.text(field, .accessibility)
	if is_private {
		if p.flag(field, .abstract_) {
			return p.error_at(p.start_of(field), "Private elements cannot have the 'abstract' modifier.")
		}
		if accessibility != '' {
			return p.error_at(p.start_of(field), "Private elements cannot have an accessibility modifier ('${accessibility}').")
		}
	}
	if !p.flag(field, .optional) {
		if p.typ == .prefix && p.value.s == '!' {
			p.next(false)!
			p.set_flag(field, .definite, true)
		} else if p.eat(.question)! {
			p.set_flag(field, .optional, true)
		}
	}
	annotation := p.ts_try_parse_type_annotation()!
	if annotation >= 0 {
		p.set_node(field, .type_annotation, annotation)
	}
	if is_private || p.typ != .eq {
		return
	}
	if p.is_ambient && !(p.flag(field, .readonly) && annotation < 0) {
		return p.error_at(p.start, 'Initializers are not allowed in ambient contexts.')
	}
	if p.flag(field, .abstract_) {
		return p.error_at(p.start, "Property '${p.member_name(field)}' cannot have an initializer because it is marked abstract.")
	}
}

// ts_before_class_method is parseClassMethod before acorn's.
fn (mut p Parser) ts_before_class_method(method int) ! {
	type_parameters := p.ts_try_parse_type_parameters(.const_)!
	accessibility := p.text(method, .accessibility)
	kind := p.text(method, .kind)
	if p.type_of(p.get(method, .key)) == 'PrivateIdentifier' {
		if accessibility != '' {
			return p.error_at(p.start_of(method), "Private methods cannot have an accessibility modifier ('${accessibility}').")
		}
	} else if type_parameters >= 0 && kind == 'constructor' {
		return p.error_at(p.start_of(type_parameters), 'Type parameters cannot appear on a constructor declaration.')
	}
	if p.flag(method, .declare) && kind in ['get', 'set'] {
		return p.error_at(p.start_of(method), "'declare' is not allowed in ${kind}ters.")
	}
	if type_parameters >= 0 {
		p.set_node(method, .type_parameters, type_parameters)
	}
}

// ---------------------------------------------------------------------------------------------
// Modules.

fn (mut p Parser) ts_parse_import_attributes(node int) ! {
	if p.typ != .k_with && p.typ != .ts_assert {
		return
	}
	p.next(false)!
	p.expect(.brace_l)!
	mut attributes := []int{}
	mut names := []string{}
	for p.typ != .brace_r {
		attribute := p.start_node()
		is_string := p.typ == .string_
		key := if is_string { p.parse_literal()! } else { p.parse_ident(true)! }
		p.next(false)!
		p.set_node(attribute, .key, key)
		// The name of a string is undefined.
		name := if is_string { '' } else { p.name_of(key) }
		if name in names {
			return p.error_at(p.pos, 'Duplicated key in attributes')
		}
		names << name
		if p.typ != .string_ {
			return p.error_at(p.pos, 'Only string is supported as an attribute value')
		}
		p.set_node(attribute, .value, p.parse_literal()!)
		attributes << p.finish_node(attribute, 'ImportAttribute')
		if !p.eat(.comma)! {
			break
		}
	}
	p.expect(.brace_r)!
	p.set_list(node, .attributes, attributes)
}

fn (mut p Parser) ts_parse_import(node int) !int {
	mut head := p.lookahead(1)!
	p.set_str(node, .import_kind, 'value')
	p.outer_kind = 'value'
	if token_is_identifier(head.typ) || p.typ == .star || p.typ == .brace_l {
		mut ahead := p.lookahead(2)!
		if ahead.typ != .comma && !ahead.is_contextual('from') && ahead.typ != .eq
			&& head.typ == .ts_type && !head.contains_esc {
			p.next(false)!
			p.outer_kind = 'type'
			p.set_str(node, .import_kind, 'type')
			head = p.lookahead(1)!
			ahead = p.lookahead(2)!
		}
		if token_is_identifier(head.typ) && ahead.typ == .eq {
			p.next(false)!
			p.ts_parse_import_equals_declaration(node, false)!
			p.outer_kind = 'value'
			return node
		}
	}
	p.next(false)!
	p.parse_import_rest(node)!
	p.finish_node(node, 'ImportDeclaration')
	p.outer_kind = 'value'
	specifiers := p.list(node, .specifiers)
	if p.text(node, .import_kind) == 'type' && specifiers.len > 1
		&& p.type_of(specifiers[0]) == 'ImportDefaultSpecifier' {
		return p.error_at(p.start_of(node), 'A type-only import can specify a default import or named bindings, but not both.')
	}
	return node
}

fn (mut p Parser) ts_parse_export(node int) !int {
	head := p.lookahead(1)!
	if head.typ == .k_import {
		p.next(false)!
		p.next(false)!
		mut kind := 'value'
		if p.is_ts_word(.ts_type) && p.lookahead_char_code() != int(`=`) {
			kind = 'type'
			p.next(false)!
		}
		p.set_str(node, .import_kind, kind)
		p.ts_parse_import_equals_declaration(node, true)!
		p.outer_kind = ''
		return node
	}
	if head.typ == .eq {
		p.next(false)!
		p.next(false)!
		p.set_node(node, .expression, p.parse_expression(.no, mut p.no_refs)!)
		p.semicolon()!
		p.outer_kind = ''
		return p.finish_node(node, 'TSExportAssignment')
	}
	if head.is_contextual('as') {
		p.next(false)!
		p.next(false)!
		p.expect_contextual('namespace')!
		p.set_node(node, .id, p.parse_ident(false)!)
		p.semicolon()!
		p.outer_kind = ''
		return p.finish_node(node, 'TSNamespaceExportDeclaration')
	}
	second := p.lookahead(2)!
	p.outer_kind = 'value'
	if head.typ == .ts_type && !head.contains_esc && (second.typ == .brace_l || second.typ == .star) {
		p.next(false)!
		p.outer_kind = 'type'
	}
	p.set_str(node, .export_kind, p.outer_kind)
	p.next(false)!
	return p.parse_export_rest(node)!
}

// ts_parse_export_default_declaration is what parseExportDefaultDeclaration adds (-1: nothing).
fn (mut p Parser) ts_parse_export_default_declaration() !int {
	if p.is_abstract_class()! {
		node := p.start_node()
		p.next(false)!
		p.set_flag(node, .abstract_, true)
		return p.parse_class(node, class_statement)!
	}
	if p.typ == .ts_interface && !p.has_following_line_break() {
		node := p.start_node()
		return p.ts_parse_interface_declaration(node, false)!
	}
	return -1
}

fn (mut p Parser) ts_parse_export_declaration(node int) !int {
	if !p.is_ambient && p.is_ts_word(.ts_declare) {
		p.is_ambient = true
		declaration := p.ts_parse_export_declaration(node)!
		p.is_ambient = false
		return declaration
	}
	start := p.start
	is_declare := p.eat_contextual('declare')!
	if is_declare && (p.is_ts_word(.ts_declare) || !p.should_parse_export_statement()) {
		return p.error_at(p.start, "'export declare' must be followed by an ambient declaration.")
	}
	mut declaration := -1
	if token_is_identifier(p.typ) {
		inner := p.start_node()
		declaration = p.ts_parse_declaration(inner, p.value.s, true)!
	}
	if declaration < 0 {
		declaration = p.parse_statement('', false)!
	}
	if is_declare
		|| p.type_of(declaration) in ['TSInterfaceDeclaration', 'TSTypeAliasDeclaration'] {
		p.set_str(node, .export_kind, 'type')
	}
	if is_declare {
		p.nodes[declaration].start = start
		p.set_flag(declaration, .declare, true)
	}
	return declaration
}

fn (mut p Parser) ts_parse_type_import_specifier() !int {
	node := p.start_node()
	name := p.parse_module_export_name()!
	p.ts_parse_type_only_specifier(node, name, true)!
	return p.finish_node(node, 'ImportSpecifier')
}

fn (mut p Parser) ts_parse_type_export_specifier() !int {
	node := p.start_node()
	name := p.parse_module_export_name()!
	p.ts_parse_type_only_specifier(node, name, false)!
	return p.finish_node(node, 'ExportSpecifier')
}

// ts_parse_specifier_name is the name after the `as` of an import (isImport) or export specifier.
fn (mut p Parser) ts_parse_specifier_name(is_import bool) !int {
	return if is_import { p.parse_ident(false)! } else { p.parse_module_export_name()! }
}

// ts_parse_type_only_specifier is parseTypeOnlyImportExportSpecifier, after the `type`.
fn (mut p Parser) ts_parse_type_only_specifier(node int, name int, is_import bool) ! {
	mut left := name
	mut right := -1
	mut has_type := false
	mut can_parse_as := true
	if p.is_contextual('as') {
		first_as := p.parse_ident(false)!
		if p.is_contextual('as') {
			second_as := p.parse_ident(false)!
			can_parse_as = false
			if token_is_keyword_or_identifier(p.typ) {
				has_type = true
				left = first_as
				right = p.ts_parse_specifier_name(is_import)!
			} else {
				right = second_as
			}
		} else if token_is_keyword_or_identifier(p.typ) {
			can_parse_as = false
			right = p.ts_parse_specifier_name(is_import)!
		} else {
			has_type = true
			left = first_as
		}
	} else if token_is_keyword_or_identifier(p.typ) {
		has_type = true
		if is_import {
			left = p.parse_ident(true)!
			if !p.is_contextual('as') {
				p.check_unreserved(left)!
			}
		} else {
			left = p.parse_module_export_name()!
		}
	}
	if has_type && p.outer_kind == 'type' {
		return p.error_at(p.start_of(name), if is_import {
			"The 'type' modifier cannot be used on a named import when 'import type' is used on its import statement."
		} else {
			"The 'type' modifier cannot be used on a named export when 'export type' is used on its export statement."
		})
	}
	p.set_str(node, if is_import { Key.import_kind } else { Key.export_kind }, if has_type {
		'type'
	} else {
		'value'
	})
	if can_parse_as && p.eat_contextual('as')! {
		right = p.ts_parse_specifier_name(is_import)!
	}
	if right < 0 {
		right = p.copy_node(left)
	}
	p.set_node(node, if is_import { Key.imported } else { Key.local }, left)
	p.set_node(node, if is_import { Key.local } else { Key.exported }, right)
	if is_import {
		p.check_lval_simple(right, bind_lexical, mut p.no_clashes)!
	}
}
