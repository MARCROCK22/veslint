module react_compiler

// Port of InferTypes.ts: unification gives every identifier a Type.

@[heap]
struct Unifier {
mut:
	env           &Environment
	substitutions map[int]&Type
	depth         int
}

fn infer_types(mut func HIRFunction) ! {
	mut u := &Unifier{
		env: func.env
	}
	u.generate(func)!
	u.apply(func)!
}

fn (mut u Unifier) resolve(identifier &Identifier) ! {
	mut id := unsafe { identifier }
	id.type_ = u.get(id.type_)!
}

fn (mut u Unifier) apply(func &HIRFunction) ! {
	for _, block in func.body.blocks {
		for phi in block.phis {
			u.resolve(phi.place.identifier)!
		}
		for instr in block.instructions {
			for operand in each_instruction_lvalue(instr) {
				u.resolve(operand.identifier)!
			}
			for place in each_instruction_operand(instr) {
				u.resolve(place.identifier)!
			}
			u.resolve(instr.lvalue.identifier)!
			if instr.value.kind in [.function_expression, .object_method] {
				u.apply(instr.value.lowered_func)!
			}
		}
	}
	u.resolve(func.returns.identifier)!
}

fn phi_type(operands []&Type) &Type {
	return &Type{
		kind:     .phi
		operands: operands
	}
}

// generate unifies the types of a function as its instructions say: upstream's equations, in order.
fn (mut u Unifier) generate(func &HIRFunction) ! {
	if func.fn_type == .component {
		if func.params.len > 0 && func.params[0].kind == .place {
			u.unify(func.params[0].place.identifier.type_, object_type('BuiltInProps'))!
		}
		if func.params.len > 1 && func.params[1].kind == .place {
			u.unify(func.params[1].place.identifier.type_, object_type('BuiltInUseRefId'))!
		}
	}
	mut names := map[int]string{}
	mut return_types := []&Type{}
	for _, block in func.body.blocks {
		for phi in block.phis {
			u.unify(phi.place.identifier.type_,
				phi_type(phi.operands.values().map(it.identifier.type_)))!
		}
		for instr in block.instructions {
			u.generate_instruction(mut names, instr)!
		}
		if block.terminal.kind == .return_ {
			return_types << block.terminal.value.identifier.type_
		}
	}
	if return_types.len > 1 {
		u.unify(func.returns.identifier.type_, phi_type(return_types))!
	} else if return_types.len == 1 {
		u.unify(func.returns.identifier.type_, return_types[0])!
	}
}

const primitive_binary_operators = ['+', '-', '/', '%', '*', '**', '&', '|', '>>', '<<', '^', '>',
	'<', '>=', '<=', '|>']

fn property_type(object &Place, names map[int]string, property &PropertyName) &Type {
	return &Type{
		kind:          .property
		object_type:   object.identifier.type_
		object_name:   names[object.identifier.id] or { '' }
		property_name: property
	}
}

fn (mut u Unifier) generate_instruction(mut names map[int]string, instr &Instruction) ! {
	value := instr.value
	left := instr.lvalue.identifier.type_
	match value.kind {
		.template_literal, .jsx_text, .primitive, .unary_expression, .property_delete,
		.computed_delete, .next_property_of {
			u.unify(left, primitive_type())!
		}
		.load_local {
			if value.place.identifier.name.kind == .named {
				names[instr.lvalue.identifier.id] = value.place.identifier.name.value
			}
			u.unify(left, value.place.identifier.type_)!
		}
		.store_context {
			if value.lvalue.kind == .const_ {
				u.unify(value.lvalue.place.identifier.type_, value.value.identifier.type_)!
			}
		}
		.store_local {
			u.unify(left, value.value.identifier.type_)!
			u.unify(value.lvalue.place.identifier.type_, value.value.identifier.type_)!
		}
		.store_global, .type_cast_expression {
			u.unify(left, value.value.identifier.type_)!
		}
		.binary_expression {
			if value.operator in primitive_binary_operators {
				u.unify(value.left.identifier.type_, primitive_type())!
				u.unify(value.right.identifier.type_, primitive_type())!
			}
			u.unify(left, primitive_type())!
		}
		.postfix_update, .prefix_update {
			u.unify(value.value.identifier.type_, primitive_type())!
			u.unify(value.update_lvalue.identifier.type_, primitive_type())!
			u.unify(left, primitive_type())!
		}
		.load_global {
			global := u.env.get_global_declaration(value.binding, value.loc)!
			if !isnil(global) {
				u.unify(left, global)!
			}
		}
		.call_expression {
			return_type := u.env.make_type()
			name := names[value.callee.identifier.id] or { '' }
			shape_id := if u.env.config.enable_treat_set_identifiers_as_state_setters
				&& name.starts_with('set') {
				'BuiltInSetState'
			} else {
				''
			}
			u.unify(value.callee.identifier.type_, function_type(shape_id, return_type, false))!
			u.unify(left, return_type)!
		}
		.tagged_template_expression {
			return_type := u.env.make_type()
			u.unify(value.tag.identifier.type_, function_type('', return_type, false))!
			u.unify(left, return_type)!
		}
		.object_expression {
			for property in value.properties {
				if !property.is_spread && property.key.kind == .computed {
					u.unify(property.key.computed.identifier.type_, primitive_type())!
				}
			}
			u.unify(left, object_type('BuiltInObject'))!
		}
		.array_expression {
			u.unify(left, object_type('BuiltInArray'))!
		}
		.property_load {
			u.unify(left, property_type(value.object, names, &PropertyName{
				literal: value.property_name
			}))!
		}
		.computed_load {
			u.unify(left, property_type(value.object, names, &PropertyName{
				computed: value.property.identifier.type_
			}))!
		}
		.method_call {
			return_type := u.env.make_type()
			u.unify(value.property.identifier.type_, function_type('', return_type, false))!
			u.unify(left, return_type)!
		}
		.destructure {
			pattern := value.lvalue.pattern
			if pattern.kind == .array {
				for i, item in pattern.items {
					if item.kind == .place {
						// A tuple has the properties "0", "1"…
						u.unify(item.place.identifier.type_, property_type(value.value, names,
							&PropertyName{
								literal: property_string(i.str())
							}))!
					} else if item.kind == .spread {
						u.unify(item.place.identifier.type_, object_type('BuiltInArray'))!
					}
				}
				return
			}
			for property in pattern.properties {
				if !property.is_spread && property.key.kind in [.identifier, .string_] {
					u.unify(property.place.identifier.type_, property_type(value.value, names,
						&PropertyName{
							literal: property_string(property.key.name)
						}))!
				}
			}
		}
		.function_expression {
			u.generate(value.lowered_func)!
			u.unify(left, function_type('BuiltInFunction', value.lowered_func.returns.identifier.type_,
				false))!
		}
		.object_method {
			u.generate(value.lowered_func)!
			u.unify(left, object_method_type())!
		}
		.jsx_expression, .jsx_fragment {
			if u.env.config.enable_treat_ref_like_identifiers_as_refs
				&& value.kind == .jsx_expression {
				for prop in value.props {
					if !prop.is_spread && prop.name == 'ref' {
						u.unify(prop.place.identifier.type_, object_type('BuiltInUseRefId'))!
					}
				}
			}
			u.unify(left, object_type('BuiltInJsx'))!
		}
		.new_expression {
			return_type := u.env.make_type()
			u.unify(value.callee.identifier.type_, function_type('', return_type, true))!
			u.unify(left, return_type)!
		}
		.property_store {
			u.unify(u.env.make_type(), property_type(value.object, names, &PropertyName{
				literal: value.property_name
			}))!
		}
		else {}
	}
}

// max_type_depth stops the recursion where JavaScript would overflow its stack.
const max_type_depth = 4000

fn (mut u Unifier) enter() ! {
	u.depth++
	if u.depth > max_type_depth {
		return error('Maximum call stack size exceeded')
	}
}

fn (mut u Unifier) unify(a &Type, b &Type) ! {
	u.enter()!
	defer {
		u.depth--
	}
	if b.kind == .property {
		if u.env.config.enable_treat_ref_like_identifiers_as_refs && is_ref_like_name(b) {
			u.unify(b.object_type, object_type('BuiltInUseRefId'))!
			u.unify(a, object_type('BuiltInRefValue'))!
			return
		}
		object := u.get(b.object_type)!
		property := if isnil(b.property_name.computed) {
			u.env.get_property_type(object, b.property_name.literal)!
		} else {
			unsafe { u.env.get_fallthrough_property_type(object)! }
		}
		if !isnil(property) {
			u.unify(a, property)!
		}
		return
	}
	if type_equals(a, b) {
		return
	}
	if a.kind == .type_var {
		u.bind_variable(a, b)!
	} else if b.kind == .type_var {
		u.bind_variable(b, a)!
	} else if a.kind == .function && b.kind == .function && a.is_constructor == b.is_constructor {
		u.unify(a.return_, b.return_)!
	}
}

fn (mut u Unifier) bind_variable(v &Type, t &Type) ! {
	if t.kind == .poly {
		return
	}
	if known := u.substitutions[v.id] {
		u.unify(known, t)!
		return
	}
	if t.kind == .type_var {
		if known := u.substitutions[t.id] {
			u.unify(v, known)!
			return
		}
	}
	if t.kind == .phi {
		if t.operands.len == 0 {
			return invariant_error('there should be at least one operand', '', generated_source)
		}
		mut candidate := unsafe { &Type(nil) }
		for operand in t.operands {
			resolved := u.get(operand)!
			if isnil(candidate) {
				candidate = resolved
			} else if !type_equals(resolved, candidate) {
				candidate = unsafe { try_union_types(resolved, candidate) }
				if isnil(candidate) {
					break
				}
			}
		}
		if !isnil(candidate) {
			u.unify(v, candidate)!
			return
		}
	}
	if u.occurs_check(v, t)! {
		resolved := u.try_resolve_type(v, t)!
		if isnil(resolved) {
			return error('cycle detected')
		}
		u.substitutions[v.id] = resolved
		return
	}
	u.substitutions[v.id] = unsafe { t }
}

// try_resolve_type is the type without the variable in its phis, or nil.
fn (mut u Unifier) try_resolve_type(v &Type, t &Type) !&Type {
	u.enter()!
	defer {
		u.depth--
	}
	match t.kind {
		.phi {
			mut operands := []&Type{}
			for operand in t.operands {
				if operand.kind == .type_var && operand.id == v.id {
					continue
				}
				resolved := u.try_resolve_type(v, operand)!
				if isnil(resolved) {
					return resolved
				}
				operands << resolved
			}
			return phi_type(operands)
		}
		.type_var {
			substitution := u.get(t)!
			if voidptr(substitution) == voidptr(t) {
				return t
			}
			resolved := u.try_resolve_type(v, substitution)!
			if !isnil(resolved) {
				u.substitutions[t.id] = resolved
			}
			return resolved
		}
		.property {
			object := u.try_resolve_type(v, u.get(t.object_type)!)!
			if isnil(object) {
				return object
			}
			return &Type{
				kind:          .property
				object_name:   t.object_name
				object_type:   object
				property_name: t.property_name
			}
		}
		.function {
			return_type := u.try_resolve_type(v, u.get(t.return_)!)!
			if isnil(return_type) {
				return return_type
			}
			return function_type(t.shape_id, return_type, t.is_constructor)
		}
		else {
			return t
		}
	}
}

fn (mut u Unifier) occurs_check(v &Type, t &Type) !bool {
	u.enter()!
	defer {
		u.depth--
	}
	if type_equals(v, t) {
		return true
	}
	if t.kind == .type_var {
		if known := u.substitutions[t.id] {
			return u.occurs_check(v, known)!
		}
	}
	if t.kind == .phi {
		for operand in t.operands {
			if u.occurs_check(v, operand)! {
				return true
			}
		}
	}
	if t.kind == .function {
		return u.occurs_check(v, t.return_)!
	}
	return false
}

fn (mut u Unifier) get(t &Type) !&Type {
	u.enter()!
	defer {
		u.depth--
	}
	match t.kind {
		.type_var {
			if known := u.substitutions[t.id] {
				return u.get(known)!
			}
		}
		.phi {
			mut operands := []&Type{cap: t.operands.len}
			for operand in t.operands {
				operands << u.get(operand)!
			}
			return phi_type(operands)
		}
		.function {
			return function_type(t.shape_id, u.get(t.return_)!, t.is_constructor)
		}
		else {}
	}
	return t
}

// is_ref_like_name is /^(?:[a-zA-Z$_][a-zA-Z$_0-9]*)Ref$|^ref$/ for the object of `x.current`.
fn is_ref_like_name(t &Type) bool {
	if !isnil(t.property_name.computed) || !t.property_name.literal.is_str('current') {
		return false
	}
	name := t.object_name
	if name == 'ref' {
		return true
	}
	if name.len < 4 || !name.ends_with('Ref') || name[0].is_digit() {
		return false
	}
	for c in name {
		if !c.is_alnum() && c != `$` && c != `_` {
			return false
		}
	}
	return true
}

@[unsafe]
fn try_union_types(a &Type, b &Type) &Type {
	mut readonly := unsafe { a }
	mut other := unsafe { b }
	if !a.is_object('BuiltInMixedReadonly') {
		if !b.is_object('BuiltInMixedReadonly') {
			return unsafe { nil }
		}
		readonly, other = other, readonly
	}
	if other.kind == .primitive {
		return readonly
	}
	if other.is_object('BuiltInArray') {
		return other
	}
	return unsafe { nil }
}
