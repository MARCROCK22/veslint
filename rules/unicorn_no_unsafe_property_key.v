module rules

import estree
import math
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-unsafe-property-key` rule of eslint-plugin-unicorn 81.0.2, which has no
// options and no fix.

const ununspk_messages = {
	'no-unsafe-property-key': 'Do not use an unsafe value as a property key. Use an explicit string or symbol key instead.'
}

// The globals that are functions, objects or not finite numbers, besides the constructors
// (unfb_disallow_new and unfb_enforce_new, which has the errors).
const ununspk_globals = ['Atomics', 'decodeURI', 'decodeURIComponent', 'encodeURI', 'encodeURIComponent',
	'eval', 'globalThis', 'Infinity', 'Intl', 'isFinite', 'isNaN', 'JSON', 'Math', 'NaN', 'parseFloat',
	'parseInt', 'Reflect', 'WebAssembly']

fn ununspk_is_unsafe_global(name string) bool {
	return name in ununspk_globals || name in unfb_disallow_new || name in unfb_enforce_new
}

// ununspk_negated is `x` of `-x` when x is a literal, and any other node itself.
fn ununspk_negated(t &estree.EsTree, node int) int {
	if un_is_type(t, node, .unary_expression) && (t.string_of(node, .operator) or { '' }) == '-' {
		argument := t.node(node, .argument) or { return node }
		if t.typ(argument) == .literal {
			return argument
		}
	}
	return node
}

// ununspk_is_unsafe_number ports isUnsafeNumber: not finite, or an integer that is not a safe one.
fn ununspk_is_unsafe_number(value f64) bool {
	if math.is_nan(value) || math.is_inf(value, 0) {
		return true
	}
	return value == math.trunc(value) && math.abs(value) > 9007199254740991.0
}

// ununspk_is_unsafe_literal is isBigIntLiteral(node) || isUnsafeNumberLiteral(node).
fn ununspk_is_unsafe_literal(t &estree.EsTree, node int) bool {
	literal := ununspk_negated(t, node)
	if !un_is_type(t, literal, .literal) {
		return false
	}
	if unb_is_bigint_literal(t, literal) {
		return true
	}
	value := t.get(literal, .value)
	return value is f64 && ununspk_is_unsafe_number(value)
}

// ununspk_is_unsafe_node ports isUnsafePropertyKeyNode.
fn ununspk_is_unsafe_node(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.object_expression, .array_expression, .function_expression,
		.arrow_function_expression, .class_expression, .new_expression]
		|| ununspk_is_unsafe_literal(t, node)
}

fn ununspk_target_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return ununspk_is_unsafe_node(t, node)
}

// ununspk_is_unsafe_annotation ports isUnsafePropertyKeyTypeAnnotation.
fn ununspk_is_unsafe_annotation(t &estree.EsTree, node int) bool {
	return node >= 0 && (t.typ(node) in [.ts_big_int_keyword, .ts_object_keyword, .ts_array_type,
		.ts_tuple_type, .ts_function_type, .ts_constructor_type]
		|| (t.typ(node) == .ts_literal_type
			&& ununspk_is_unsafe_literal(t, t.node(node, .literal) or { -1 })))
}

// ununspk_static_kind ports getStaticType.
fn ununspk_static_kind(value JsAny, _t &estree.EsTree, _node int) UnbKind {
	is_unsafe := match value.kind {
		.undefined_, .null_, .boolean_, .string_, .symbol_, .hole_ { false }
		.number_ { ununspk_is_unsafe_number(value.number) }
		else { true }
	}
	return if is_unsafe { UnbKind.target } else { UnbKind.non_target }
}

fn ununspk_has_intrinsic_name(typ TypeResponse) bool {
	return typ.intrinsic_name != '' || typ.flags & unb_intrinsic_flags != 0
}

// ununspk_is_unsafe_type ports isUnsafePropertyKeyType.
fn ununspk_is_unsafe_type(mut c Checker, typ TypeResponse) !bool {
	// These are safe keys whose symbol is one of the default library.
	if unc_is_unique_symbol_type(typ) || unc_is_string_mapping_type(typ) {
		return false
	}
	if typ.flags & type_flag_number_literal != 0 {
		if value := updp_number_value(typ) {
			if ununspk_is_unsafe_number(value) {
				return true
			}
		}
	}
	if c.is_array(typ)! || c.is_tuple(typ)! {
		return true
	}
	if ununspk_has_intrinsic_name(typ) {
		return typ.flags & (type_flag_bigint | type_flag_non_primitive) != 0
	}
	return c.signatures_of(typ, signature_kind_call)!.len > 0
		|| c.signatures_of(typ, signature_kind_construct)!.len > 0
		|| c.unc_is_default_library_symbol(c.unb_type_symbol(typ)!)!
}

// ununspk_is_possibly_unsafe_type ports isPossiblyUnsafePropertyKeyType.
fn (mut c Checker) ununspk_is_possibly_unsafe_type(typ TypeResponse, depth int) !bool {
	if depth > 50 {
		return error('a type that is too deep')
	}
	constraint := c.base_constraint(typ)!
	if typ.flags & type_flag_type_parameter != 0 {
		return !constraint.is_null() && c.ununspk_is_possibly_unsafe_type(constraint, depth + 1)!
	}
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if c.ununspk_is_possibly_unsafe_type(member, depth + 1)! {
				return true
			}
		}
		return false
	}
	if typ.flags & type_flag_intersection != 0 {
		for member in c.members_of(typ)! {
			if !c.ununspk_is_possibly_unsafe_type(member, depth + 1)! {
				return false
			}
		}
		return true
	}
	if !constraint.is_null() && constraint.id != typ.id {
		return c.ununspk_is_possibly_unsafe_type(constraint, depth + 1)!
	}
	if unc_is_template_literal_type(typ) || unc_is_unique_symbol_type(typ) {
		return false
	}
	return ununspk_is_unsafe_type(mut c, typ)!
		|| (typ.flags & (type_flag_string_literal | type_flag_number_literal) == 0
			&& !ununspk_has_intrinsic_name(typ) && c.properties(typ)!.len > 0)
}

// ununspk_type_kind ports getTypeInformationPropertyKeyType.
fn (mut c Checker) ununspk_type_kind(mut ctx UnCtx, node int) UnbKind {
	typ := c.un_ts_type(ctx, node) or { return .unknown }
	if unc_is_unknown_type(typ) {
		return .unknown
	}
	is_unsafe := c.ununspk_is_possibly_unsafe_type(typ, 0) or { return .unknown }
	return if is_unsafe { UnbKind.target } else { UnbKind.non_target }
}

// ununspk_is_unsafe_global_property ports isUnsafeGlobalThisProperty: `globalThis.Math`.
fn (mut c Checker) ununspk_is_unsafe_global_property(mut ctx UnCtx, node int) bool {
	t := ctx.t
	object := t.node(node, .object) or { return false }
	if t.typ(node) != .member_expression || t.typ(object) != .identifier
		|| (t.string_of(object, .name) or { '' }) !in ['globalThis', 'self', 'window']
		|| !c.un_is_global_identifier(ctx, object) {
		return false
	}
	return ununspk_is_unsafe_global(c.un_property_name_in(t, node) or { return false })
}

// ununspk_is_enum_member ports isTypeScriptEnumMemberAccess.
fn (mut c Checker) ununspk_is_enum_member(ctx &UnCtx, node int) bool {
	v := c.un_find_variable(ctx, ctx.t.node(node, .object) or { return false })
	return v >= 0 && c.scope_tree(ctx.root).variables[v].defs.any(it.kind == .ts_enum_name)
}

// ununspk_is_unsafe_reference ports isUnsafePropertyKeyTypeReferenceWithScope: the type of a name,
// from the scope.
fn (mut c Checker) ununspk_is_unsafe_reference(ctx &UnCtx, type_name int, scope int, mut visited map[int]bool) bool {
	t := ctx.t
	name := unb_type_name(t, type_name) or { return false }
	if name in ['Array', 'ReadonlyArray'] {
		return true
	}
	tree := c.scope_tree(ctx.root)
	v := tree.find_variable(scope, name, -1)
	if v < 0 || visited[v] || tree.variables[v].defs.len == 0 {
		return false
	}
	definition := c.unb_definition(t, tree.variables[v].defs[0], scope)
	if definition.def.kind == .class_name {
		return true
	}
	if definition.def.kind != .type_definition || definition.node < 0 {
		return false
	}
	visited[v] = true
	definition_scope := if definition.name < 0 {
		scope
	} else {
		c.un_scope_of(ctx, definition.name)
	}
	node := definition.node
	is_unsafe := match t.typ(node) {
		.ts_type_alias_declaration {
			c.un_is_type_alias(t, node) && c.ununspk_is_unsafe_annotation_in(ctx, t.node(node, .type_annotation) or { -1 },
				definition_scope, mut visited)
		}
		.ts_interface_declaration {
			members := t.list(t.node(node, .body) or { -1 }, .body) or { []int{} }
			members.len > 0 || (t.list(node, .extends_) or { []int{} }).any(c.ununspk_is_unsafe_reference(ctx,
				t.node(it, .expression) or { -1 }, definition_scope, mut visited))
		}
		else {
			false
		}
	}
	visited.delete(v)
	return is_unsafe
}

// ununspk_is_unsafe_annotation_in ports isUnsafePropertyKeyTypeAnnotationWithScope.
fn (mut c Checker) ununspk_is_unsafe_annotation_in(ctx &UnCtx, node int, scope int, mut visited map[int]bool) bool {
	t := ctx.t
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.ununspk_is_unsafe_annotation_in(ctx, t.node(node, .type_annotation) or { -1 },
				scope, mut visited)
		}
		.ts_type_operator {
			return (t.string_of(node, .operator) or { '' }) == 'readonly'
				&& c.ununspk_is_unsafe_annotation_in(ctx, t.node(node, .type_annotation) or { -1 }, scope, mut visited)
		}
		.ts_type_literal {
			return (t.list(node, .members) or { []int{} }).len > 0
		}
		.ts_type_reference {
			return c.ununspk_is_unsafe_reference(ctx, t.node(node, .type_name) or { -1 }, scope, mut
				visited)
		}
		.ts_union_type {
			for member in t.list(node, .types) or { []int{} } {
				if c.ununspk_is_unsafe_annotation_in(ctx, member, scope, mut visited) {
					return true
				}
			}
			return false
		}
		.ts_intersection_type {
			for member in t.list(node, .types) or { []int{} } {
				if !c.ununspk_is_unsafe_annotation_in(ctx, member, scope, mut visited) {
					return false
				}
			}
			return true
		}
		else {
			return ununspk_is_unsafe_annotation(t, node)
		}
	}
}

// ununspk_identifier_kind ports getIdentifierStaticPropertyKeyType.
fn (mut c Checker) ununspk_identifier_kind(mut ctx UnCtx, node int, mut visited map[int]bool) UnbKind {
	t := ctx.t
	if ununspk_is_unsafe_global(t.string_of(node, .name) or { '' })
		&& c.un_is_global_identifier(ctx, node) {
		return .target
	}
	v := c.un_find_variable(ctx, node)
	defs := if v < 0 {
		[]ScopeDefinition{}
	} else {
		c.scope_tree(ctx.root).variables[v].defs.clone()
	}
	// getUnsafeDefinitionType
	if defs.len > 0 && defs[0].kind in [.function_name, .class_name, .ts_enum_name] {
		return .target
	}
	if defs.len == 1 && !visited[v] {
		if value := c.unb_definition_initializer_of(t, defs[0], 'const') {
			visited[v] = true
			kind := c.ununspk_kind(mut ctx, value, mut visited)
			visited.delete(v)
			if kind != .unknown {
				return kind
			}
		}
	}
	type_kind := c.ununspk_type_kind(mut ctx, node)
	if type_kind != .unknown || defs.len == 0 {
		return type_kind
	}
	name := c.es_index_of(t, defs[0].name) or { return .unknown }
	mut type_visited := map[int]bool{}
	return if c.ununspk_is_unsafe_annotation_in(ctx, t.node(name, .type_annotation) or { -1 }, c.un_scope_of(ctx,
		name), mut type_visited) {
		UnbKind.target
	} else {
		UnbKind.unknown
	}
}

// ununspk_expression_kind ports getExpressionStaticPropertyKeyType.
fn (mut c Checker) ununspk_expression_kind(mut ctx UnCtx, node int) UnbKind {
	t := ctx.t
	if ununspk_is_unsafe_node(t, node) || c.ununspk_is_unsafe_global_property(mut ctx, node)
		|| c.un_is_array(mut ctx, node) {
		return .target
	}
	if value := c.un_static_value_if_no_side_effects(mut ctx, node) {
		return ununspk_static_kind(value.value, t, node)
	}
	if t.typ(node) == .member_expression
		&& c.un_is_global_identifier(ctx, t.node(node, .object) or { -1 }) {
		value := c.un_static_value(t, node)
		if value.found {
			return ununspk_static_kind(value.value, t, node)
		}
	}
	return .unknown
}

// ununspk_kind ports getStaticPropertyKeyType.
fn (mut c Checker) ununspk_kind(mut ctx UnCtx, node int, mut visited map[int]bool) UnbKind {
	t := ctx.t
	match t.typ(node) {
		.template_literal {
			return .non_target
		}
		.identifier {
			return c.ununspk_identifier_kind(mut ctx, node, mut visited)
		}
		.member_expression {
			if c.ununspk_is_enum_member(ctx, node) {
				// The value of a member of an enum can be an unsafe number.
				return if c.ununspk_type_kind(mut ctx, node) == .target {
					UnbKind.target
				} else {
					UnbKind.non_target
				}
			}
			return c.ununspk_expression_kind(mut ctx, node)
		}
		.ts_as_expression, .ts_type_assertion, .ts_satisfies_expression {
			kind := c.ununspk_kind(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
			if kind != .unknown {
				return kind
			}
			mut type_visited := map[int]bool{}
			return if c.ununspk_is_unsafe_annotation_in(ctx, t.node(node, .type_annotation) or {
				-1
			}, c.un_scope_of(ctx, node), mut type_visited) {
				UnbKind.target
			} else {
				UnbKind.unknown
			}
		}
		.ts_non_null_expression {
			return c.ununspk_kind(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return .unknown }
			return c.ununspk_kind(mut ctx, expressions.last(), mut visited)
		}
		.conditional_expression {
			consequent := c.ununspk_kind(mut ctx, t.node(node, .consequent) or { return .unknown }, mut
				visited)
			alternate := c.ununspk_kind(mut ctx, t.node(node, .alternate) or { return .unknown }, mut
				visited)
			if consequent == .target || alternate == .target {
				return .target
			}
			return if consequent == .non_target && alternate == .non_target {
				UnbKind.non_target
			} else {
				UnbKind.unknown
			}
		}
		else {
			return c.ununspk_expression_kind(mut ctx, node)
		}
	}
}

// ununspk_is_unsafe_key is whether getPropertyKeyProblem gives a problem.
fn (mut c Checker) ununspk_is_unsafe_key(mut ctx UnCtx, node int) bool {
	mut visited := map[int]bool{}
	kind := c.ununspk_kind(mut ctx, node, mut visited)
	if kind in [.target, .non_target] {
		return kind == .target
	}
	return c.ununspk_type_kind(mut ctx, node) == .target
		|| c.unb_is_target(ctx.t, node, UnbTypeOptions{
			family:                 .builtin
			target_type_names:      ['Array', 'ReadonlyArray']
			target_node_hook:       ununspk_target_node
			target_annotation_hook: ununspk_is_unsafe_annotation
			target_type_hook:       ununspk_is_unsafe_type
			static_type_hook:       ununspk_static_kind
		}, mut ctx.types)
}

fn (mut c Checker) lint_unicorn_no_unsafe_property_key(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		is_computed := t.flag(node, .computed) or { false }
		mut key := -1
		match t.typ(node) {
			.member_expression {
				if is_computed {
					key = t.node(node, .property) or { -1 }
				}
			}
			.property, .method_definition, .property_definition, .accessor_property,
			.ts_abstract_method_definition, .ts_abstract_property_definition,
			.ts_abstract_accessor_property {
				key = t.node(node, .key) or { -1 }
				if !is_computed && !ununspk_is_unsafe_literal(t, key) {
					key = -1
				}
			}
			else {}
		}
		if key < 0 {
			continue
		}
		stats.checked++
		if c.ununspk_is_unsafe_key(mut ctx, key) {
			findings << Finding{
				stmt:       c.es_tree_position(t, key)
				message_id: 'no-unsafe-property-key'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
