module react_compiler

// Port of ValidateNoRefAccessInRender.ts: the value of a ref must not be read or written during the render,
// directly or by a function that is called. Every value has a type here: a ref, the value of a ref, an
// object or a function with one of them…

enum RefTypeKind {
	none_
	nullable
	guard     // ref_id
	ref       // ref_id
	ref_value // ref_id (may be no_id), loc
	structure // value, function
}

@[heap]
struct RefType {
	kind    RefTypeKind
	ref_id  int = no_id
	has_loc bool
	loc     SourceLocation
	value   &RefType = unsafe { nil }
	// The function of a structure, when has_function.
	has_function     bool
	reads_ref        bool
	returned         &RefType = unsafe { nil }
}

const no_ref_type = &RefType{}

const nullable_ref_type = &RefType{
	kind: .nullable
}

const ref_error_description = 'React refs are values that are not needed for rendering. Refs should only be accessed outside of render, such as in event handlers or effects. Accessing a ref value (the `current` property) during render can cause your component not to update as expected (https://react.dev/reference/react/useRef)'

struct RefEnvironment {
	env &Environment
mut:
	changed     bool
	types       map[int]&RefType
	temporaries map[int]int // the identifier a temporary was loaded from
	next_ref    int
}

fn (r &RefEnvironment) key(id int) int {
	return r.temporaries[id] or { id }
}

// type_of is env.get: nil when the place has no type.
fn (r &RefEnvironment) type_of(place &Place) &RefType {
	return r.types[r.key(place.identifier.id)] or { unsafe { &RefType(nil) } }
}

fn (r &RefEnvironment) has_kind(place &Place, kind RefTypeKind) bool {
	t := r.type_of(place)
	return !isnil(t) && t.kind == kind
}

// type_or is `env.get(place) ?? refTypeOfType(other)`.
fn (mut r RefEnvironment) type_or(place &Place, other &Place) &RefType {
	t := r.type_of(place)
	return if isnil(t) { r.ref_type_of_type(other) } else { t }
}

fn (r &RefEnvironment) type_or_none(place &Place) &RefType {
	t := r.type_of(place)
	return if isnil(t) { no_ref_type } else { t }
}

fn (mut r RefEnvironment) set(place &Place, value &RefType) {
	id := r.key(place.identifier.id)
	current := r.types[id] or { unsafe { &RefType(nil) } }
	widened := r.join(value, if isnil(current) { no_ref_type } else { current })
	if isnil(current) {
		if widened.kind != .none_ {
			r.changed = true
		}
	} else if !same_ref_type(current, widened) {
		r.changed = true
	}
	r.types[id] = widened
}

fn (mut r RefEnvironment) new_ref() &RefType {
	r.next_ref++
	return &RefType{
		kind:   .ref
		ref_id: r.next_ref
	}
}

fn (mut r RefEnvironment) ref_type_of_type(place &Place) &RefType {
	return if is_ref_value_type(place.identifier) {
		&RefType{
			kind: .ref_value
		}
	} else if is_use_ref_type(place.identifier) {
		r.new_ref()
	} else {
		no_ref_type
	}
}

fn same_ref_type(a &RefType, b &RefType) bool {
	if voidptr(a) == voidptr(b) {
		return true
	}
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.none_, .ref, .nullable {
			true
		}
		.guard {
			a.ref_id == b.ref_id
		}
		.ref_value {
			a.has_loc == b.has_loc && a.loc == b.loc
		}
		.structure {
			a.has_function == b.has_function
				&& (!a.has_function || (a.reads_ref == b.reads_ref && same_ref_type(a.returned, b.returned)))
				&& (voidptr(a.value) == voidptr(b.value) || (!isnil(a.value) && !isnil(b.value)
				&& same_ref_type(a.value, b.value)))
		}
	}
}

// join is joinRefAccessTypes of two types.
fn (mut r RefEnvironment) join(a &RefType, b &RefType) &RefType {
	if a.kind == .none_ {
		return b
	}
	if b.kind == .none_ {
		return a
	}
	if a.kind == .guard {
		if b.kind == .guard && a.ref_id == b.ref_id {
			return a
		}
		return if b.kind in [.nullable, .guard] { no_ref_type } else { b }
	}
	if b.kind == .guard {
		return if a.kind == .nullable { no_ref_type } else { b }
	}
	if a.kind == .nullable {
		return b
	}
	if b.kind == .nullable {
		return a
	}
	return r.join_refs(a, b)
}

fn (mut r RefEnvironment) join_refs(a &RefType, b &RefType) &RefType {
	if a.kind == .ref_value {
		if b.kind == .ref_value && a.ref_id == b.ref_id {
			return a
		}
		return &RefType{
			kind: .ref_value
		}
	}
	if b.kind == .ref_value {
		return b
	}
	if a.kind == .ref || b.kind == .ref {
		if a.kind == .ref && b.kind == .ref && a.ref_id == b.ref_id {
			return a
		}
		return r.new_ref()
	}
	func := if a.has_function { a } else { b }
	return &RefType{
		kind:         .structure
		has_function: func.has_function
		reads_ref:    if a.has_function && b.has_function {
			a.reads_ref || b.reads_ref
		} else {
			func.reads_ref
		}
		returned:     if a.has_function && b.has_function {
			r.join(a.returned, b.returned)
		} else {
			func.returned
		}
		value:        if isnil(a.value) {
			b.value
		} else if isnil(b.value) {
			a.value
		} else {
			r.join_refs(a.value, b.value)
		}
	}
}

fn validate_no_ref_access_in_render(func &HIRFunction) ! {
	mut r := RefEnvironment{
		env: func.env
	}
	r.collect_temporaries(func)
	mut errors := []&Diagnostic{}
	r.validate(func, mut errors)!
	mut env := func.env
	env.record_errors(errors)!
}

fn (mut r RefEnvironment) collect_temporaries(func &HIRFunction) {
	for _, block in func.body.blocks {
		for instr in block.instructions {
			value := instr.value
			match value.kind {
				.load_local {
					r.temporaries[instr.lvalue.identifier.id] = r.key(value.place.identifier.id)
				}
				.store_local {
					id := r.key(value.value.identifier.id)
					r.temporaries[instr.lvalue.identifier.id] = id
					r.temporaries[value.lvalue.place.identifier.id] = id
				}
				.property_load {
					if !is_use_ref_type(value.object.identifier) || !value.property_name.is_str('current') {
						r.temporaries[instr.lvalue.identifier.id] = r.key(value.object.identifier.id)
					}
				}
				else {}
			}
		}
	}
}

// SafeBlock: until `block`, a ref that was found empty can be written.
struct SafeBlock {
	block  int
	ref_id int
}

fn (mut r RefEnvironment) validate(func &HIRFunction, mut errors []&Diagnostic) !&RefType {
	for param in func.params {
		r.set(param.place, r.ref_type_of_type(param.place))
	}
	mut jsx_children := map[int]bool{}
	for _, block in func.body.blocks {
		for instr in block.instructions {
			if instr.value.kind in [.jsx_expression, .jsx_fragment] {
				for child in instr.value.children {
					jsx_children[child.identifier.id] = true
				}
			}
		}
	}
	mut returned := []&RefType{}
	for i := 0; (i == 0 || r.changed) && i < 10; i++ {
		r.changed = false
		returned = []
		mut safe_blocks := []SafeBlock{}
		for id, block in func.body.blocks {
			if safe_blocks.len > 0 {
				safe_blocks = safe_blocks.filter(it.block != id)
			}
			for phi in block.phis {
				mut t := unsafe { no_ref_type }
				for _, operand in phi.operands {
					t = r.join(t, r.type_or_none(operand))
				}
				r.set(phi.place, t)
			}
			for instr in block.instructions {
				r.validate_instruction(instr, jsx_children, mut safe_blocks, mut errors)!
				// A guard comes from the value of a ref: it can only be the test of an `if`.
				for operand in each_instruction_operand(instr) {
					r.check_guard(operand, mut errors)
				}
				lvalue := instr.lvalue
				if is_use_ref_type(lvalue.identifier) && !r.has_kind(lvalue, .ref) {
					r.set(lvalue, r.join(r.type_or_none(lvalue), r.new_ref()))
				}
				if is_ref_value_type(lvalue.identifier) && !r.has_kind(lvalue, .ref_value) {
					r.set(lvalue, r.join(r.type_or_none(lvalue), &RefType{
						kind:    .ref_value
						has_loc: true
						loc:     instr.loc
					}))
				}
			}
			terminal := block.terminal
			if terminal.kind == .if_ {
				test := r.type_of(terminal.test)
				if !isnil(test) && test.kind == .guard
					&& !safe_blocks.any(it.ref_id == test.ref_id) {
					safe_blocks << SafeBlock{terminal.fallthrough, test.ref_id}
				}
			}
			for operand in each_terminal_operand(terminal) {
				if terminal.kind != .return_ {
					r.check_value_access(operand, mut errors)
					if terminal.kind != .if_ {
						r.check_guard(operand, mut errors)
					}
				} else {
					// A function that has a ref can be returned; the value of a ref, not.
					r.check_direct_access(operand, mut errors)
					r.check_guard(operand, mut errors)
					t := r.type_of(operand)
					if !isnil(t) {
						returned << t
					}
				}
			}
		}
		if errors.len > 0 {
			return no_ref_type
		}
	}
	if r.changed {
		return invariant_error('Ref type environment did not converge', '', generated_source)
	}
	mut t := unsafe { no_ref_type }
	for other in returned {
		t = r.join(t, other)
	}
	return t
}

fn (mut r RefEnvironment) validate_instruction(instr &Instruction, jsx_children map[int]bool, mut safe_blocks []SafeBlock, mut errors []&Diagnostic) ! {
	lvalue := instr.lvalue
	value := instr.value
	match value.kind {
		.jsx_expression, .jsx_fragment {
			for operand in each_instruction_value_operand(value) {
				r.check_direct_access(operand, mut errors)
			}
		}
		.computed_load, .property_load {
			if value.kind == .computed_load {
				r.check_direct_access(value.property, mut errors)
			}
			object := r.type_of(value.object)
			mut t := unsafe { &RefType(nil) }
			if !isnil(object) && object.kind == .structure {
				t = object.value
			} else if !isnil(object) && object.kind == .ref {
				t = &RefType{
					kind:    .ref_value
					has_loc: true
					loc:     instr.loc
					ref_id:  object.ref_id
				}
			}
			r.set(lvalue, if isnil(t) { r.ref_type_of_type(lvalue) } else { t })
		}
		.type_cast_expression {
			r.set(lvalue, r.type_or(value.value, lvalue))
		}
		.load_context, .load_local {
			r.set(lvalue, r.type_or(value.place, lvalue))
		}
		.store_context, .store_local {
			r.set(value.lvalue.place, r.type_or(value.value, value.lvalue.place))
			r.set(lvalue, r.type_or(value.value, lvalue))
		}
		.destructure {
			object := r.type_of(value.value)
			t := if !isnil(object) && object.kind == .structure {
				object.value
			} else {
				unsafe { &RefType(nil) }
			}
			r.set(lvalue, if isnil(t) { r.ref_type_of_type(lvalue) } else { t })
			for place in each_pattern_operand(value.lvalue.pattern) {
				r.set(place, if isnil(t) { r.ref_type_of_type(place) } else { t })
			}
		}
		.object_method, .function_expression {
			mut inner := []&Diagnostic{}
			result := r.validate(value.lowered_func, mut inner)!
			r.set(lvalue, &RefType{
				kind:         .structure
				has_function: true
				reads_ref:    inner.len > 0
				returned:     if inner.len > 0 { no_ref_type } else { result }
			})
		}
		.method_call, .call_expression {
			r.validate_call(instr, jsx_children, mut errors)!
		}
		.object_expression, .array_expression {
			mut t := unsafe { no_ref_type }
			for operand in each_instruction_value_operand(value) {
				r.check_direct_access(operand, mut errors)
				t = r.join(t, r.type_or_none(operand))
			}
			r.set(lvalue, if t.kind in [.none_, .guard, .nullable] {
				no_ref_type
			} else {
				&RefType{
					kind:  .structure
					value: t
				}
			})
		}
		.property_delete, .property_store, .computed_delete, .computed_store {
			target := r.type_of(value.object)
			mut is_safe := false
			if value.kind == .property_store && !isnil(target) && target.kind == .ref {
				for i, entry in safe_blocks {
					if entry.ref_id == target.ref_id {
						safe_blocks.delete(i)
						is_safe = true
						break
					}
				}
			}
			if !is_safe {
				r.check_update(value.object, instr.loc, mut errors)
			}
			if value.kind in [.computed_delete, .computed_store] {
				r.check_value_access(value.property, mut errors)
			}
			if value.kind in [.computed_store, .property_store] {
				r.check_direct_access(value.value, mut errors)
				t := r.type_of(value.value)
				if !isnil(t) && t.kind == .structure {
					r.set(value.object, if isnil(target) { t } else { r.join(t, target) })
				}
			}
		}
		.start_memoize, .finish_memoize {}
		.load_global {
			if value.binding.name == 'undefined' {
				r.set(lvalue, nullable_ref_type)
			}
		}
		.primitive {
			if value.primitive.kind in [.undefined, .null] {
				r.set(lvalue, nullable_ref_type)
			}
		}
		.unary_expression {
			t := r.type_of(value.value)
			if value.operator == '!' && !isnil(t) && t.kind == .ref_value && t.ref_id != no_id {
				// The right test is `ref.current == null`, but the write after this one is fine.
				r.set(lvalue, &RefType{
					kind:   .guard
					ref_id: t.ref_id
				})
				errors << ref_error(value.value.loc, 'Cannot access ref value during render').with_hint('To initialize a ref only once, check that the ref is null with the pattern `if (ref.current == null) { ref.current = ... }`')
				return
			}
			r.check_value_access(value.value, mut errors)
		}
		.binary_expression {
			left := r.type_or_none(value.left)
			right := r.type_or_none(value.right)
			ref_id := if left.kind == .ref_value && left.ref_id != no_id {
				left.ref_id
			} else if right.kind == .ref_value {
				right.ref_id
			} else {
				no_id
			}
			if ref_id != no_id && (left.kind == .nullable || right.kind == .nullable) {
				r.set(lvalue, &RefType{
					kind:   .guard
					ref_id: ref_id
				})
			} else {
				r.check_value_access(value.left, mut errors)
				r.check_value_access(value.right, mut errors)
			}
		}
		else {
			for operand in each_instruction_value_operand(value) {
				r.check_value_access(operand, mut errors)
			}
		}
	}
}

fn (mut r RefEnvironment) validate_call(instr &Instruction, jsx_children map[int]bool, mut errors []&Diagnostic) ! {
	lvalue := instr.lvalue
	value := instr.value
	callee := if value.kind == .call_expression { value.callee } else { value.property }
	hook := get_hook_kind(r.env, callee.identifier)!
	mut returned := unsafe { no_ref_type }
	func := r.type_of(callee)
	if !isnil(func) && func.kind == .structure && func.has_function {
		returned = func.returned
		if func.reads_ref {
			errors << ref_error(callee.loc, 'This function accesses a ref value')
			r.set(lvalue, returned)
			return
		}
	}
	operands := each_instruction_value_operand(value)
	if is_use_ref_type(lvalue.identifier) || hook !in [.none_, .use_state, .use_reducer] {
		// A hook can have a ref, or a function that reads it; so can what merges refs.
		for operand in operands {
			r.check_direct_access(operand, mut errors)
		}
	} else if lvalue.identifier.id in jsx_children {
		// `<Foo>{renderHelper(ref)}</Foo>`: the function is like a component.
		for operand in operands {
			r.check_value_access(operand, mut errors)
		}
	} else if hook == .none_ && instr.has_effects {
		r.validate_effects(instr, mut errors)
	} else {
		for operand in operands {
			r.check_passed(operand, mut errors)
		}
	}
	r.set(lvalue, returned)
}

// validate_effects looks at what a function that is not a hook does with each place, once per place and
// kind of check.
fn (r &RefEnvironment) validate_effects(instr &Instruction, mut errors []&Diagnostic) {
	mut checked := map[int]int{} // by identifier: 1 passed, 2 direct
	for effect in instr.effects {
		mut place := unsafe { &Place(nil) }
		mut direct := false
		match effect.kind {
			.freeze {
				place = effect.value
				direct = true
			}
			.mutate, .mutate_transitive, .mutate_conditionally, .mutate_transitive_conditionally {
				place = effect.value
			}
			.render {
				place = effect.place
			}
			.capture, .alias, .maybe_alias, .assign, .create_from {
				place = effect.from
			}
			.immutable_capture {
				// Of a signature that freezes its operand, or of a frozen value given to an unknown
				// function.
				place = effect.from
				id := place.identifier.id
				direct = instr.effects.any(it.kind == .freeze && it.value.identifier.id == id)
			}
			.create, .create_function, .apply, .impure, .mutate_frozen, .mutate_global {
				continue
			}
		}
		bit := if direct { 2 } else { 1 }
		seen := checked[place.identifier.id]
		if seen & bit != 0 {
			continue
		}
		checked[place.identifier.id] = seen | bit
		if direct {
			r.check_direct_access(place, mut errors)
		} else {
			r.check_passed(place, mut errors)
		}
	}
}

fn ref_error(loc SourceLocation, message string) &Diagnostic {
	return new_diagnostic(
		category:    .refs
		reason:      'Cannot access refs during render'
		description: ref_error_description
	).with(loc, message)
}

// inner_type is `destructure(env.get(place))`: what the objects have inside.
fn (r &RefEnvironment) inner_type(place &Place) &RefType {
	mut t := r.type_or_none(place)
	for t.kind == .structure && !isnil(t.value) {
		t = t.value
	}
	return t
}

fn ref_loc(t &RefType, loc SourceLocation) SourceLocation {
	return if t.kind == .ref_value && t.has_loc { t.loc } else { loc }
}

fn (r &RefEnvironment) check_guard(operand &Place, mut errors []&Diagnostic) {
	if r.has_kind(operand, .guard) {
		errors << ref_error(operand.loc, 'Cannot access ref value during render')
	}
}

fn (r &RefEnvironment) check_value_access(operand &Place, mut errors []&Diagnostic) {
	t := r.inner_type(operand)
	if t.kind == .ref_value || (t.kind == .structure && t.reads_ref) {
		errors << ref_error(ref_loc(t, operand.loc), 'Cannot access ref value during render')
	}
}

fn (r &RefEnvironment) check_passed(operand &Place, mut errors []&Diagnostic) {
	t := r.inner_type(operand)
	if t.kind in [.ref, .ref_value] || (t.kind == .structure && t.reads_ref) {
		errors << ref_error(ref_loc(t, operand.loc), 'Passing a ref to a function may read its value during render')
	}
}

fn (r &RefEnvironment) check_update(operand &Place, loc SourceLocation, mut errors []&Diagnostic) {
	t := r.inner_type(operand)
	if t.kind in [.ref, .ref_value] {
		errors << ref_error(ref_loc(t, loc), 'Cannot update ref during render')
	}
}

fn (r &RefEnvironment) check_direct_access(operand &Place, mut errors []&Diagnostic) {
	t := r.inner_type(operand)
	if t.kind == .ref_value {
		errors << ref_error(ref_loc(t, operand.loc), 'Cannot access ref value during render')
	}
}
