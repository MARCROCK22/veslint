module react_compiler

// Port of BuildHIR.ts: the expressions.

// max_lowering_depth is how many expressions can be one inside the other. The compiler upstream stops
// with "Maximum call stack size exceeded" at some depth, and then there are no reports.
const max_lowering_depth = 1200

// is_expression is `path.isExpression()`: an Identifier is one only where it is a use.
fn (n &Node) is_expression() bool {
	if isnil(n) {
		return false
	}
	return if n.typ == .identifier { n.is_referenced_identifier() } else { n.is(.expression) }
}

fn (mut b HIRBuilder) lower_expression_to_temporary(expr &Node) !&Place {
	return b.lower_value_to_temporary(b.lower_expression(expr)!)
}

fn (mut b HIRBuilder) lower_expression(expr &Node) !&InstructionValue {
	b.env.lowering_depth++
	if b.env.lowering_depth > max_lowering_depth {
		return error('Maximum call stack size exceeded')
	}
	value := b.lower_expression_kind(expr)!
	b.env.lowering_depth--
	return value
}

fn (mut b HIRBuilder) lower_expression_kind(expr &Node) !&InstructionValue {
	match expr.typ {
		.identifier {
			place := b.lower_identifier(expr)!
			return &InstructionValue{
				kind:  b.load_kind(expr)
				place: place
				loc:   expr.loc
			}
		}
		.null_literal {
			return primitive_value(primitive_null(), expr.loc)
		}
		.boolean_literal {
			return primitive_value(primitive_boolean(expr.value), expr.loc)
		}
		.numeric_literal {
			return primitive_value(primitive_number(expr.num), expr.loc)
		}
		.string_literal {
			return primitive_value(primitive_string(expr.str), expr.loc)
		}
		.object_expression {
			return b.lower_object_expression(expr)!
		}
		.array_expression {
			return b.lower_array_expression(expr)!
		}
		.new_expression {
			callee := unsafe { expr.get(.callee) }
			if !callee.is_expression() {
				b.record(.syntax, 'Expected an expression as the `new` expression receiver (v8 intrinsics are not supported)',
					'Got a `${callee.typ.name()}`', callee.loc)!
				return unsupported_value(expr, expr.loc)
			}
			place := b.lower_expression_to_temporary(callee)!
			return &InstructionValue{
				kind:   .new_expression
				callee: place
				args:   b.lower_arguments(expr.list(.arguments))!
				loc:    expr.loc
			}
		}
		.optional_call_expression {
			return b.lower_optional_call(expr, no_id)!
		}
		.call_expression {
			return b.lower_call(expr)!
		}
		.binary_expression {
			left := unsafe { expr.get(.left) }
			if !left.is_expression() {
				b.record_todo('(BuildHIR::lowerExpression) Expected Expression, got ${left.typ.name()} lval in BinaryExpression',
					left.loc)!
				return unsupported_value(expr, expr.loc)
			}
			left_place := b.lower_expression_to_temporary(left)!
			right := b.lower_expression_to_temporary(unsafe { expr.get(.right) })!
			return &InstructionValue{
				kind:     .binary_expression
				operator: expr.operator
				left:     left_place
				right:    right
				loc:      expr.loc
			}
		}
		.sequence_expression {
			return b.lower_sequence(expr)!
		}
		.conditional_expression {
			return b.lower_conditional(expr)!
		}
		.logical_expression {
			return b.lower_logical(expr)!
		}
		.assignment_expression {
			return b.lower_assignment_expression(expr)!
		}
		.optional_member_expression {
			_, value := b.lower_optional_member(expr, no_id)!
			return load_local_value(value, value.loc)
		}
		.member_expression {
			member := b.lower_member(expr, unsafe { nil })!
			place := b.lower_value_to_temporary(member.value)
			return load_local_value(place, place.loc)
		}
		.jsx_element {
			return b.lower_jsx_expression(expr)!
		}
		.jsx_fragment {
			return &InstructionValue{
				kind:     .jsx_fragment
				children: b.lower_jsx_children(expr)!
				loc:      expr.loc
			}
		}
		.arrow_function_expression, .function_expression {
			return b.lower_function_to_value(expr)!
		}
		.tagged_template_expression {
			return b.lower_tagged_template(expr)!
		}
		.template_literal {
			return b.lower_template(expr)!
		}
		.unary_expression {
			return b.lower_unary(expr)!
		}
		.await_expression {
			return &InstructionValue{
				kind:  .await
				value: b.lower_expression_to_temporary(unsafe { expr.get(.argument) })!
				loc:   expr.loc
			}
		}
		.ts_as_expression, .ts_satisfies_expression {
			annotation := unsafe { expr.get(.type_annotation) }
			value := b.lower_expression_to_temporary(unsafe { expr.get(.expression) })!
			return &InstructionValue{
				kind:                 .type_cast_expression
				value:                value
				type_annotation:      annotation
				type_annotation_kind: if expr.typ == .ts_as_expression {
					TypeAnnotationKind.as_
				} else {
					TypeAnnotationKind.satisfies
				}
				type_:                lower_type(annotation, mut b.env)
				loc:                  expr.loc
			}
		}
		.update_expression {
			return b.lower_update(expr)!
		}
		.reg_exp_literal {
			return &InstructionValue{
				kind:  .reg_exp_literal
				text:  expr.str
				text2: expr.raw
				loc:   expr.loc
			}
		}
		.ts_instantiation_expression, .ts_non_null_expression {
			return b.lower_expression(unsafe { expr.get(.expression) })!
		}
		.meta_property {
			meta := unsafe { expr.get(.meta).name }
			property := unsafe { expr.get(.property).name }
			if meta == 'import' && property == 'meta' {
				return &InstructionValue{
					kind:  .meta_property
					text:  meta
					text2: property
					loc:   expr.loc
				}
			}
			b.record_todo('(BuildHIR::lowerExpression) Handle MetaProperty expressions other than import.meta',
				expr.loc)!
			return unsupported_value(expr, expr.loc)
		}
		else {
			b.record_todo('(BuildHIR::lowerExpression) Handle ${expr.typ.name()} expressions',
				expr.loc)!
			return unsupported_value(expr, expr.loc)
		}
	}
}

// lower_property_key is lowerObjectPropertyKey, or none when the key is not supported.
fn (mut b HIRBuilder) lower_property_key(property &Node) !(ObjectPropertyKey, bool) {
	key := unsafe { property.get(.key) }
	if key.typ == .string_literal {
		return ObjectPropertyKey{
			kind: .string_
			name: key.str
		}, true
	}
	if property.computed && key.is_expression() {
		return ObjectPropertyKey{
			kind:     .computed
			computed: b.lower_expression_to_temporary(key)!
		}, true
	}
	if key.typ == .identifier || key.typ == .numeric_literal {
		return ObjectPropertyKey{
			kind: .identifier
			name: if key.typ == .identifier { key.name } else { js_number_string(key.num) }
		}, true
	}
	b.record_todo('(BuildHIR::lowerExpression) Expected Identifier, got ${key.typ.name()} key in ObjectExpression',
		key.loc)!
	return ObjectPropertyKey{}, false
}

fn (mut b HIRBuilder) lower_object_expression(expr &Node) !&InstructionValue {
	mut properties := []ObjectProperty{}
	for property in expr.list(.properties) {
		match property.typ {
			.object_property {
				key, ok := b.lower_property_key(property)!
				if !ok {
					continue
				}
				value := unsafe { property.get(.value) }
				if !value.is_expression() {
					b.record_todo('(BuildHIR::lowerExpression) Handle ${value.typ.name()} values in ObjectExpression',
						value.loc)!
					continue
				}
				properties << ObjectProperty{
					key:   key
					place: b.lower_expression_to_temporary(value)!
				}
			}
			.spread_element {
				properties << ObjectProperty{
					is_spread: true
					place:     b.lower_expression_to_temporary(unsafe { property.get(.argument) })!
				}
			}
			.object_method {
				if property.kind != 'method' {
					b.record_todo('(BuildHIR::lowerExpression) Handle ${property.kind} functions in ObjectExpression',
						property.loc)!
					continue
				}
				place := b.lower_value_to_temporary(&InstructionValue{
					kind:         .object_method
					lowered_func: b.lower_nested_function(property)!
					loc:          property.loc
				})
				key, ok := b.lower_property_key(property)!
				if !ok {
					continue
				}
				properties << ObjectProperty{
					is_method: true
					key:       key
					place:     place
				}
			}
			else {
				b.record_todo('(BuildHIR::lowerExpression) Handle ${property.typ.name()} properties in ObjectExpression',
					property.loc)!
			}
		}
	}
	return &InstructionValue{
		kind:       .object_expression
		properties: properties
		loc:        expr.loc
	}
}

fn (mut b HIRBuilder) lower_array_expression(expr &Node) !&InstructionValue {
	mut elements := []PlaceItem{}
	for element in expr.list(.elements) {
		if isnil(element) {
			elements << PlaceItem{
				kind: .hole
			}
		} else if element.is_expression() {
			elements << PlaceItem{
				place: b.lower_expression_to_temporary(element)!
			}
		} else if element.typ == .spread_element {
			elements << PlaceItem{
				kind:  .spread
				place: b.lower_expression_to_temporary(unsafe { element.get(.argument) })!
			}
		} else {
			b.record_todo('(BuildHIR::lowerExpression) Handle ${element.typ.name()} elements in ArrayExpression',
				element.loc)!
		}
	}
	return &InstructionValue{
		kind:     .array_expression
		elements: elements
		loc:      expr.loc
	}
}

fn (mut b HIRBuilder) lower_call(expr &Node) !&InstructionValue {
	callee := unsafe { expr.get(.callee) }
	if !callee.is_expression() {
		b.record_todo('Expected Expression, got ${callee.typ.name()} in CallExpression (v8 intrinsics not supported). This error is likely caused by a bug in React Compiler. Please file an issue',
			callee.loc)!
		return unsupported_value(expr, expr.loc)
	}
	if callee.typ == .member_expression {
		member := b.lower_member(callee, unsafe { nil })!
		property := b.lower_value_to_temporary(member.value)
		args := b.lower_arguments(expr.list(.arguments))!
		return &InstructionValue{
			kind:     .method_call
			receiver: member.object
			property: property.clone()
			args:     args
			loc:      expr.loc
		}
	}
	place := b.lower_expression_to_temporary(callee)!
	args := b.lower_arguments(expr.list(.arguments))!
	return &InstructionValue{
		kind:   .call_expression
		callee: place
		args:   args
		loc:    expr.loc
	}
}

fn (mut b HIRBuilder) lower_arguments(arguments []&Node) ![]PlaceItem {
	mut args := []PlaceItem{cap: arguments.len}
	for argument in arguments {
		if argument.typ == .spread_element {
			args << PlaceItem{
				kind:  .spread
				place: b.lower_expression_to_temporary(unsafe { argument.get(.argument) })!
			}
		} else if argument.is_expression() {
			args << PlaceItem{
				place: b.lower_expression_to_temporary(argument)!
			}
		} else {
			b.record_todo('(BuildHIR::lowerExpression) Handle ${argument.typ.name()} arguments in CallExpression',
				argument.loc)!
		}
	}
	return args
}

fn (mut b HIRBuilder) lower_sequence(expr &Node) !&InstructionValue {
	continuation := b.reserve(b.current_block_kind())
	place := b.build_temporary_place(expr.loc)
	block := b.reserve(.sequence)
	saved := b.begin(block)
	mut last := unsafe { &Place(nil) }
	for item in expr.list(.expressions) {
		last = b.lower_expression_to_temporary(item)!
	}
	if isnil(last) {
		b.record(.syntax, 'Expected sequence expression to have at least one expression',
			'', expr.loc)!
	} else {
		b.store_const(place, last, expr.loc)
	}
	b.end(saved, goto_terminal(continuation.id, .break_, expr.loc))
	b.terminate_with_continuation(&Terminal{
		kind:        .sequence
		block:       block.id
		fallthrough: continuation.id
		loc:         expr.loc
	}, continuation)
	return load_local_value(place, place.loc)
}

fn (mut b HIRBuilder) lower_conditional(expr &Node) !&InstructionValue {
	continuation := b.reserve(b.current_block_kind())
	test_block := b.reserve(.value)
	place := b.build_temporary_place(expr.loc)
	mut ids := []int{cap: 2}
	for key in [Key.consequent, Key.alternate] {
		branch := unsafe { expr.get(key) }
		block := b.reserve(.value)
		saved := b.begin(block)
		value := b.lower_expression_to_temporary(branch)!
		b.store_const(place, value, expr.loc)
		b.end(saved, goto_terminal(continuation.id, .break_, branch.loc))
		ids << block.id
	}
	b.terminate_with_continuation(&Terminal{
		kind:        .ternary
		test_block:  test_block.id
		fallthrough: continuation.id
		loc:         expr.loc
	}, test_block)
	test := b.lower_expression_to_temporary(unsafe { expr.get(.test) })!
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        test.clone()
		consequent:  ids[0]
		alternate:   ids[1]
		fallthrough: continuation.id
		loc:         expr.loc
	}, continuation)
	return load_local_value(place, place.loc)
}

fn (mut b HIRBuilder) lower_logical(expr &Node) !&InstructionValue {
	continuation := b.reserve(b.current_block_kind())
	test_block := b.reserve(.value)
	place := b.build_temporary_place(expr.loc)
	left_place := b.build_temporary_place(unsafe { expr.get(.left).loc })
	consequent := b.reserve(.value)
	mut saved := b.begin(consequent)
	b.store_const(place, left_place.clone(), left_place.loc)
	b.end(saved, goto_terminal(continuation.id, .break_, left_place.loc))
	alternate := b.reserve(.value)
	saved = b.begin(alternate)
	right := b.lower_expression_to_temporary(unsafe { expr.get(.right) })!
	b.store_const(place, right.clone(), right.loc)
	b.end(saved, goto_terminal(continuation.id, .break_, right.loc))
	b.terminate_with_continuation(&Terminal{
		kind:        .logical
		test_block:  test_block.id
		operator:    expr.operator
		fallthrough: continuation.id
		loc:         expr.loc
	}, test_block)
	left := b.lower_expression_to_temporary(unsafe { expr.get(.left) })!
	b.push(&Instruction{
		lvalue: left_place.clone()
		value:  load_local_value(left, expr.loc)
		loc:    expr.loc
	})
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        left_place.clone()
		consequent:  consequent.id
		alternate:   alternate.id
		fallthrough: continuation.id
		loc:         expr.loc
	}, continuation)
	return load_local_value(place, place.loc)
}

fn (mut b HIRBuilder) lower_tagged_template(expr &Node) !&InstructionValue {
	quasi := unsafe { expr.get(.quasi) }
	if quasi.list(.expressions).len != 0 {
		b.record_todo('(BuildHIR::lowerExpression) Handle tagged template with interpolations',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	quasis := quasi.list(.quasis)
	if quasis.len != 1 {
		return invariant_error("there should be only one quasi as we don't support interpolations yet",
			'', expr.loc)
	}
	value := template_quasi(quasis[0])
	if !value.has_cooked || value.raw != value.cooked {
		b.record_todo('(BuildHIR::lowerExpression) Handle tagged template where cooked value is different from raw value',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	return &InstructionValue{
		kind:   .tagged_template_expression
		tag:    b.lower_expression_to_temporary(unsafe { expr.get(.tag) })!
		quasis: [value]
		loc:    expr.loc
	}
}

fn template_quasi(node &Node) TemplateQuasi {
	return TemplateQuasi{
		raw:        node.raw
		cooked:     node.str
		has_cooked: node.has_cooked
	}
}

fn (mut b HIRBuilder) lower_template(expr &Node) !&InstructionValue {
	expressions := expr.list(.expressions)
	quasis := expr.list(.quasis)
	if expressions.len != quasis.len - 1 {
		b.record(.syntax, 'Unexpected quasi and subexpression lengths in template literal',
			'', expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	if expressions.any(!it.is_expression()) {
		b.record_todo('(BuildHIR::lowerAssignment) Handle TSType in TemplateLiteral.',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	mut subexprs := []&Place{cap: expressions.len}
	for e in expressions {
		subexprs << b.lower_expression_to_temporary(e)!
	}
	return &InstructionValue{
		kind:     .template_literal
		subexprs: subexprs
		quasis:   quasis.map(template_quasi(it))
		loc:      expr.loc
	}
}

fn (mut b HIRBuilder) lower_unary(expr &Node) !&InstructionValue {
	argument := unsafe { expr.get(.argument) }
	if expr.operator != 'delete' {
		return &InstructionValue{
			kind:     .unary_expression
			operator: expr.operator
			value:    b.lower_expression_to_temporary(argument)!
			loc:      expr.loc
		}
	}
	if argument.typ != .member_expression {
		b.env.record_error(new_error_detail(
			category:    .syntax
			reason:      'Only object properties can be deleted'
			loc:         expr.loc
			suggestions: [
				Suggestion{
					description: 'Remove this line'
					op:          .remove
					start:       expr.loc.start
					end:         expr.loc.end
				},
			]
		))!
		return unsupported_value(expr, expr.loc)
	}
	member := b.lower_member(argument, unsafe { nil })!
	if isnil(member.computed) {
		return &InstructionValue{
			kind:          .property_delete
			object:        member.object
			property_name: member.property
			loc:           expr.loc
		}
	}
	return &InstructionValue{
		kind:     .computed_delete
		object:   member.object
		property: member.computed
		loc:      expr.loc
	}
}

fn (mut b HIRBuilder) lower_update(expr &Node) !&InstructionValue {
	argument := unsafe { expr.get(.argument) }
	if argument.typ == .member_expression {
		member := b.lower_member(argument, unsafe { nil })!
		previous := b.lower_value_to_temporary(member.value)
		updated := b.lower_value_to_temporary(&InstructionValue{
			kind:     .binary_expression
			operator: if expr.operator == '++' { '+' } else { '-' }
			left:     previous.clone()
			right:    b.lower_value_to_temporary(primitive_value(primitive_number(1),
				generated_source))
			loc:      argument.loc
		})
		new_value := b.lower_value_to_temporary(member.store(updated, argument.loc))
		return load_local_value(if expr.prefix { new_value.clone() } else { previous.clone() },
			expr.loc)
	}
	if argument.typ != .identifier {
		b.record_todo('(BuildHIR::lowerExpression) Handle UpdateExpression with ${argument.typ.name()} argument',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	if b.is_context_identifier(argument) {
		b.record_todo('(BuildHIR::lowerExpression) Handle UpdateExpression to variables captured within lambdas.',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	lvalue, kind := unsafe { b.lower_identifier_for_assignment(argument.loc, .reassign, argument)! }
	if kind == .failed {
		if !b.env.has_errors() {
			b.record(.invariant, '(BuildHIR::lowerExpression) Found an invalid UpdateExpression without a previously reported error',
				'', expr.loc)!
		}
		return unsupported_value(expr, expr.loc)
	}
	if kind == .global {
		b.record_todo('(BuildHIR::lowerExpression) Support UpdateExpression where argument is a global',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	value := b.lower_identifier(argument)!
	return &InstructionValue{
		kind:          if expr.prefix {
			InstructionValueKind.prefix_update
		} else {
			InstructionValueKind.postfix_update
		}
		update_lvalue: lvalue
		operator:      expr.operator
		value:         value
		loc:           expr.loc
	}
}

// ---------------------------------------------------------------------------- members

// LoweredMember: the property is `computed` (a place) if it is not nil, and otherwise `property`.
struct LoweredMember {
	object   &Place
	property PropertyLiteral
	computed &Place = unsafe { nil }
	value    &InstructionValue
}

// store is the value that stores `value` in the member.
fn (m &LoweredMember) store(value &Place, loc SourceLocation) &InstructionValue {
	if isnil(m.computed) {
		return &InstructionValue{
			kind:          .property_store
			object:        m.object.clone()
			property_name: m.property
			value:         value.clone()
			loc:           loc
		}
	}
	return &InstructionValue{
		kind:     .computed_store
		object:   m.object.clone()
		property: m.computed.clone()
		value:    value.clone()
		loc:      loc
	}
}

// lower_member is lowerMemberExpression. `lowered_object` is nil when the object is not lowered yet.
fn (mut b HIRBuilder) lower_member(expr &Node, lowered_object &Place) !LoweredMember {
	property := unsafe { expr.get(.property) }
	object := if isnil(lowered_object) {
		b.lower_expression_to_temporary(unsafe { expr.get(.object) })!
	} else {
		lowered_object
	}
	if expr.computed && property.typ != .numeric_literal {
		place := b.lower_expression_to_temporary(property)!
		return LoweredMember{
			object:   object
			computed: place
			value:    &InstructionValue{
				kind:     .computed_load
				object:   object.clone()
				property: place.clone()
				loc:      expr.loc
			}
		}
	}
	if property.typ !in [.identifier, .numeric_literal] {
		b.record_todo('(BuildHIR::lowerMemberExpression) Handle ${property.typ.name()} property',
			property.loc)!
		return LoweredMember{
			object:   object
			property: property_string(if property.typ == .private_name {
				'#' + unsafe { property.get(.id).name }
			} else {
				''
			})
			value:    unsupported_value(expr, expr.loc)
		}
	}
	name := if property.typ == .identifier {
		property_string(property.name)
	} else {
		property_number(property.num)
	}
	return LoweredMember{
		object:   object
		property: name
		value:    &InstructionValue{
			kind:          .property_load
			object:        object.clone()
			property_name: name
			loc:           expr.loc
		}
	}
}

// optional_alternate is the block of an optional chain that gives `undefined` when the chain stops.
fn (mut b HIRBuilder) optional_alternate(place &Place, continuation int, loc SourceLocation) int {
	block := b.reserve(.value)
	saved := b.begin(block)
	temp := b.lower_value_to_temporary(undefined_value(loc))
	b.store_const(place, temp.clone(), loc)
	b.end(saved, goto_terminal(continuation, .break_, loc))
	return block.id
}

// lower_optional_member lowers `a?.b` and what follows in its chain, and gives the places of the object
// and of the value. `parent_alternate` is the alternate block of the rest of the chain, or no_id.
fn (mut b HIRBuilder) lower_optional_member(expr &Node, parent_alternate int) !(&Place, &Place) {
	place := b.build_temporary_place(expr.loc)
	continuation := b.reserve(b.current_block_kind())
	consequent := b.reserve(.value)
	alternate := if parent_alternate != no_id {
		parent_alternate
	} else {
		b.optional_alternate(place, continuation.id, expr.loc)
	}
	test_block := b.reserve(.value)
	mut saved := b.begin(test_block)
	object_node := unsafe { expr.get(.object) }
	mut object := unsafe { &Place(nil) }
	if object_node.typ == .optional_member_expression {
		_, object = b.lower_optional_member(object_node, alternate)!
	} else if object_node.typ == .optional_call_expression {
		object = b.lower_value_to_temporary(b.lower_optional_call(object_node, alternate)!)
	} else {
		object = b.lower_expression_to_temporary(object_node)!
	}
	b.end(saved, &Terminal{
		kind:        .branch
		test:        object.clone()
		consequent:  consequent.id
		alternate:   alternate
		fallthrough: continuation.id
		loc:         expr.loc
	})
	saved = b.begin(consequent)
	member := b.lower_member(expr, object)!
	temp := b.lower_value_to_temporary(member.value)
	b.store_const(place, temp.clone(), expr.loc)
	b.end(saved, goto_terminal(continuation.id, .break_, expr.loc))
	b.terminate_with_continuation(&Terminal{
		kind:        .optional
		optional:    expr.optional
		test_block:  test_block.id
		fallthrough: continuation.id
		loc:         expr.loc
	}, continuation)
	return object, place
}

fn (mut b HIRBuilder) lower_optional_call(expr &Node, parent_alternate int) !&InstructionValue {
	callee_node := unsafe { expr.get(.callee) }
	place := b.build_temporary_place(expr.loc)
	continuation := b.reserve(b.current_block_kind())
	consequent := b.reserve(.value)
	alternate := if parent_alternate != no_id {
		parent_alternate
	} else {
		b.optional_alternate(place, continuation.id, expr.loc)
	}
	test_block := b.reserve(.value)
	mut saved := b.begin(test_block)
	mut callee := unsafe { &Place(nil) } // or the property, when there is a receiver
	mut receiver := unsafe { &Place(nil) }
	match callee_node.typ {
		.optional_call_expression {
			callee = b.lower_value_to_temporary(b.lower_optional_call(callee_node, alternate)!)
		}
		.optional_member_expression {
			receiver, callee = b.lower_optional_member(callee_node, alternate)!
		}
		.member_expression {
			member := b.lower_member(callee_node, unsafe { nil })!
			callee = b.lower_value_to_temporary(member.value)
			receiver = member.object
		}
		else {
			callee = b.lower_expression_to_temporary(callee_node)!
		}
	}
	b.end(saved, &Terminal{
		kind:        .branch
		test:        callee.clone()
		consequent:  consequent.id
		alternate:   alternate
		fallthrough: continuation.id
		loc:         expr.loc
	})
	saved = b.begin(consequent)
	args := b.lower_arguments(expr.list(.arguments))!
	temp := b.build_temporary_place(expr.loc)
	b.push(&Instruction{
		lvalue: temp.clone()
		value:  if isnil(receiver) {
			&InstructionValue{
				kind:   .call_expression
				callee: callee.clone()
				args:   args
				loc:    expr.loc
			}
		} else {
			&InstructionValue{
				kind:     .method_call
				receiver: receiver.clone()
				property: callee.clone()
				args:     args
				loc:      expr.loc
			}
		}
		loc:    expr.loc
	})
	b.store_const(place, temp.clone(), expr.loc)
	b.end(saved, goto_terminal(continuation.id, .break_, expr.loc))
	b.terminate_with_continuation(&Terminal{
		kind:        .optional
		optional:    expr.optional
		test_block:  test_block.id
		fallthrough: continuation.id
		loc:         expr.loc
	}, continuation)
	return load_local_value(place, place.loc)
}

// ---------------------------------------------------------------------------- reorderable expressions

// lower_reorderable_expression lowers an expression that is evaluated in another order than the
// source's (a default value, the test of a `case`).
fn (mut b HIRBuilder) lower_reorderable_expression(expr &Node) !&Place {
	if !b.is_reorderable(expr, true)! {
		b.record_todo('(BuildHIR::node.lowerReorderableExpression) Expression type `${expr.typ.name()}` cannot be safely reordered',
			expr.loc)!
	}
	return b.lower_expression_to_temporary(expr)
}

fn (mut b HIRBuilder) is_reorderable(expr &Node, allow_local bool) !bool {
	match expr.typ {
		.identifier {
			binding := b.resolve_identifier(expr)!
			return isnil(binding.identifier) || allow_local
		}
		.ts_instantiation_expression, .ts_as_expression, .ts_non_null_expression {
			return b.is_reorderable(unsafe { expr.get(.expression) }, allow_local)
		}
		.reg_exp_literal, .string_literal, .numeric_literal, .null_literal, .boolean_literal,
		.big_int_literal {
			return true
		}
		.unary_expression {
			if expr.operator !in ['!', '+', '-'] {
				return false
			}
			return b.is_reorderable(unsafe { expr.get(.argument) }, allow_local)
		}
		.logical_expression {
			return b.is_reorderable(unsafe { expr.get(.left) }, allow_local)!
				&& b.is_reorderable(unsafe { expr.get(.right) }, allow_local)!
		}
		.conditional_expression {
			return b.is_reorderable(unsafe { expr.get(.test) }, allow_local)!
				&& b.is_reorderable(unsafe { expr.get(.consequent) }, allow_local)!
				&& b.is_reorderable(unsafe { expr.get(.alternate) }, allow_local)!
		}
		.array_expression {
			return b.all_reorderable(expr.list(.elements), allow_local)
		}
		.object_expression {
			for property in expr.list(.properties) {
				if property.typ != .object_property || property.computed {
					return false
				}
				value := unsafe { property.get(.value) }
				if !value.is_expression() || !b.is_reorderable(value, allow_local)! {
					return false
				}
			}
			return true
		}
		.member_expression {
			mut inner := unsafe { expr }
			for inner.typ == .member_expression {
				inner = unsafe { inner.get(.object) }
			}
			return inner.typ == .identifier && isnil(b.resolve_identifier(inner)!.identifier)
		}
		.arrow_function_expression {
			body := unsafe { expr.get(.body) }
			if body.typ == .block_statement {
				return body.list(.body).len == 0
			}
			return b.is_reorderable(body, false)
		}
		.call_expression, .new_expression {
			callee := unsafe { expr.get(.callee) }
			return callee.is_expression() && b.is_reorderable(callee, allow_local)!
				&& b.all_reorderable(expr.list(.arguments), allow_local)!
		}
		else {
			return false
		}
	}
}

fn (mut b HIRBuilder) all_reorderable(items []&Node, allow_local bool) !bool {
	for item in items {
		if !item.is_expression() || !b.is_reorderable(item, allow_local)! {
			return false
		}
	}
	return true
}

// ---------------------------------------------------------------------------- JSX

fn (mut b HIRBuilder) lower_jsx_expression(expr &Node) !&InstructionValue {
	opening := unsafe { expr.get(.opening_element) }
	name_node := unsafe { opening.get(.name) }
	tag, tag_name := unsafe { b.lower_jsx_element_name(name_node)! }
	mut props := []JsxAttribute{}
	for attribute in opening.list(.attributes) {
		if attribute.typ == .jsx_spread_attribute {
			props << JsxAttribute{
				is_spread: true
				place:     b.lower_expression_to_temporary(unsafe { attribute.get(.argument) })!
			}
			continue
		}
		b.lower_jsx_attribute(attribute, mut props)!
	}
	is_fbt := tag_name in ['fbt', 'fbs']
	if is_fbt {
		if name_node.typ == .jsx_identifier {
			identifier := b.resolve_identifier(name_node)!
			if !isnil(identifier.identifier) {
				return invariant_error('<${tag_name}> tags should be module-level imports',
					'', name_node.loc)
			}
		}
		b.check_fbt(expr, tag_name)!
		b.fbt_depth++
	}
	children := b.lower_jsx_children(expr)!
	if is_fbt {
		b.fbt_depth--
	}
	closing := unsafe { expr.get(.closing_element) }
	return &InstructionValue{
		kind:         .jsx_expression
		tag:          tag
		tag_name:     tag_name
		tag_loc:      name_node.loc
		props:        props
		children:     children
		has_children: children.len > 0
		loc:          expr.loc
		opening_loc:  opening.loc
		closing_loc:  if isnil(closing) { generated_source } else { closing.loc }
	}
}

fn (mut b HIRBuilder) lower_jsx_attribute(attribute &Node, mut props []JsxAttribute) ! {
	name_node := unsafe { attribute.get(.name) }
	mut name := ''
	if name_node.typ == .jsx_identifier {
		name = name_node.name
		if name.contains(':') {
			b.record_todo('(BuildHIR::lowerExpression) Unexpected colon in attribute name `${name}`',
				name_node.loc)!
		}
	} else {
		name = jsx_namespaced_name(name_node)
	}
	value := unsafe { attribute.get(.value) }
	mut place := unsafe { &Place(nil) }
	if isnil(value) {
		place = b.lower_value_to_temporary(primitive_value(primitive_boolean(true), attribute.loc))
	} else if value.typ in [.jsx_element, .string_literal] {
		place = b.lower_expression_to_temporary(value)!
	} else if value.typ != .jsx_expression_container {
		b.record_todo('(BuildHIR::lowerExpression) Handle ${value.typ.name()} attribute values in JSXElement',
			value.loc)!
		return
	} else {
		expression := unsafe { value.get(.expression) }
		if !expression.is_expression() {
			b.record_todo('(BuildHIR::lowerExpression) Handle ${expression.typ.name()} expressions in JSXExpressionContainer within JSXElement',
				value.loc)!
			return
		}
		place = b.lower_expression_to_temporary(expression)!
	}
	props << JsxAttribute{
		name:  name
		place: place
	}
}

fn jsx_namespaced_name(node &Node) string {
	return '${unsafe { node.get(.namespace).name }}:${unsafe { node.get(.name).name }}'
}

struct FbtTags {
mut:
	kinds map[string][]SourceLocation
}

fn (mut f FbtTags) find(node &Node, tag string) {
	for p in node.props {
		items := if p.is_list { p.list } else { [p.node] }
		for item in items {
			if isnil(item) || item.typ == .jsx_closing_element {
				continue
			}
			if item.typ == .jsx_namespaced_name && unsafe { item.get(.namespace).name } == tag {
				name := unsafe { item.get(.name).name }
				if name in f.kinds {
					f.kinds[name] << item.loc
				}
			}
			f.find(item, tag)
		}
	}
}

// check_fbt reports the fbt tags that appear more than once in an element.
fn (mut b HIRBuilder) check_fbt(expr &Node, tag string) ! {
	mut tags := FbtTags{
		kinds: {
			'enum':    []SourceLocation{}
			'plural':  []SourceLocation{}
			'pronoun': []SourceLocation{}
		}
	}
	tags.find(expr, tag)
	for name, locations in tags.kinds {
		if locations.len > 1 {
			mut d := new_diagnostic(
				category:    .todo
				reason:      'Support duplicate fbt tags'
				description: 'Support `<${tag}>` tags with multiple `<${tag}:${name}>` values'
			)
			for loc in locations {
				d = d.with(loc, 'Multiple `<${tag}:${name}>` tags found')
			}
			b.env.record_error(d)!
		}
	}
}

fn (mut b HIRBuilder) lower_jsx_children(expr &Node) ![]&Place {
	mut children := []&Place{}
	for child in expr.list(.children) {
		place := unsafe { b.lower_jsx_child(child)! }
		if !isnil(place) {
			children << place
		}
	}
	return children
}

// lower_jsx_child is lowerJsxElement: the place of a child, or nil when there is nothing to render.
@[unsafe]
fn (mut b HIRBuilder) lower_jsx_child(child &Node) !&Place {
	match child.typ {
		.jsx_element, .jsx_fragment {
			return b.lower_expression_to_temporary(child)
		}
		.jsx_expression_container {
			expression := child.get(.expression)
			if expression.typ == .jsx_empty_expression {
				return unsafe { nil }
			}
			if !expression.is_expression() {
				return invariant_error('(BuildHIR::lowerJsxElement) Expected Expression but found ${expression.typ.name()}!',
					'', expression.loc)
			}
			return b.lower_expression_to_temporary(expression)
		}
		.jsx_text {
			text := if b.fbt_depth > 0 { child.str } else { trim_jsx_text(child.str) }
			if text == '' && b.fbt_depth == 0 {
				return unsafe { nil }
			}
			return b.lower_value_to_temporary(&InstructionValue{
				kind: .jsx_text
				text: text
				loc:  child.loc
			})
		}
		else {
			b.record_todo('(BuildHIR::lowerJsxElement) Unhandled JsxElement, got: ${child.typ.name()}',
				child.loc)!
			return b.lower_value_to_temporary(unsupported_value(child, child.loc))
		}
	}
}

// trim_jsx_text is the text of a JSXText as React renders it ('' for null): the spaces around the line
// breaks go, and the lines are joined with a space.
fn trim_jsx_text(original string) string {
	lines := original.replace('\r\n', '\n').replace('\r', '\n').split('\n')
	mut last_non_empty := 0
	for i, line in lines {
		if line.trim(' \t') != '' {
			last_non_empty = i
		}
	}
	mut text := ''
	for i, line in lines {
		mut trimmed := line.replace('\t', ' ')
		if i != 0 {
			trimmed = trimmed.trim_left(' ')
		}
		if i != lines.len - 1 {
			trimmed = trimmed.trim_right(' ')
		}
		if trimmed != '' {
			text += trimmed
			if i != last_non_empty {
				text += ' '
			}
		}
	}
	return text
}

// lower_jsx_element_name gives the place of a tag, or nil and the name of a builtin one.
@[unsafe]
fn (mut b HIRBuilder) lower_jsx_element_name(node &Node) !(&Place, string) {
	if node.typ == .jsx_identifier {
		if !is_component_name(node.name) {
			return unsafe { &Place(nil) }, node.name
		}
		return b.lower_value_to_temporary(&InstructionValue{
			kind:  b.load_kind(node)
			place: b.lower_identifier(node)!
			loc:   node.loc
		}), ''
	}
	if node.typ == .jsx_member_expression {
		return b.lower_jsx_member(node)!, ''
	}
	return b.lower_value_to_temporary(primitive_value(primitive_string(jsx_namespaced_name(node)),
		node.loc)), ''
}

fn (mut b HIRBuilder) lower_jsx_member(node &Node) !&Place {
	object := unsafe { node.get(.object) }
	object_place := if object.typ == .jsx_member_expression {
		b.lower_jsx_member(object)!
	} else {
		if object.typ != .jsx_identifier {
			return invariant_error("TypeScript refinement fail: expected 'JsxIdentifier', got `${object.typ.name()}`",
				'', object.loc)
		}
		kind := b.load_kind(object)
		b.lower_value_to_temporary(&InstructionValue{
			kind:  kind
			place: b.lower_identifier(object)!
			loc:   node.loc
		})
	}
	return b.lower_value_to_temporary(&InstructionValue{
		kind:          .property_load
		object:        object_place
		property_name: property_string(unsafe { node.get(.property).name })
		loc:           node.loc
	})
}

// ---------------------------------------------------------------------------- functions and names

fn (mut b HIRBuilder) lower_function_to_value(expr &Node) !&InstructionValue {
	func := b.lower_nested_function(expr)!
	return &InstructionValue{
		kind:          .function_expression
		name:          func.id
		function_type: match expr.typ {
			.arrow_function_expression { FunctionNodeType.arrow_function_expression }
			.function_expression { FunctionNodeType.function_expression }
			else { FunctionNodeType.function_declaration }
		}
		loc:           expr.loc
		lowered_func:  func
	}
}

// lower_nested_function is lowerFunction.
fn (mut b HIRBuilder) lower_nested_function(expr &Node) !&HIRFunction {
	mut captured := b.context.clone()
	for id, loc in gather_captured_context(expr, b.env.parent_function.scope) {
		captured[id] = loc
	}
	return lower_function_to_hir(expr, mut b.env, b.bindings, captured)
}

struct CaptureFinder {
	scopes []voidptr // the scopes between the function and the component, with the component's
mut:
	captured map[voidptr]SourceLocation
}

// gather_captured_context has the variables of the component (or of the functions between) that a
// nested function uses, with the place of their first use.
fn gather_captured_context(func &Node, component &Scope) map[voidptr]SourceLocation {
	mut scopes := []voidptr{}
	mut scope := unsafe { func.scope.parent() }
	for !isnil(scope) {
		scopes << voidptr(scope)
		if voidptr(scope) == voidptr(component) {
			break
		}
		scope = unsafe { scope.parent() }
	}
	mut f := CaptureFinder{
		scopes: scopes
	}
	f.find(func)
	return f.captured
}

fn (mut f CaptureFinder) find(node &Node) {
	for p in node.props {
		if p.is_list {
			for item in p.list {
				if !isnil(item) {
					f.visit(item)
				}
			}
		} else if !isnil(p.node) {
			f.visit(p.node)
		}
	}
}

fn (mut f CaptureFinder) visit(node &Node) {
	match node.typ {
		.ts_type_annotation, .ts_type_alias_declaration {
			return
		}
		.assignment_expression {
			left := unsafe { node.get(.left) }
			if left.typ == .identifier {
				f.dependency(left, left.loc)
			}
		}
		.jsx_element {
			opening := unsafe { node.get(.opening_element) }
			mut name := unsafe { opening.get(.name) }
			for name.typ == .jsx_member_expression {
				name = unsafe { name.get(.object) }
			}
			if name.typ == .jsx_identifier {
				f.dependency(name, opening.loc)
			}
		}
		.identifier {
			if node.is_referenced_identifier() {
				f.dependency(node, node.loc)
				return
			}
		}
		else {}
	}
	f.find(node)
}

fn (mut f CaptureFinder) dependency(identifier &Node, loc SourceLocation) {
	binding := unsafe { identifier.scope_of().get_binding(identifier.name) }
	if isnil(binding) || voidptr(binding.scope) !in f.scopes
		|| voidptr(binding.identifier) in f.captured {
		return
	}
	f.captured[voidptr(binding.identifier)] = loc
}

fn (mut b HIRBuilder) lower_identifier(expr &Node) !&Place {
	binding := b.resolve_identifier(expr)!
	if !isnil(binding.identifier) {
		return &Place{
			identifier: binding.identifier
			loc:        expr.loc
		}
	}
	if binding.non_local.kind == .global && binding.non_local.name == 'eval' {
		b.record(.unsupported_syntax, "The 'eval' function is not supported", 'Eval is an anti-pattern in JavaScript, and the code executed cannot be evaluated by React Compiler',
			expr.loc)!
	}
	return b.lower_value_to_temporary(&InstructionValue{
		kind:    .load_global
		binding: binding.non_local
		loc:     expr.loc
	})
}

fn lower_type(node &Node, mut env Environment) &Type {
	return match node.typ {
		.ts_type_reference {
			if unsafe { node.get(.type_name).is_identifier('Array') } {
				object_type('BuiltInArray')
			} else {
				env.make_type()
			}
		}
		.ts_array_type {
			object_type('BuiltInArray')
		}
		.ts_boolean_keyword, .ts_null_keyword, .ts_number_keyword, .ts_string_keyword,
		.ts_symbol_keyword, .ts_undefined_keyword, .ts_void_keyword {
			primitive_type()
		}
		else {
			env.make_type()
		}
	}
}
