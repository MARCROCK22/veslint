module react_compiler

// Port of CodegenReactiveFunction.ts: the values (codegenInstructionValue).

// to_expression is convertValueToExpression. The builders of @babel/types throw a TypeError when they get a
// node that is not an expression, which only a node the lowering does not support can be.
fn to_expression(value &CodeNode) !&CodeNode {
	if value.typ == .jsx_text {
		text := code_node(typ: .string_literal, text: value.text)
		return if value.has_loc { text.at(value.loc) } else { text }
	}
	if !isnil(value.source) && !value.typ.is(.expression) {
		return error('TypeError: expected node to be of a type ["Expression"] but instead got "${value.typ.name()}"')
	}
	return value
}

// expression is codegenInstructionValueToExpression.
fn (mut g Codegen) expression(value &InstructionValue) !&CodeNode {
	return to_expression(g.value(value)!)!
}

// place_expression is codegenPlaceToExpression.
fn (mut g Codegen) place_expression(place &Place) !&CodeNode {
	return to_expression(g.place(place)!)!
}

// place is codegenPlace.
fn (mut g Codegen) place(place &Place) !&CodeNode {
	if value := g.temp[place.identifier.declaration_id] {
		if !isnil(value) {
			return value
		}
	} else if place.identifier.name.is_null() {
		return invariant_error('[Codegen] No value found for temporary', "Value for '${print_place(place)}' was not set in the codegen context",
			place.loc)
	}
	mut identifier := convert_identifier(place.identifier)!
	identifier.loc = place.loc
	identifier.has_loc = true
	return identifier
}

fn (mut g Codegen) lvalue(value &InstructionValue) !&CodeNode {
	if value.kind == .destructure {
		return g.lvalue_pattern(value.lvalue.pattern)!
	}
	return g.lvalue_place(value.lvalue.place)!
}

fn (mut g Codegen) lvalue_place(place &Place) !&CodeNode {
	return convert_identifier(place.identifier)!
}

fn (mut g Codegen) lvalue_pattern(pattern &Pattern) !&CodeNode {
	match pattern.kind {
		.array {
			for item in pattern.items {
				if item.kind != .hole {
					g.lvalue_place(item.place)!
				}
			}
			return code_node(typ: .array_pattern).at(pattern.loc)
		}
		.object {
			for property in pattern.properties {
				if !property.is_spread {
					g.property_key(property.key)!
				}
				g.lvalue_place(property.place)!
			}
			return code_node(typ: .object_pattern).at(pattern.loc)
		}
	}
}

fn (mut g Codegen) property_key(key ObjectPropertyKey) !&CodeNode {
	match key.kind {
		.string_ {
			return code_node(typ: .string_literal, text: key.name)
		}
		.identifier {
			return code_node(typ: .identifier, text: key.name)
		}
		.number {
			return code_node(typ: .numeric_literal, num: key.number)
		}
		.computed {
			expr := g.place(key.computed)!
			if !expr.typ.is(.expression) {
				return invariant_error('Expected object property key to be an expression',
					'', key.computed.loc)
			}
			return expr
		}
	}
}

fn (mut g Codegen) arguments(args []PlaceItem) ![]&CodeNode {
	mut nodes := []&CodeNode{cap: args.len}
	for arg in args {
		if arg.kind == .hole {
			nodes << unsafe { &CodeNode(nil) }
			continue
		}
		value := g.place_expression(arg.place)!
		nodes << if arg.kind == .spread {
			code_node(typ: .spread_element, a: value)
		} else {
			value
		}
	}
	return nodes
}

fn (mut g Codegen) member(object &Place, property PropertyLiteral) !&CodeNode {
	return code_node(
		typ:      .member_expression
		a:        g.place_expression(object)!
		b:        if property.is_number {
			code_node(typ: .numeric_literal, num: property.num)
		} else {
			code_node(typ: .identifier, text: property.str)
		}
		computed: property.is_number
	)
}

fn (mut g Codegen) computed_member(object &Place, property &Place) !&CodeNode {
	a := g.place_expression(object)!
	b := g.place_expression(property)!
	return code_node(typ: .member_expression, a: a, b: b, computed: true)
}

fn assignment_expression(left &CodeNode, right &CodeNode) &CodeNode {
	return code_node(typ: .assignment_expression, text: '=', a: left, b: right)
}

// source_node is a node of the file. The ones that a check can look into, or compare with a node that is made
// here, have the same fields as these.
@[unsafe]
fn source_node(node &Node) &CodeNode {
	if isnil(node) {
		return unsafe { nil }
	}
	return match node.typ {
		.identifier {
			code_node(typ: .identifier, text: node.name, loc: node.loc, has_loc: true)
		}
		.member_expression, .optional_member_expression {
			code_node(
				typ:      node.typ
				a:        source_node(node.get(.object))
				b:        source_node(node.get(.property))
				computed: node.computed
				optional: node.optional
				loc:      node.loc
				has_loc:  true
			)
		}
		else {
			code_node(typ: node.typ, source: node, loc: node.loc, has_loc: true)
		}
	}
}

// value is codegenInstructionValue.
fn (mut g Codegen) value(value &InstructionValue) !&CodeNode {
	if value.kind == .unsupported_node {
		return unsafe { source_node(value.node) }
	}
	// What upstream does with the place of the node is the same for all of them: the value of a LoadLocal, which
	// is the node of another instruction, gets it too.
	return g.value_node(value)!.at(value.loc)
}

fn (mut g Codegen) value_node(value &InstructionValue) !&CodeNode {
	match value.kind {
		.array_expression {
			return code_node(typ: .array_expression, list: g.arguments(value.elements)!)
		}
		.binary_expression {
			left := g.place_expression(value.left)!
			right := g.place_expression(value.right)!
			return code_node(typ: .binary_expression, text: value.operator, a: left, b: right)
		}
		.unary_expression {
			return code_node(
				typ:  .unary_expression
				text: value.operator
				a:    g.place_expression(value.value)!
			)
		}
		.primitive {
			return primitive_node(value.primitive)
		}
		.call_expression {
			get_hook_kind(g.env, value.callee.identifier)!
			callee := g.place_expression(value.callee)!
			return code_node(typ: .call_expression, a: callee, list: g.arguments(value.args)!)
		}
		.new_expression {
			callee := g.place_expression(value.callee)!
			return code_node(typ: .new_expression, a: callee, list: g.arguments(value.args)!)
		}
		.method_call {
			return g.method_call(value)!
		}
		.optional_expression {
			return g.optional_expression(value)!
		}
		.object_expression {
			return g.object_expression(value)!
		}
		.jsx_text {
			return code_node(typ: .jsx_text, text: value.text)
		}
		.jsx_expression {
			return g.jsx_expression(value)!
		}
		.jsx_fragment {
			for child in value.children {
				g.jsx_child(child)!
			}
			return code_node(typ: .jsx_fragment)
		}
		.property_load {
			return g.member(value.object, value.property_name)!
		}
		.property_store {
			left := g.member(value.object, value.property_name)!
			return assignment_expression(left, g.place_expression(value.value)!)
		}
		.property_delete {
			return code_node(
				typ:  .unary_expression
				text: 'delete'
				a:    g.member(value.object, value.property_name)!
			)
		}
		.computed_load {
			return g.computed_member(value.object, value.property)!
		}
		.computed_store {
			left := g.computed_member(value.object, value.property)!
			return assignment_expression(left, g.place_expression(value.value)!)
		}
		.computed_delete {
			return code_node(
				typ:  .unary_expression
				text: 'delete'
				a:    g.computed_member(value.object, value.property)!
			)
		}
		.load_local, .load_context {
			return g.place_expression(value.place)!
		}
		.function_expression {
			return g.function_expression(value)!
		}
		.tagged_template_expression {
			quasi := value.quasis[0]
			return code_node(
				typ:  .tagged_template_expression
				text: quasi.raw
				a:    g.place_expression(value.tag)!
			)
		}
		.type_cast_expression {
			return code_node(
				typ:    if value.type_annotation_kind == .satisfies {
					NodeType.ts_satisfies_expression
				} else {
					.ts_as_expression
				}
				a:      g.place_expression(value.value)!
				source: value.type_annotation
			)
		}
		.logical_expression {
			left := g.expression(value.left_value)!
			right := g.expression(value.right_value)!
			return code_node(typ: .logical_expression, text: value.operator, a: left, b: right)
		}
		.conditional_expression {
			test := g.expression(value.test_value)!
			consequent := g.expression(value.consequent_value)!
			alternate := g.expression(value.alternate_value)!
			return code_node(
				typ: .conditional_expression
				a:   test
				b:   consequent
				c:   alternate
			)
		}
		.sequence_expression {
			return g.sequence_expression(value)!
		}
		.template_literal {
			mut expressions := []&CodeNode{cap: value.subexprs.len}
			for place in value.subexprs {
				expressions << g.place_expression(place)!
			}
			return code_node(
				typ:  .template_literal
				text: value.quasis.map(it.raw).join('\x00')
				list: expressions
			)
		}
		.load_global {
			return code_node(typ: .identifier, text: value.binding.name)
		}
		.reg_exp_literal {
			return code_node(typ: .reg_exp_literal, text: '${value.text}/${value.text2}')
		}
		.meta_property {
			return code_node(typ: .meta_property, text: '${value.text}.${value.text2}')
		}
		.await {
			return code_node(typ: .await_expression, a: g.place_expression(value.value)!)
		}
		.get_iterator {
			return g.place_expression(value.collection)!
		}
		.iterator_next {
			return g.place_expression(value.iterator)!
		}
		.next_property_of {
			return g.place_expression(value.value)!
		}
		.postfix_update, .prefix_update {
			return code_node(
				typ:      .update_expression
				text:     value.operator
				a:        g.place_expression(value.update_lvalue)!
				computed: value.kind == .prefix_update
			)
		}
		.store_local {
			if value.lvalue.kind != .reassign {
				return invariant_error('Unexpected StoreLocal in codegenInstructionValue',
					'', value.loc)
			}
			left := g.lvalue_place(value.lvalue.place)!
			return assignment_expression(left, g.place_expression(value.value)!)
		}
		.store_global {
			left := code_node(typ: .identifier, text: value.text)
			return assignment_expression(left, g.place_expression(value.value)!)
		}
		.start_memoize, .finish_memoize, .debugger, .declare_local, .declare_context, .destructure,
		.object_method, .store_context, .unsupported_node {
			return invariant_error('Unexpected ${value.kind.text()} in codegenInstructionValue',
				'', value.loc)
		}
	}
}

fn primitive_node(value PrimitiveValue) &CodeNode {
	return match value.kind {
		.number {
			if value.num < 0 {
				code_node(
					typ:  .unary_expression
					text: '-'
					a:    code_node(typ: .numeric_literal, num: -value.num)
				)
			} else {
				code_node(typ: .numeric_literal, num: value.num)
			}
		}
		.boolean {
			code_node(typ: .boolean_literal, computed: value.b)
		}
		.string_ {
			code_node(typ: .string_literal, text: value.str)
		}
		.null {
			code_node(typ: .null_literal)
		}
		.undefined {
			code_node(typ: .identifier, text: 'undefined')
		}
	}
}

fn (mut g Codegen) optional_expression(value &InstructionValue) !&CodeNode {
	inner := g.expression(value.inner_value)!
	match inner.typ {
		.optional_call_expression, .call_expression {
			return code_node(
				typ:      .optional_call_expression
				a:        inner.a
				list:     inner.list
				optional: value.optional
			)
		}
		.optional_member_expression, .member_expression {
			if !inner.b.typ.is(.expression) {
				return invariant_error('Private names are validated during lowering', '',
					inner.b.location())
			}
			return code_node(
				typ:      .optional_member_expression
				a:        inner.a
				b:        inner.b
				computed: inner.computed
				optional: value.optional
			)
		}
		else {
			return invariant_error('Expected an optional value to resolve to a call expression or member expression',
				'Got a `${inner.typ.name()}`', value.loc)
		}
	}
}

fn (mut g Codegen) method_call(value &InstructionValue) !&CodeNode {
	get_hook_kind(g.env, value.property.identifier)!
	member := g.place_expression(value.property)!
	if member.typ !in [.member_expression, .optional_member_expression] {
		return invariant_error_message('[Codegen] Internal error: MethodCall::property must be an unpromoted + unmemoized MemberExpression',
			'', "Got: '${member.typ.name()}'", member.location())
	}
	receiver := g.place_expression(value.receiver)!
	if !are_nodes_equivalent(member.a, receiver) {
		return invariant_error('[Codegen] Internal error: Forget should always generate MethodCall::property as a MemberExpression of MethodCall::receiver',
			'', member.location())
	}
	return code_node(typ: .call_expression, a: member, list: g.arguments(value.args)!)
}

fn (mut g Codegen) object_expression(value &InstructionValue) !&CodeNode {
	mut properties := []&CodeNode{cap: value.properties.len}
	for property in value.properties {
		if property.is_spread {
			properties << code_node(typ: .spread_element, a: g.place_expression(property.place)!)
			continue
		}
		key := g.property_key(property.key)!
		if !property.is_method {
			properties << code_node(
				typ:      .object_property
				a:        key
				b:        g.place_expression(property.place)!
				computed: property.key.kind == .computed
			)
			continue
		}
		method := g.object_methods[property.place.identifier.id] or {
			return invariant_error('Expected ObjectMethod instruction', '', generated_source)
		}
		mut reactive := build_reactive_function(method.lowered_func)!
		prune_unused_labels(mut reactive)!
		prune_unused_lvalues(reactive)!
		body := g.nested_function(reactive)!
		// Upstream does not tell the builder that the key is computed, and it only takes these.
		if key.typ !in [.identifier, .string_literal, .numeric_literal, .big_int_literal] {
			return error('TypeError: Property key of ObjectMethod expected node to be of a type ["Identifier","StringLiteral","NumericLiteral","BigIntLiteral"] but instead got "${key.typ.name()}"')
		}
		properties << code_node(typ: .object_method, a: key, b: body)
	}
	return code_node(typ: .object_expression, list: properties)
}

fn (mut g Codegen) function_expression(value &InstructionValue) !&CodeNode {
	mut reactive := build_reactive_function(value.lowered_func)!
	prune_unused_labels(mut reactive)!
	prune_unused_lvalues(reactive)!
	prune_hoisted_contexts(mut reactive)!
	body := g.nested_function(reactive)!
	node := code_node(
		typ: if value.function_type == .arrow_function_expression {
			NodeType.arrow_function_expression
		} else {
			.function_expression
		}
		a:   body
	)
	if g.env.config.enable_name_anonymous_functions && value.name == '' && value.name_hint != '' {
		name := code_node(typ: .string_literal, text: value.name_hint)
		return code_node(
			typ:      .member_expression
			a:        code_node(
				typ:  .object_expression
				list: [code_node(typ: .object_property, a: name, b: node)]
			)
			b:        name
			computed: true
		)
	}
	return node
}

fn (mut g Codegen) sequence_expression(value &InstructionValue) !&CodeNode {
	mut body := []&CodeNode{}
	g.statements(value.instructions.map(instruction_statement(it)), mut body)!
	mut expressions := []&CodeNode{}
	for stmt in body {
		if stmt.typ == .expression_statement && !isnil(stmt.a) {
			expressions << stmt.a
			continue
		}
		mut what := stmt.typ.name()
		if stmt.typ == .variable_declaration && stmt.list.len > 0 {
			declarator := stmt.list[0]
			name := if declarator.a.typ == .identifier { declarator.a.text } else { 'undefined' }
			g.todo("(CodegenReactiveFunction::codegenInstructionValue) Cannot declare variables in a value block, tried to declare '${name}'",
				declarator.location())!
			what = '[object Object]'
		} else {
			g.todo('(CodegenReactiveFunction::codegenInstructionValue) Handle conversion of ${what} to expression',
				stmt.location())!
		}
		expressions << code_node(typ: .string_literal, text: 'TODO handle ${what}')
	}
	last := g.expression(value.inner_value)!
	if expressions.len == 0 {
		return last
	}
	expressions << last
	return code_node(typ: .sequence_expression, list: expressions)
}

// ---------------------------------------------------------------------------- JSX

fn (mut g Codegen) jsx_expression(value &InstructionValue) !&CodeNode {
	for attribute in value.props {
		g.place_expression(attribute.place)!
	}
	tag := if isnil(value.tag) {
		code_node(typ: .string_literal, text: value.tag_name)
	} else {
		g.place_expression(value.tag)!
	}
	if tag.typ == .member_expression {
		check_jsx_member(tag)!
	} else if tag.typ !in [.identifier, .string_literal] {
		return invariant_error('Expected JSX tag to be an identifier or string, got `${tag.typ.name()}`',
			'', tag.location())
	}
	if tag.typ == .string_literal && tag.text in ['fbt:param', 'fbs:param'] {
		if !value.has_children {
			return invariant_error('Expected fbt element to have children', '', value.loc)
		}
	}
	for child in value.children {
		g.jsx_child(child)!
	}
	return code_node(typ: .jsx_element)
}

// check_jsx_member is convertMemberExpressionToJsx.
fn check_jsx_member(expr &CodeNode) ! {
	mut at := unsafe { expr }
	for {
		if at.b.typ != .identifier {
			return invariant_error('Expected JSX member expression property to be a string',
				'', at.location())
		}
		if at.a.typ == .identifier {
			return
		}
		if at.a.typ != .member_expression {
			return invariant_error('Expected JSX member expression to be an identifier or nested member expression',
				'', at.a.location())
		}
		at = at.a
	}
}

// jsx_child is codegenJsxElement and codegenJsxFbtChildElement.
fn (mut g Codegen) jsx_child(place &Place) ! {
	value := g.place(place)!
	if value.typ !in [.jsx_text, .jsx_element, .jsx_fragment] {
		to_expression(value)!
	}
}
