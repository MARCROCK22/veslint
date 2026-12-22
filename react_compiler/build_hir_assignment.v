module react_compiler

// Port of BuildHIR.ts: the assignments and the patterns they destructure.

enum AssignmentTarget {
	local
	global // the place is nil
	failed // there is an error already; the place is nil
}

// lower_identifier_for_assignment is the place an assignment writes.
@[unsafe]
fn (mut b HIRBuilder) lower_identifier_for_assignment(loc SourceLocation, kind InstructionKind, path &Node) !(&Place, AssignmentTarget) {
	binding := b.resolve_identifier(path)!
	if isnil(binding.identifier) {
		if kind == .reassign {
			return unsafe { &Place(nil) }, AssignmentTarget.global
		}
		b.record(.invariant, '(BuildHIR::lowerAssignment) Could not find binding for declaration.',
			'', path.loc)!
		return unsafe { &Place(nil) }, AssignmentTarget.failed
	}
	if binding.binding_kind == .const_ && kind == .reassign {
		name := binding.identifier.name
		b.record(.syntax, 'Cannot reassign a `const` variable', if name.is_null() {
			''
		} else {
			'`${name.value}` is declared as const'
		}, path.loc)!
		return unsafe { &Place(nil) }, AssignmentTarget.failed
	}
	return &Place{
		identifier: binding.identifier
		loc:        loc
	}, AssignmentTarget.local
}

fn (mut b HIRBuilder) lower_assignment_expression(expr &Node) !&InstructionValue {
	left := unsafe { expr.get(.left) }
	if expr.operator == '=' {
		if !left.is(.l_val) {
			b.record(.todo, '(BuildHIR::lowerExpression) Unsupported syntax on the left side of an AssignmentExpression',
				'Expected an LVal, got: ${left.typ.name()}', left.loc)!
			return unsupported_value(expr, expr.loc)
		}
		right := b.lower_expression_to_temporary(unsafe { expr.get(.right) })!
		return b.lower_assignment(left.loc, .reassign, left, right, left.typ in [
			.array_pattern,
			.object_pattern,
		])
	}
	operator := expr.operator[..expr.operator.len - 1]
	if operator in ['&&', '||', '??'] {
		b.record_todo('(BuildHIR::lowerExpression) Handle ${expr.operator} operators in AssignmentExpression',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	if left.typ == .member_expression {
		member := b.lower_member(left, unsafe { nil })!
		previous := b.lower_value_to_temporary(member.value)
		right := b.lower_expression_to_temporary(unsafe { expr.get(.right) })!
		new_value := b.lower_value_to_temporary(&InstructionValue{
			kind:     .binary_expression
			operator: operator
			left:     previous.clone()
			right:    right
			loc:      left.loc
		})
		return member.store(new_value, left.loc)
	}
	if left.typ != .identifier {
		b.record_todo('(BuildHIR::lowerExpression) Expected Identifier or MemberExpression, got ${expr.typ.name()} lval in AssignmentExpression',
			expr.loc)!
		return unsupported_value(expr, expr.loc)
	}
	left_place := b.lower_expression_to_temporary(left)!
	right := b.lower_expression_to_temporary(unsafe { expr.get(.right) })!
	binary := b.lower_value_to_temporary(&InstructionValue{
		kind:     .binary_expression
		operator: operator
		left:     left_place
		right:    right
		loc:      expr.loc
	})
	binding := b.resolve_identifier(left)!
	if isnil(binding.identifier) {
		temporary := b.lower_value_to_temporary(&InstructionValue{
			kind:  .store_global
			text:  left.name
			value: binary.clone()
			loc:   expr.loc
		})
		return load_local_value(temporary, temporary.loc)
	}
	identifier := b.lower_identifier(left)!
	is_context := b.is_store_context(left)
	b.lower_value_to_temporary(&InstructionValue{
		kind:   if is_context { InstructionValueKind.store_context } else { .store_local }
		lvalue: &LValue{
			place: identifier.clone()
			kind:  .reassign
		}
		value:  binary.clone()
		loc:    expr.loc
	})
	return &InstructionValue{
		kind:  if is_context { InstructionValueKind.load_context } else { .load_local }
		place: identifier
		loc:   expr.loc
	}
}

struct AssignmentFollowup {
	place &Place
	path  &Node
}

// lower_assignment assigns a value to an identifier, a member or a pattern. `destructure` is
// upstream's assignmentKind 'Destructure', and not 'Assignment'.
fn (mut b HIRBuilder) lower_assignment(loc SourceLocation, kind InstructionKind, target &Node, value &Place, destructure bool) !&InstructionValue {
	match target.typ {
		.identifier {
			return b.assign_identifier(loc, kind, target, value)
		}
		.member_expression {
			return b.assign_member(loc, kind, target, value)
		}
		.array_pattern {
			return b.assign_array_pattern(loc, kind, target, value, destructure)
		}
		.object_pattern {
			return b.assign_object_pattern(loc, kind, target, value, destructure)
		}
		.assignment_pattern {
			return b.assign_with_default(kind, target, value, destructure)
		}
		else {
			b.record_todo('(BuildHIR::lowerAssignment) Handle ${target.typ.name()} assignments',
				target.loc)!
			return unsupported_value(target, loc)
		}
	}
}

fn (mut b HIRBuilder) assign_identifier(loc SourceLocation, kind InstructionKind, target &Node, value &Place) !&InstructionValue {
	place, found := unsafe { b.lower_identifier_for_assignment(loc, kind, target) }!
	if found == .failed {
		return unsupported_value(target, target.loc)
	}
	if found == .global {
		temporary := b.lower_value_to_temporary(&InstructionValue{
			kind:  .store_global
			text:  target.name
			value: value
			loc:   loc
		})
		return load_local_value(temporary, temporary.loc)
	}
	mut temporary := unsafe { &Place(nil) }
	if b.is_context_identifier(target) {
		if kind == .const_ && !b.env.is_hoisted_identifier(target) {
			b.record(.syntax, 'Expected `const` declaration not to be reassigned', '', target.loc)!
		}
		if kind !in [.const_, .reassign, .let_, .function] {
			b.record(.syntax, 'Unexpected context variable kind', '', target.loc)!
			temporary = b.lower_value_to_temporary(unsupported_value(target, target.loc))
		} else {
			temporary = b.lower_value_to_temporary(&InstructionValue{
				kind:   .store_context
				lvalue: &LValue{
					place: place.clone()
					kind:  kind
				}
				value:  value
				loc:    loc
			})
		}
	} else {
		temporary = b.lower_value_to_temporary(&InstructionValue{
			kind:            .store_local
			lvalue:          &LValue{
				place: place.clone()
				kind:  kind
			}
			value:           value
			type_annotation: unsafe { type_annotation_of(target) }
			loc:             loc
		})
	}
	return load_local_value(temporary, temporary.loc)
}

fn (mut b HIRBuilder) assign_member(loc SourceLocation, kind InstructionKind, target &Node, value &Place) !&InstructionValue {
	if kind != .reassign {
		return invariant_error('MemberExpression may only appear in an assignment expression',
			'', target.loc)
	}
	property := unsafe { target.get(.property) }
	object := b.lower_expression_to_temporary(unsafe { target.get(.object) })!
	mut temporary := unsafe { &Place(nil) }
	if target.computed && property.typ != .numeric_literal {
		temporary = b.lower_value_to_temporary(&InstructionValue{
			kind:     .computed_store
			object:   object
			property: b.lower_expression_to_temporary(property)!
			value:    value
			loc:      loc
		})
	} else if property.typ in [.identifier, .numeric_literal] {
		temporary = b.lower_value_to_temporary(&InstructionValue{
			kind:          .property_store
			object:        object
			property_name: if property.typ == .identifier {
				property_string(property.name)
			} else {
				property_number(property.num)
			}
			value:         value
			loc:           loc
		})
	} else {
		b.record_todo('(BuildHIR::lowerAssignment) Handle ${property.typ.name()} properties in MemberExpression',
			property.loc)!
		return unsupported_value(target, loc)
	}
	return load_local_value(temporary, temporary.loc)
}

// pattern_place gives the place of an identifier of a pattern, or nil when it has none (with an error).
fn (mut b HIRBuilder) pattern_place(loc SourceLocation, kind InstructionKind, identifier &Node) !&Place {
	place, found := unsafe { b.lower_identifier_for_assignment(loc, kind, identifier) }!
	if found == .global {
		b.record_todo('Expected reassignment of globals to enable forceTemporaries', loc)!
	}
	return place
}

// pattern_temporary makes the temporary of an item of a pattern that is assigned afterwards.
fn (mut b HIRBuilder) pattern_temporary(loc SourceLocation, path &Node, mut followups []AssignmentFollowup) !&Place {
	mut temp := b.build_temporary_place(loc)
	promote_temporary(mut temp.identifier)!
	followups << AssignmentFollowup{temp, path}
	return temp.clone()
}

fn (mut b HIRBuilder) finish_pattern(loc SourceLocation, kind InstructionKind, pattern &Pattern, value &Place, followups []AssignmentFollowup, destructure bool) !&InstructionValue {
	temporary := b.lower_value_to_temporary(&InstructionValue{
		kind:   .destructure
		lvalue: &LValue{
			kind:    kind
			pattern: pattern
		}
		value:  value
		loc:    loc
	})
	for f in followups {
		b.lower_assignment(f.path.loc, kind, f.path, f.place, destructure)!
	}
	return load_local_value(temporary, value.loc)
}

fn (mut b HIRBuilder) assign_array_pattern(loc SourceLocation, kind InstructionKind, target &Node, value &Place, destructure bool) !&InstructionValue {
	elements := target.list(.elements)
	mut items := []PlaceItem{}
	mut followups := []AssignmentFollowup{}
	mut force_temporaries := false
	if kind == .reassign {
		force_temporaries = elements.any(!it.is_type(.identifier))
		if !force_temporaries {
			for element in elements {
				if b.is_store_context(element) || isnil(b.resolve_identifier(element)!.identifier) {
					force_temporaries = true
					break
				}
			}
		}
	}
	for element in elements {
		if isnil(element) {
			items << PlaceItem{
				kind: .hole
			}
			continue
		}
		item_kind := if element.typ == .rest_element { ItemKind.spread } else { ItemKind.place }
		path := if item_kind == .spread { unsafe { element.get(.argument) } } else { element }
		mut place := unsafe { &Place(nil) }
		if path.typ == .identifier && !force_temporaries
			&& (!destructure || !b.is_store_context(path)) {
			place = b.pattern_place(element.loc, kind, path)!
			if isnil(place) {
				continue
			}
		} else {
			place = b.pattern_temporary(element.loc, path, mut followups)!
		}
		items << PlaceItem{
			kind:  item_kind
			place: place
		}
	}
	return b.finish_pattern(loc, kind, &Pattern{
		kind:  .array
		items: items
		loc:   target.loc
	}, value, followups, destructure)
}

fn (mut b HIRBuilder) assign_object_pattern(loc SourceLocation, kind InstructionKind, target &Node, value &Place, destructure bool) !&InstructionValue {
	nodes := target.list(.properties)
	mut properties := []ObjectProperty{}
	mut followups := []AssignmentFollowup{}
	mut force_temporaries := false
	if kind == .reassign {
		for property in nodes {
			if property.typ == .rest_element || (property.typ == .object_property
				&& (unsafe { property.get(.value).typ } != .identifier
					|| isnil(b.resolve_identifier(unsafe { property.get(.value) })!.identifier))) {
				force_temporaries = true
				break
			}
		}
	}
	for property in nodes {
		if property.typ == .rest_element {
			argument := unsafe { property.get(.argument) }
			if argument.typ != .identifier {
				b.record_todo('(BuildHIR::lowerAssignment) Handle ${argument.typ.name()} rest element in ObjectPattern',
					argument.loc)!
				continue
			}
			place := if force_temporaries || b.is_store_context(argument) {
				b.pattern_temporary(property.loc, argument, mut followups)!
			} else {
				b.pattern_place(property.loc, kind, argument)!
			}
			if !isnil(place) {
				properties << ObjectProperty{
					is_spread: true
					place:     place
				}
			}
			continue
		}
		if property.typ != .object_property {
			b.record_todo('(BuildHIR::lowerAssignment) Handle ${property.typ.name()} properties in ObjectPattern',
				property.loc)!
			continue
		}
		if property.computed {
			b.record_todo('(BuildHIR::lowerAssignment) Handle computed properties in ObjectPattern',
				property.loc)!
			continue
		}
		key, ok := b.lower_property_key(property)!
		if !ok {
			continue
		}
		element := unsafe { property.get(.value) }
		if !element.is(.l_val) {
			b.record_todo('(BuildHIR::lowerAssignment) Expected object property value to be an LVal, got: ${element.typ.name()}',
				element.loc)!
			continue
		}
		place := if element.typ == .identifier && !force_temporaries
			&& (!destructure || !b.is_store_context(element)) {
			b.pattern_place(element.loc, kind, element)!
		} else {
			b.pattern_temporary(element.loc, element, mut followups)!
		}
		if !isnil(place) {
			properties << ObjectProperty{
				key:   key
				place: place
			}
		}
	}
	return b.finish_pattern(loc, kind, &Pattern{
		kind:       .object
		properties: properties
		loc:        target.loc
	}, value, followups, destructure)
}

// assign_with_default is `target = default`: `value === undefined ? default : value` is assigned.
fn (mut b HIRBuilder) assign_with_default(kind InstructionKind, target &Node, value &Place, destructure bool) !&InstructionValue {
	loc := target.loc
	temp := b.build_temporary_place(loc)
	test_block := b.reserve(.value)
	continuation := b.reserve(b.current_block_kind())
	consequent := b.reserve(.value)
	mut saved := b.begin(consequent)
	default_value := b.lower_reorderable_expression(unsafe { target.get(.right) })!
	b.store_const(temp, default_value.clone(), loc)
	b.end(saved, goto_terminal(continuation.id, .break_, loc))
	alternate := b.reserve(.value)
	saved = b.begin(alternate)
	b.store_const(temp, value.clone(), loc)
	b.end(saved, goto_terminal(continuation.id, .break_, loc))
	b.terminate_with_continuation(&Terminal{
		kind:        .ternary
		test_block:  test_block.id
		fallthrough: continuation.id
		loc:         loc
	}, test_block)
	undefined := b.lower_value_to_temporary(undefined_value(loc))
	test := b.lower_value_to_temporary(&InstructionValue{
		kind:     .binary_expression
		left:     value.clone()
		operator: '==='
		right:    undefined.clone()
		loc:      loc
	})
	b.terminate_with_continuation(&Terminal{
		kind:        .branch
		test:        test.clone()
		consequent:  consequent.id
		alternate:   alternate.id
		fallthrough: continuation.id
		loc:         loc
	}, continuation)
	return b.lower_assignment(loc, kind, unsafe { target.get(.left) }, temp, destructure)
}
