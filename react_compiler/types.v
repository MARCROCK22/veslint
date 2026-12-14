module react_compiler

// Port of Types.ts: the types InferTypes gives to identifiers.

pub enum TypeKind {
	type_var // upstream's 'Type': an unknown
	primitive
	function
	object
	phi
	poly
	property
	object_method
}

// Type has the fields of every kind. Types are compared by structure (type_equals), except a Phi's
// operands and a Property's name, which upstream compares by identity.
@[heap]
pub struct Type {
pub mut:
	kind           TypeKind
	id             int    // type_var
	shape_id       string // function, object; '' is null
	return_        &Type = unsafe { nil } // function
	is_constructor bool    // function
	operands       []&Type // phi
	object_type    &Type = unsafe { nil } // property
	object_name    string // property
	property_name  &PropertyName = unsafe { nil } // property
}

// PropertyName is the name of a Property type: a literal (`computed` is nil) or the type of an
// expression.
@[heap]
pub struct PropertyName {
pub:
	literal  PropertyLiteral
	computed &Type = unsafe { nil }
}

pub fn primitive_type() &Type {
	return &Type{
		kind: .primitive
	}
}

pub fn poly_type() &Type {
	return &Type{
		kind: .poly
	}
}

pub fn object_method_type() &Type {
	return &Type{
		kind: .object_method
	}
}

pub fn object_type(shape_id string) &Type {
	return &Type{
		kind:     .object
		shape_id: shape_id
	}
}

pub fn function_type(shape_id string, return_type &Type, is_constructor bool) &Type {
	return &Type{
		kind:           .function
		shape_id:       shape_id
		return_:        return_type
		is_constructor: is_constructor
	}
}

// is_object: an Object type with that shape.
@[inline]
pub fn (t &Type) is_object(shape_id string) bool {
	return t.kind == .object && t.shape_id == shape_id
}

// is_function: a Function type with that shape.
@[inline]
pub fn (t &Type) is_function(shape_id string) bool {
	return t.kind == .function && t.shape_id == shape_id
}

// duplicate_type copies a type, with new ids for its unknowns.
pub fn (mut env Environment) duplicate_type(t &Type) &Type {
	return match t.kind {
		.function {
			function_type(t.shape_id, env.duplicate_type(t.return_), t.is_constructor)
		}
		.object {
			object_type(t.shape_id)
		}
		.object_method {
			object_method_type()
		}
		.phi {
			mut operands := []&Type{cap: t.operands.len}
			for operand in t.operands {
				operands << env.duplicate_type(operand)
			}
			&Type{
				kind:     .phi
				operands: operands
			}
		}
		.poly {
			poly_type()
		}
		.primitive {
			primitive_type()
		}
		.property {
			&Type{
				kind:          .property
				object_type:   env.duplicate_type(t.object_type)
				object_name:   t.object_name
				property_name: t.property_name
			}
		}
		.type_var {
			env.make_type()
		}
	}
}

// type_equals is typeEquals. Two Phi types are never equal: upstream's comparison ends in `false`.
pub fn type_equals(a &Type, b &Type) bool {
	if a.kind != b.kind {
		return false
	}
	return match a.kind {
		.type_var { a.id == b.id }
		.function { type_equals(a.return_, b.return_) }
		.object { a.shape_id == b.shape_id }
		.primitive, .poly, .object_method { true }
		.phi { false }
		.property {
			type_equals(a.object_type, b.object_type) && voidptr(a.property_name) == voidptr(b.property_name) && a.object_name == b.object_name
		}
	}
}
