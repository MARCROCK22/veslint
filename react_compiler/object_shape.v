module react_compiler

// Port of ObjectShape.ts: the shapes of objects and the signatures of functions that the types of the
// compiler know. The shapes themselves are in shapes_table.v, generated from the bundled compiler.

pub enum HookKind {
	none_ // null: not a hook
	use_context
	use_state
	use_action_state
	use_reducer
	use_ref
	use_effect
	use_layout_effect
	use_insertion_effect
	use_memo
	use_callback
	use_transition
	use_imperative_handle
	use_effect_event
	use_optimistic
	custom
}

pub fn (k HookKind) text() string {
	return match k {
		.none_ { 'null' }
		.use_context { 'useContext' }
		.use_state { 'useState' }
		.use_action_state { 'useActionState' }
		.use_reducer { 'useReducer' }
		.use_ref { 'useRef' }
		.use_effect { 'useEffect' }
		.use_layout_effect { 'useLayoutEffect' }
		.use_insertion_effect { 'useInsertionEffect' }
		.use_memo { 'useMemo' }
		.use_callback { 'useCallback' }
		.use_transition { 'useTransition' }
		.use_imperative_handle { 'useImperativeHandle' }
		.use_effect_event { 'useEffectEvent' }
		.use_optimistic { 'useOptimistic' }
		.custom { 'Custom' }
	}
}

// FunctionSignature is the call signature of a function. It is immutable and shared.
@[heap]
pub struct FunctionSignature {
pub:
	positional_params                    []Effect
	has_rest_param                       bool
	rest_param                           Effect
	return_type                          &Type
	return_value_kind                    ValueKind
	has_return_value_reason              bool
	return_value_reason                  ValueReason
	callee_effect                        Effect
	hook_kind                            HookKind
	no_alias                             bool
	mutable_only_if_operands_are_mutable bool
	impure                               bool
	known_incompatible                   string // '' is null
	canonical_name                       string
	aliasing                             &AliasingSignature = unsafe { nil }
	// keys are the properties in the order upstream's object has them: an Apply effect prints the
	// signature as JSON.
	keys string
}

// ObjectShape is what is known of an object: its properties, and its signature when it is a function.
@[heap]
pub struct ObjectShape {
pub mut:
	properties    map[string]&Type
	function_type &FunctionSignature = unsafe { nil }
}

// ShapeRegistry has the shapes by id and the names of the anonymous ones. The default shapes are
// shared by the functions of a file; the types of modules are added to a registry on top of them.
@[heap]
pub struct ShapeRegistry {
pub mut:
	base    &ShapeRegistry = unsafe { nil }
	shapes  map[string]&ObjectShape
	globals map[string]&Type
}

@[unsafe]
pub fn (r &ShapeRegistry) shape(id string) &ObjectShape {
	if s := r.shapes[id] {
		return s
	}
	if !isnil(r.base) {
		return r.base.shape(id)
	}
	return unsafe { nil }
}

@[unsafe]
fn (r &ShapeRegistry) global(name string) &Type {
	if t := r.globals[name] {
		return t
	}
	if !isnil(r.base) {
		return r.base.global(name)
	}
	return unsafe { nil }
}

// signature_json is `JSON.stringify(signature, null, 2)`, for a signature without `aliasing`.
fn signature_json(s &FunctionSignature) string {
	mut lines := []string{}
	for key in s.keys.split(',') {
		value := match key {
			'positionalParams' {
				if s.positional_params.len == 0 {
					'[]'
				} else {
					'[\n' +
						s.positional_params.map('    "${it.text()}"').join(',\n') + '\n  ]'
				}
			}
			'restParam' {
				if s.has_rest_param { '"${s.rest_param.text()}"' } else { 'null' }
			}
			'returnType' {
				type_json(s.return_type, '  ')
			}
			'returnValueKind' {
				'"${s.return_value_kind.text()}"'
			}
			'returnValueReason' {
				'"${s.return_value_reason.text()}"'
			}
			'calleeEffect' {
				'"${s.callee_effect.text()}"'
			}
			'hookKind' {
				if s.hook_kind == .none_ { 'null' } else { '"${s.hook_kind.text()}"' }
			}
			'noAlias' {
				s.no_alias.str()
			}
			'mutableOnlyIfOperandsAreMutable' {
				s.mutable_only_if_operands_are_mutable.str()
			}
			'impure' {
				s.impure.str()
			}
			'knownIncompatible' {
				if s.known_incompatible == '' { 'null' } else { json_string(s.known_incompatible) }
			}
			'canonicalName' {
				json_string(s.canonical_name)
			}
			else {
				'null' // aliasing
			}
		}
		lines << '  "${key}": ${value}'
	}
	return '{\n' + lines.join(',\n') + '\n}'
}

fn type_json(t &Type, indent string) string {
	mut lines := []string{}
	kind := match t.kind {
		.primitive { 'Primitive' }
		.function { 'Function' }
		.object { 'Object' }
		else { 'Poly' }
	}
	inner := indent + '  '
	lines << '${inner}"kind": "${kind}"'
	if t.kind == .function {
		lines << '${inner}"return": ${type_json(t.return_, inner)}'
	}
	if t.kind in [.function, .object] {
		lines << '${inner}"shapeId": ' + if t.shape_id == '' { 'null' } else { '"${t.shape_id}"' }
	}
	if t.kind == .function {
		lines << '${inner}"isConstructor": ${t.is_constructor}'
	}
	return '{\n' + lines.join(',\n') + '\n${indent}}'
}
