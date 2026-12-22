module react_compiler

// Port of BuildHIR.ts: lowers a function of the tree to the HIR. This file has the functions and the
// statements; build_hir_expression.v the expressions, build_hir_assignment.v the assignments.

// lower_function_to_hir is `lower`. `bindings` is nil for the function that is compiled, and the
// bindings of the outer one for a nested function, with the variables it captures.
fn lower_function_to_hir(func &Node, mut env Environment, bindings &Bindings, captured map[voidptr]SourceLocation) !&HIRFunction {
	mut b := new_hir_builder(mut env, .block)
	if !isnil(bindings) {
		b.bindings = unsafe { bindings }
	}
	b.context = captured.clone()
	mut context := []&Place{}
	for ref, loc in captured {
		context << &Place{
			identifier: b.resolve_binding(unsafe { &Node(ref) })!
			loc:        loc
		}
	}
	mut id := ''
	if func.typ in [.function_declaration, .function_expression] && func.has(.id) {
		id = unsafe { func.get(.id).name }
	}
	mut params := []PlaceItem{}
	for param in func.list(.params) {
		b.lower_param(param, mut params)!
	}
	mut directives := []string{}
	body := unsafe { func.get(.body) }
	if body.typ == .block_statement {
		b.lower_statement(body, '')!
		directives = body.list(.directives).map(unsafe { it.get(.value).str })
	} else {
		fallthrough := b.reserve(.block)
		b.terminate_with_continuation(&Terminal{
			kind:           .return_
			return_variant: .implicit
			value:          b.lower_expression_to_temporary(body)!
		}, fallthrough)
	}
	mut validated_id := ''
	if id != '' {
		if _ := make_identifier_name(id) {
			validated_id = id
		} else {
			if err is CompilerError {
				env.record_errors(err.details)!
			}
		}
	}
	b.terminate_last(&Terminal{
		kind:           .return_
		return_variant: .void
		value:          b.lower_value_to_temporary(undefined_value(generated_source))
	})
	hir := b.build()!
	return &HIRFunction{
		id:         validated_id
		params:     params
		fn_type:    if isnil(bindings) { env.fn_type } else { ReactFunctionType.other }
		returns:    create_temporary_place(mut env, func.loc)
		body:       hir
		context:    context
		generator:  func.generator
		async:      func.async
		loc:        func.loc
		env:        env
		directives: directives
	}
}

fn (mut b HIRBuilder) lower_param(param &Node, mut params []PlaceItem) ! {
	match param.typ {
		.identifier {
			binding := b.resolve_identifier(param)!
			if isnil(binding.identifier) {
				b.env.record_error(new_diagnostic(
					category:    .invariant
					reason:      'Could not find binding'
					description: '[BuildHIR] Could not find binding for param `${param.name}`'
				).with(param.loc, 'Could not find binding'))!
				return
			}
			params << PlaceItem{
				place: &Place{
					identifier: binding.identifier
					loc:        param.loc
				}
			}
		}
		.object_pattern, .array_pattern, .assignment_pattern {
			mut place := b.build_temporary_place(param.loc)
			promote_temporary(mut place.identifier)!
			params << PlaceItem{
				place: place
			}
			b.lower_assignment(param.loc, .let_, param, place, false)!
		}
		.rest_element {
			place := b.build_temporary_place(param.loc)
			params << PlaceItem{
				kind:  .spread
				place: place
			}
			b.lower_assignment(param.loc, .let_, unsafe { param.get(.argument) }, place, false)!
		}
		else {
			b.env.record_error(new_diagnostic(
				category:    .todo
				reason:      'Handle ${param.typ.name()} parameters'
				description: '[BuildHIR] Add support for ${param.typ.name()} parameters'
			).with(param.loc, 'Unsupported parameter type'))!
		}
	}
}

// ---------------------------------------------------------------------------- helpers

fn goto_terminal(block int, variant GotoVariant, loc SourceLocation) &Terminal {
	return &Terminal{
		kind:         .goto_
		block:        block
		goto_variant: variant
		loc:          loc
	}
}

fn undefined_value(loc SourceLocation) &InstructionValue {
	return primitive_value(PrimitiveValue{}, loc)
}

fn primitive_value(value PrimitiveValue, loc SourceLocation) &InstructionValue {
	return &InstructionValue{
		kind:      .primitive
		primitive: value
		loc:       loc
	}
}

fn load_local_value(place &Place, loc SourceLocation) &InstructionValue {
	return &InstructionValue{
		kind:  .load_local
		place: unsafe { place }
		loc:   loc
	}
}

fn unsupported_value(node &Node, loc SourceLocation) &InstructionValue {
	return &InstructionValue{
		kind: .unsupported_node
		node: unsafe { node }
		loc:  loc
	}
}

// record records an error of the lowering, a CompilerErrorDetail.
fn (mut b HIRBuilder) record(category ErrorCategory, reason string, description string, loc SourceLocation) ! {
	b.env.record_error(new_error_detail(
		category:    category
		reason:      reason
		description: description
		loc:         loc
	))!
}

fn (mut b HIRBuilder) record_todo(reason string, loc SourceLocation) ! {
	b.record(.todo, reason, '', loc)!
}

// build_temporary_place makes a temporary and a Place of it.
fn (mut b HIRBuilder) build_temporary_place(loc SourceLocation) &Place {
	return &Place{
		identifier: b.make_temporary(loc)
		loc:        loc
	}
}

// lower_value_to_temporary adds an instruction with the value and gives the place of its result.
pub fn (mut b HIRBuilder) lower_value_to_temporary(value &InstructionValue) &Place {
	if value.kind == .load_local && value.place.identifier.name.is_null() {
		return value.place
	}
	place := b.build_temporary_place(value.loc)
	b.push(&Instruction{
		lvalue: place.clone()
		value:  unsafe { value }
		loc:    value.loc
	})
	return place
}

// store_const adds `const place = value` (a StoreLocal), with a Place of its own for `place`.
fn (mut b HIRBuilder) store_const(place &Place, value &Place, loc SourceLocation) {
	b.lower_value_to_temporary(&InstructionValue{
		kind:   .store_local
		lvalue: &LValue{
			kind:  .const_
			place: place.clone()
		}
		value:  unsafe { value }
		loc:    loc
	})
}

fn (b &HIRBuilder) load_kind(identifier &Node) InstructionValueKind {
	return if b.is_context_identifier(identifier) { .load_context } else { .load_local }
}

fn (b &HIRBuilder) is_store_context(identifier &Node) bool {
	return b.is_context_identifier(identifier)
}

// type_annotation_of is the type an Identifier is declared with, or nil.
@[unsafe]
fn type_annotation_of(id &Node) &Node {
	annotation := id.get(.type_annotation)
	if annotation.is_type(.ts_type_annotation) {
		return annotation.get(.type_annotation)
	}
	return unsafe { nil }
}

// ---------------------------------------------------------------------------- statements

fn (mut b HIRBuilder) lower_statement(stmt &Node, label string) ! {
	match stmt.typ {
		.throw_statement {
			value := b.lower_expression_to_temporary(unsafe { stmt.get(.argument) })!
			if b.resolve_throw_handler() != no_id {
				b.record_todo('(BuildHIR::lowerStatement) Support ThrowStatement inside of try/catch',
					stmt.loc)!
			}
			b.terminate(&Terminal{
				kind:  .throw_
				value: value
				loc:   stmt.loc
			}, .block)
		}
		.return_statement {
			argument := unsafe { stmt.get(.argument) }
			value := if isnil(argument) {
				b.lower_value_to_temporary(undefined_value(generated_source))
			} else {
				b.lower_expression_to_temporary(argument)!
			}
			b.terminate(&Terminal{
				kind:           .return_
				return_variant: .explicit
				value:          value
				loc:            stmt.loc
			}, .block)
		}
		.if_statement {
			b.lower_if(stmt)!
		}
		.block_statement {
			b.lower_block(stmt)!
		}
		.break_statement {
			name := unsafe { stmt.get(.label) }
			block := b.lookup_break(if isnil(name) { '' } else { name.name })!
			b.terminate(goto_terminal(block, .break_, stmt.loc), .block)
		}
		.continue_statement {
			name := unsafe { stmt.get(.label) }
			block := b.lookup_continue(if isnil(name) { '' } else { name.name })!
			b.terminate(goto_terminal(block, .continue_, stmt.loc), .block)
		}
		.for_statement {
			b.lower_for(stmt, label)!
		}
		.while_statement, .do_while_statement {
			b.lower_while(stmt, label)!
		}
		.labeled_statement {
			b.lower_labeled(stmt)!
		}
		.switch_statement {
			b.lower_switch(stmt, label)!
		}
		.variable_declaration {
			b.lower_variable_declaration(stmt)!
		}
		.expression_statement {
			b.lower_expression_to_temporary(unsafe { stmt.get(.expression) })!
		}
		.function_declaration {
			id := unsafe { stmt.get(.id) }
			if !id.is_type(.identifier) {
				return invariant_error('function declarations must have a name', '', stmt.loc)
			}
			func := b.lower_value_to_temporary(b.lower_function_to_value(stmt)!)
			b.lower_assignment(stmt.loc, .function, id, func, false)!
		}
		.for_of_statement {
			b.lower_for_of(stmt, label)!
		}
		.for_in_statement {
			b.lower_for_in(stmt, label)!
		}
		.debugger_statement {
			b.push(&Instruction{
				lvalue: b.build_temporary_place(stmt.loc)
				value:  &InstructionValue{
					kind: .debugger
					loc:  stmt.loc
				}
				loc:    stmt.loc
			})
		}
		.empty_statement {}
		.try_statement {
			b.lower_try(stmt)!
		}
		.with_statement {
			b.record(.unsupported_syntax, "JavaScript 'with' syntax is not supported", "'with' syntax is considered deprecated and removed from JavaScript standards, consider alternatives",
				stmt.loc)!
			b.lower_value_to_temporary(unsupported_value(stmt, stmt.loc))
		}
		.class_declaration {
			b.record(.unsupported_syntax, 'Inline `class` declarations are not supported',
				'Move class declarations outside of components/hooks', stmt.loc)!
			b.lower_value_to_temporary(unsupported_value(stmt, stmt.loc))
		}
		.ts_enum_declaration {
			b.lower_value_to_temporary(unsupported_value(stmt, stmt.loc))
		}
		.export_all_declaration, .export_default_declaration, .export_named_declaration,
		.import_declaration, .ts_export_assignment, .ts_import_equals_declaration {
			b.record(.syntax, 'JavaScript `import` and `export` statements may only appear at the top level of a module',
				'', stmt.loc)!
			b.lower_value_to_temporary(unsupported_value(stmt, stmt.loc))
		}
		.ts_namespace_export_declaration {
			b.record(.syntax, 'TypeScript `namespace` statements may only appear at the top level of a module',
				'', stmt.loc)!
			b.lower_value_to_temporary(unsupported_value(stmt, stmt.loc))
		}
		// The types are not kept.
		.ts_declare_function, .ts_interface_declaration, .ts_module_declaration,
		.ts_type_alias_declaration {
		}
		else {
			return error("Unsupported statement kind '${stmt.typ.name()}'")
		}
	}
}

fn (mut b HIRBuilder) lower_if(stmt &Node) ! {
	continuation := b.reserve(.block)
	consequent := unsafe { stmt.get(.consequent) }
	consequent_block := b.reserve(.block)
	mut saved := b.begin(consequent_block)
	b.lower_statement(consequent, '')!
	b.end(saved, goto_terminal(continuation.id, .break_, consequent.loc))
	// Without an `else` the test goes to what follows.
	mut alternate_id := continuation.id
	alternate := unsafe { stmt.get(.alternate) }
	if !isnil(alternate) {
		alternate_block := b.reserve(.block)
		saved = b.begin(alternate_block)
		b.lower_statement(alternate, '')!
		b.end(saved, goto_terminal(continuation.id, .break_, alternate.loc))
		alternate_id = alternate_block.id
	}
	test := b.lower_expression_to_temporary(unsafe { stmt.get(.test) })!
	b.terminate_with_continuation(&Terminal{
		kind:        .if_
		test:        test
		consequent:  consequent_block.id
		alternate:   alternate_id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, continuation)
}

// HoistFinder has the uses in a statement of the variables its block declares later.
struct HoistFinder {
mut:
	hoistable  map[voidptr]bool // Identifier nodes
	will_hoist []&Node
	fn_depth   int
}

fn (mut h HoistFinder) uses(node &Node) {
	for p in node.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					h.visit(item)
				}
			}
		} else if !isnil(p.node) {
			h.visit(p.node)
		}
	}
}

fn (mut h HoistFinder) visit(node &Node) {
	if node.typ == .identifier
		&& (node.is_referenced_identifier() || node.parent.typ == .assignment_expression) {
		binding := unsafe { node.scope_of().get_binding(node.name) }
		if !isnil(binding) && voidptr(binding.identifier) in h.hoistable
			&& (h.fn_depth > 0 || binding.kind == .hoisted) {
			h.will_hoist << node
		}
	}
	is_function := node.typ in [.function_expression, .function_declaration,
		.arrow_function_expression, .object_method]
	if is_function {
		h.fn_depth++
	}
	h.uses(node)
	if is_function {
		h.fn_depth--
	}
}

// declared removes the variables the statement declares: they need no hoisting after it.
fn (mut h HoistFinder) declared(node &Node) {
	for p in node.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					if item.typ == .identifier {
						h.hoistable.delete(voidptr(item))
					}
					h.declared(item)
				}
			}
		} else if !isnil(p.node) {
			if p.node.typ == .identifier {
				h.hoistable.delete(voidptr(p.node))
			}
			h.declared(p.node)
		}
	}
}

// lower_block lowers the statements of a block. A variable that a nested function (or a call of a
// function declared later) uses before its declaration is declared before that use.
fn (mut b HIRBuilder) lower_block(stmt &Node) ! {
	mut h := HoistFinder{}
	for _, binding in unsafe { stmt.scope_of().bindings } {
		if binding.kind != .param {
			h.hoistable[voidptr(binding.identifier)] = true
		}
	}
	for s in stmt.list(.body) {
		if h.hoistable.len > 0 {
			h.will_hoist.clear()
			h.fn_depth = if s.typ == .function_declaration { 1 } else { 0 }
			h.uses(s)
			h.declared(s)
			for id in h.will_hoist {
				b.hoist(stmt, id)!
			}
		}
		b.lower_statement(s, '')!
	}
}

fn (mut b HIRBuilder) hoist(block &Node, id &Node) ! {
	binding := unsafe { block.scope_of().get_binding(id.name) }
	if isnil(binding) {
		return invariant_error('Expected to find binding for hoisted identifier', 'Could not find a binding for ${id.name}',
			id.loc)
	}
	if b.env.is_hoisted_identifier(binding.identifier) {
		return
	}
	mut kind := InstructionKind.hoisted_const
	if binding.kind == .let_ {
		kind = .hoisted_let
	} else if binding.kind !in [.const_, .var_] {
		if binding.path.typ == .function_declaration {
			kind = .hoisted_function
		} else if binding.path.typ != .variable_declarator {
			b.record(.todo, 'Unsupported declaration type for hoisting', 'variable "${binding.identifier.name}" declared with ${binding.path.typ.name()}',
				id.parent.loc)!
			return
		} else {
			b.record(.todo, 'Handle non-const declarations for hoisting', 'variable "${binding.identifier.name}" declared with ${binding.kind.text()}',
				id.parent.loc)!
			return
		}
	}
	identifier := b.resolve_identifier(id)!
	if isnil(identifier.identifier) {
		return invariant_error('Expected hoisted binding to be a local identifier, not a global',
			'', id.loc)
	}
	b.lower_value_to_temporary(&InstructionValue{
		kind:   .declare_context
		lvalue: &LValue{
			kind:  kind
			place: &Place{
				identifier: identifier.identifier
				loc:        id.loc
			}
		}
		loc:    id.loc
	})
	b.env.add_hoisted_identifier(binding.identifier)
}

// lower_loop_body lowers the body of a loop in a block of its own, which ends with a `continue`.
fn (mut b HIRBuilder) lower_loop_body(stmt &Node, label string, continue_block int, break_block int) !int {
	body := unsafe { stmt.get(.body) }
	block := b.reserve(.block)
	saved := b.begin(block)
	b.enter_loop(label, continue_block, break_block)
	b.lower_statement(body, '')!
	b.leave_scope()
	b.end(saved, goto_terminal(continue_block, .continue_, body.loc))
	return block.id
}

fn (mut b HIRBuilder) lower_for(stmt &Node, label string) ! {
	test_block := b.reserve(.loop)
	continuation := b.reserve(.block)
	init_block := b.reserve(.loop)
	mut saved := b.begin(init_block)
	init := unsafe { stmt.get(.init) }
	mut init_loc := stmt.loc
	if isnil(init) {
		b.lower_value_to_temporary(undefined_value(stmt.loc))
	} else {
		init_loc = init.loc
		if init.typ == .variable_declaration {
			b.lower_statement(init, '')!
		} else {
			b.record_todo('(BuildHIR::lowerStatement) Handle non-variable initialization in ForStatement',
				stmt.loc)!
			b.lower_expression_to_temporary(init)!
		}
	}
	b.end(saved, goto_terminal(test_block.id, .break_, init_loc))
	mut update_id := no_id
	update := unsafe { stmt.get(.update) }
	if !isnil(update) {
		update_block := b.reserve(.loop)
		saved = b.begin(update_block)
		b.lower_expression_to_temporary(update)!
		b.end(saved, goto_terminal(test_block.id, .break_, update.loc))
		update_id = update_block.id
	}
	body_id := b.lower_loop_body(stmt, label, if update_id != no_id {
		update_id
	} else {
		test_block.id
	}, continuation.id)!
	b.terminate_with_continuation(&Terminal{
		kind:        .for_
		init:        init_block.id
		test_block:  test_block.id
		update:      update_id
		loop:        body_id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, test_block)
	test := unsafe { stmt.get(.test) }
	if isnil(test) {
		b.record_todo('(BuildHIR::lowerStatement) Handle empty test in ForStatement', stmt.loc)!
	}
	test_place := if isnil(test) {
		b.lower_value_to_temporary(primitive_value(primitive_boolean(true), stmt.loc))
	} else {
		b.lower_expression_to_temporary(test)!
	}
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        test_place
		consequent:  body_id
		alternate:   continuation.id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, continuation)
}

// lower_while lowers a `while` and a `do … while`, which only differ in the terminal.
fn (mut b HIRBuilder) lower_while(stmt &Node, label string) ! {
	conditional := b.reserve(.loop)
	continuation := b.reserve(.block)
	loop_id := b.lower_loop_body(stmt, label, conditional.id, continuation.id)!
	b.terminate_with_continuation(&Terminal{
		kind:        if stmt.typ == .while_statement { .while_ } else { .do_while }
		test_block:  conditional.id
		loop:        loop_id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, conditional)
	test := b.lower_expression_to_temporary(unsafe { stmt.get(.test) })!
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        test
		consequent:  loop_id
		alternate:   continuation.id
		fallthrough: conditional.id
		loc:         stmt.loc
	}, continuation)
}

fn (mut b HIRBuilder) lower_labeled(stmt &Node) ! {
	label := unsafe { stmt.get(.label).name }
	body := unsafe { stmt.get(.body) }
	if body.typ in [.for_in_statement, .for_of_statement, .for_statement, .while_statement,
		.do_while_statement] {
		b.lower_statement(body, label)!
		return
	}
	continuation := b.reserve(.block)
	block := b.reserve(.block)
	saved := b.begin(block)
	b.enter_label(label, continuation.id)
	b.lower_statement(body, '')!
	b.leave_scope()
	b.end(saved, goto_terminal(continuation.id, .break_, body.loc))
	b.terminate_with_continuation(&Terminal{
		kind:        .label
		block:       block.id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, continuation)
}

fn (mut b HIRBuilder) lower_switch(stmt &Node, label string) ! {
	continuation := b.reserve(.block)
	mut fallthrough := continuation.id
	mut cases := []SwitchCase{}
	mut has_default := false
	nodes := stmt.list(.cases)
	for i := nodes.len - 1; i >= 0; i-- {
		case_ := nodes[i]
		test_node := unsafe { case_.get(.test) }
		if isnil(test_node) {
			if has_default {
				b.record(.syntax, 'Expected at most one `default` branch in a switch statement, this code should have failed to parse',
					'', case_.loc)!
				break
			}
			has_default = true
		}
		block := b.reserve(.block)
		saved := b.begin(block)
		b.enter_switch(label, continuation.id)
		for consequent in case_.list(.consequent) {
			b.lower_statement(consequent, '')!
		}
		b.leave_scope()
		b.end(saved, goto_terminal(fallthrough, .break_, case_.loc))
		mut test := unsafe { &Place(nil) }
		if !isnil(test_node) {
			test = b.lower_reorderable_expression(test_node)!
		}
		cases << SwitchCase{
			test:  test
			block: block.id
		}
		fallthrough = block.id
	}
	cases.reverse_in_place()
	if !has_default {
		cases << SwitchCase{
			block: continuation.id
		}
	}
	test := b.lower_expression_to_temporary(unsafe { stmt.get(.discriminant) })!
	b.terminate_with_continuation(&Terminal{
		kind:        .switch_
		test:        test
		cases:       cases
		fallthrough: continuation.id
		loc:         stmt.loc
	}, continuation)
}

fn (mut b HIRBuilder) lower_variable_declaration(stmt &Node) ! {
	if stmt.kind == 'var' {
		b.record_todo('(BuildHIR::lowerStatement) Handle var kinds in VariableDeclaration',
			stmt.loc)!
	}
	kind := if stmt.kind in ['let', 'var'] { InstructionKind.let_ } else { InstructionKind.const_ }
	for declaration in stmt.list(.declarations) {
		id := unsafe { declaration.get(.id) }
		init := unsafe { declaration.get(.init) }
		if !isnil(init) {
			value := b.lower_expression_to_temporary(init)!
			b.lower_assignment(stmt.loc, kind, id, value, id.typ in [.object_pattern, .array_pattern])!
			continue
		}
		if id.typ != .identifier {
			b.record(.syntax, 'Expected variable declaration to be an identifier if no initializer was provided',
				'Got a `${id.typ.name()}`', stmt.loc)!
			continue
		}
		binding := b.resolve_identifier(id)!
		if isnil(binding.identifier) {
			b.record(.invariant, '(BuildHIR::lowerAssignment) Could not find binding for declaration.',
				'', id.loc)!
			continue
		}
		place := &Place{
			identifier: binding.identifier
			loc:        id.loc
		}
		if b.is_context_identifier(id) {
			if kind == .const_ {
				b.env.record_error(new_error_detail(
					category:    .syntax
					reason:      'Expect `const` declaration not to be reassigned'
					loc:         id.loc
					suggestions: [
						Suggestion{
							description: 'Change to a `let` declaration'
							op:          .replace
							start:       stmt.loc.start
							end:         stmt.loc.start + 5
							text:        'let'
						},
					]
				))!
			}
			b.lower_value_to_temporary(&InstructionValue{
				kind:   .declare_context
				lvalue: &LValue{
					kind:  .let_
					place: place
				}
				loc:    id.loc
			})
		} else {
			b.lower_value_to_temporary(&InstructionValue{
				kind:            .declare_local
				lvalue:          &LValue{
					kind:  kind
					place: place
				}
				type_annotation: unsafe { type_annotation_of(id) }
				loc:             id.loc
			})
		}
	}
}

// lower_loop_left stores what the iterator of a `for … of` or `for … in` gives, and gives the place
// of the test.
fn (mut b HIRBuilder) lower_loop_left(left &Node, value &Place, name string) !&Place {
	if left.typ == .variable_declaration {
		declarations := left.list(.declarations)
		if declarations.len != 1 {
			return invariant_error('Expected only one declaration in the init of a ${name}Statement, got ${declarations.len}',
				'', left.loc)
		}
		return b.lower_value_to_temporary(b.lower_assignment(left.loc, .let_, unsafe { declarations[0].get(.id) },
			value, false)!)
	}
	if !left.is(.l_val) {
		return invariant_error('Expected ${name} init to be a variable declaration or lval',
			'', left.loc)
	}
	return b.lower_value_to_temporary(b.lower_assignment(left.loc, .reassign, left, value, false)!)
}

fn (mut b HIRBuilder) lower_for_of(stmt &Node, label string) ! {
	continuation := b.reserve(.block)
	init_block := b.reserve(.loop)
	test_block := b.reserve(.loop)
	if stmt.await_ {
		b.record_todo('(BuildHIR::lowerStatement) Handle for-await loops', stmt.loc)!
		return
	}
	loop_id := b.lower_loop_body(stmt, label, init_block.id, continuation.id)!
	value := b.lower_expression_to_temporary(unsafe { stmt.get(.right) })!
	b.terminate_with_continuation(&Terminal{
		kind:        .for_of
		init:        init_block.id
		test_block:  test_block.id
		loop:        loop_id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, init_block)
	iterator := b.lower_value_to_temporary(&InstructionValue{
		kind:       .get_iterator
		loc:        value.loc
		collection: value.clone()
	})
	b.terminate_with_continuation(goto_terminal(test_block.id, .break_, stmt.loc), test_block)
	left := unsafe { stmt.get(.left) }
	next := b.lower_value_to_temporary(&InstructionValue{
		kind:       .iterator_next
		loc:        left.loc
		iterator:   iterator.clone()
		collection: value.clone()
	})
	test := b.lower_loop_left(left, next, 'ForOf')!
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        test
		consequent:  loop_id
		alternate:   continuation.id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, continuation)
}

fn (mut b HIRBuilder) lower_for_in(stmt &Node, label string) ! {
	continuation := b.reserve(.block)
	init_block := b.reserve(.loop)
	loop_id := b.lower_loop_body(stmt, label, init_block.id, continuation.id)!
	value := b.lower_expression_to_temporary(unsafe { stmt.get(.right) })!
	b.terminate_with_continuation(&Terminal{
		kind:        .for_in
		init:        init_block.id
		loop:        loop_id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, init_block)
	left := unsafe { stmt.get(.left) }
	next := b.lower_value_to_temporary(&InstructionValue{
		kind:  .next_property_of
		loc:   left.loc
		value: value
	})
	test := b.lower_loop_left(left, next, 'ForIn')!
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        test
		consequent:  loop_id
		alternate:   continuation.id
		fallthrough: continuation.id
		loc:         stmt.loc
	}, continuation)
}

fn (mut b HIRBuilder) lower_try(stmt &Node) ! {
	continuation := b.reserve(.block)
	handler := unsafe { stmt.get(.handler) }
	if isnil(handler) {
		b.record_todo('(BuildHIR::lowerStatement) Handle TryStatement without a catch clause',
			stmt.loc)!
		return
	}
	if stmt.has(.finalizer) {
		b.record_todo("(BuildHIR::lowerStatement) Handle TryStatement with a finalizer ('finally') clause",
			stmt.loc)!
	}
	param := unsafe { handler.get(.param) }
	mut binding := unsafe { &Place(nil) }
	if !isnil(param) {
		binding = b.build_temporary_place(param.loc)
		promote_temporary(mut binding.identifier)!
		b.lower_value_to_temporary(&InstructionValue{
			kind:   .declare_local
			lvalue: &LValue{
				kind:  .catch
				place: binding.clone()
			}
			loc:    param.loc
		})
	}
	handler_block := b.reserve(.catch)
	mut saved := b.begin(handler_block)
	if !isnil(binding) {
		b.lower_assignment(param.loc, .catch, param, binding.clone(), false)!
	}
	b.lower_statement(unsafe { handler.get(.body) }, '')!
	b.end(saved, goto_terminal(continuation.id, .break_, handler.loc))
	body := unsafe { stmt.get(.block) }
	block := b.reserve(.block)
	saved = b.begin(block)
	b.handlers << handler_block.id
	b.lower_statement(body, '')!
	b.handlers.pop()
	b.end(saved, goto_terminal(continuation.id, .try_, body.loc))
	b.terminate_with_continuation(&Terminal{
		kind:            .try_
		block:           block.id
		handler_binding: if isnil(binding) { binding } else { binding.clone() }
		handler:         handler_block.id
		fallthrough:     continuation.id
		loc:             stmt.loc
	}, continuation)
}
