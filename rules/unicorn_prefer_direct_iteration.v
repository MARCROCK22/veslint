module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-direct-iteration` rule of eslint-plugin-unicorn 81.0.2, with its fixes
// (it has no options). It reads the type of the collection when its syntax does not tell it.

const updi_messages = {
	'prefer-direct-iteration': 'Prefer direct iteration instead of `.{{method}}()`.'
}

// The constructors of the other builtin collections, but `Array`.
const updi_collections = ['Map', 'Set', 'FormData', 'URLSearchParams']
const updi_collection_constructors = ['Map', 'WeakMap', 'Set', 'WeakSet']
const updi_promise_methods = ['all', 'allSettled', 'any', 'race']

// updi_type_of_name ports getTypeFromTypeReferenceName: the builtin type of that name.
fn updi_type_of_name(name string) ?string {
	if name == 'Array' || name in updi_collections || name in un_typed_arrays {
		return name
	}
	return match name {
		'ReadonlyArray' { 'Array' }
		'ReadonlyMap' { 'Map' }
		'ReadonlySet' { 'Set' }
		else { none }
	}
}

// updi_default_iterator_methods are the methods that iterate as the collection itself does.
fn updi_default_iterator_methods(typ string) []string {
	return match typ {
		'Map', 'FormData', 'URLSearchParams' { ['entries'] }
		'Set' { ['values', 'keys'] }
		else { ['values'] }
	}
}

// updi_types_from_type ports getTypesFromType.
fn (mut c Checker) updi_types_from_type(typ TypeResponse) !([]string, bool) {
	if typ.intrinsic_name in ['any', 'unknown'] {
		return []string{}, false
	}
	if typ.flags & type_flag_union != 0 {
		mut types := []string{}
		for member in c.members_of(typ)! {
			member_types, known := c.updi_types_from_type(member)!
			if !known {
				return []string{}, false
			}
			types << member_types
		}
		return types, true
	}
	if c.is_array(typ)! || c.is_tuple(typ)! {
		return ['Array'], true
	}
	symbol := c.unb_type_symbol(typ)!
	if !c.unc_is_default_library_symbol(symbol)! {
		return []string{}, false
	}
	builtin := updi_type_of_name(symbol.name) or { return []string{}, false }
	return [builtin], true
}

fn (mut c Checker) updi_types_from_type_information(mut ctx UnCtx, node int) ?[]string {
	typ := c.un_ts_type(ctx, node)?
	types, known := c.updi_types_from_type(typ) or { return none }
	return if known { types } else { none }
}

// updi_types_from_annotation ports getTypesFromTypeAnnotation.
fn updi_types_from_annotation(t &estree.EsTree, node int) ?[]string {
	if node < 0 {
		return none
	}
	match t.typ(node) {
		.ts_type_annotation {
			return updi_types_from_annotation(t, t.node(node, .type_annotation)?)
		}
		.ts_array_type, .ts_tuple_type {
			return ['Array']
		}
		.ts_type_operator {
			if (t.string_of(node, .operator) or { '' }) != 'readonly' {
				return none
			}
			return updi_types_from_annotation(t, t.node(node, .type_annotation)?)
		}
		.ts_type_reference {
			type_name := t.node(node, .type_name)?
			if t.typ(type_name) != .identifier {
				return none
			}
			return [updi_type_of_name(t.string_of(type_name, .name)?)?]
		}
		.ts_union_type {
			mut types := []string{}
			for member in t.list(node, .types)? {
				types << updi_types_from_annotation(t, member)?
			}
			return types
		}
		else {
			return none
		}
	}
}

// updi_types_from_variable ports getTypesFromVariable.
fn (mut c Checker) updi_types_from_variable(mut ctx UnCtx, node int, mut visited []int) ?[]string {
	t := ctx.t
	v := c.un_find_variable(ctx, node)
	if v < 0 || v in visited {
		return none
	}
	def := c.un_only_definition(ctx, v)?
	visited << v
	if name := c.es_index_of(t, def.name) {
		if annotation := t.node(name, .type_annotation) {
			if types := updi_types_from_annotation(t, annotation) {
				return types
			}
		}
	}
	initializer := c.unb_definition_initializer_of(t, def, 'const')?
	return c.updi_types(mut ctx, initializer, mut visited)
}

// updi_types_from_syntax ports getTypesFromSyntax.
fn (mut c Checker) updi_types_from_syntax(mut ctx UnCtx, node int, mut visited []int) ?[]string {
	t := ctx.t
	if t.typ(node) == .array_expression || un_is_new(t, node, names: ['Array']) {
		return ['Array']
	}
	if un_is_new(t, node, names: un_typed_arrays) || un_is_new(t, node, names: updi_collections) {
		return [upsp_name(t, t.node(node, .callee)?)]
	}
	if un_is_call(t, node, names: ['Array']) || un_is_method_call(t, node,
		objects:         ['Array']
		methods:         ['from', 'of']
		optional_call:   false
		optional_member: false
	) {
		return ['Array']
	}
	if updi_is_typed_array_method_call(t, node, ['from', 'of']) {
		return [upsp_name(t, unarrays2_object(t, node))]
	}
	match t.typ(node) {
		.identifier {
			return c.updi_types_from_variable(mut ctx, node, mut visited)
		}
		.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion {
			if types := updi_types_from_annotation(t, t.node(node, .type_annotation)?) {
				return types
			}
			return c.updi_types(mut ctx, t.node(node, .expression)?, mut visited)
		}
		.ts_non_null_expression {
			return c.updi_types(mut ctx, t.node(node, .expression)?, mut visited)
		}
		else {
			return none
		}
	}
}

// updi_types ports getTypes: the builtin collections the value can be, none when it can be another
// thing.
fn (mut c Checker) updi_types(mut ctx UnCtx, node int, mut visited []int) ?[]string {
	if types := c.updi_types_from_syntax(mut ctx, node, mut visited) {
		return types
	}
	return c.updi_types_from_type_information(mut ctx, node)
}

fn updi_is_typed_array_method_call(t &estree.EsTree, node int, methods []string) bool {
	return un_is_method_call(t, node,
		objects:         un_typed_arrays
		methods:         methods
		optional_call:   false
		optional_member: false
	)
}

// updi_is_consuming_call ports isIterableConsumingCallExpression.
fn updi_is_consuming_call(t &estree.EsTree, node int, argument int) bool {
	arguments := upsp_arguments(t, node)
	if arguments.len == 0 || arguments[0] != argument {
		return false
	}
	return un_is_method_call(t, node,
		objects:           ['Array']
		methods:           ['from']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) || updi_is_typed_array_method_call(t, node, ['from']) || un_is_method_call(t, node,
		objects:           ['Object']
		methods:           ['fromEntries']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) || un_is_method_call(t, node,
		objects:          ['Promise']
		methods:          updi_promise_methods
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

// updi_is_consuming_context ports isIterableConsumingContext: the parent of the call iterates it.
fn updi_is_consuming_context(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	match t.typ(parent) {
		.for_of_statement {
			return (t.node(parent, .right) or { -1 }) == node
		}
		.yield_expression {
			return t.flag(parent, .delegate) or { false }
		}
		.spread_element {
			grandparent := t.nodes[parent].parent
			return grandparent >= 0
				&& t.typ(grandparent) in [.array_expression, .call_expression, .new_expression]
		}
		.new_expression {
			arguments := upsp_arguments(t, parent)
			return arguments.len == 1 && arguments[0] == node
				&& (un_is_new(t, parent, names: updi_collection_constructors, arguments_length: 1)
					|| un_is_new(t, parent, names: un_typed_arrays, arguments_length: 1))
		}
		.call_expression {
			return updi_is_consuming_call(t, parent, node)
		}
		else {
			return false
		}
	}
}

fn (mut c Checker) lint_unicorn_prefer_direct_iteration(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['entries', 'keys', 'values']
			arguments_length: 0
			optional_call:    false
			optional_member:  false
		) || !updi_is_consuming_context(t, node) {
			continue
		}
		stats.checked++
		property := unarrays2_property(t, node)
		method := upsp_name(t, property)
		mut visited := []int{}
		types := c.updi_types(mut ctx, unarrays2_object(t, node), mut visited) or { continue }
		if types.len == 0 || !types.all(method in updi_default_iterator_methods(it)) {
			continue
		}
		mut fixes := []Fix{}
		if tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len == 0 {
			fixes = c.un_remove_method_call(t, tokens, node)
		}
		findings << c.unarrays2_with_fixes(Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'prefer-direct-iteration'
			data:       {
				'method': method
			}
		}, fixes)
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
