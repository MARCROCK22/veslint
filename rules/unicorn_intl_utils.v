module rules

import estree
import tsgo { TypeResponse }

// What the rules of eslint-plugin-unicorn 81.0.2 about Intl, Temporal and binary data share.

// UnintlPrimitive is a statically known primitive, or one nothing is known of (the symbol `unknown` of
// the rules). The default is `undefined`.
struct UnintlPrimitive {
	unknown bool
	value   JsAny = JsAny{
		kind: .undefined_
	}
}

const unintl_unknown = UnintlPrimitive{
	unknown: true
}

// is_undefined: `value === undefined`.
fn (p UnintlPrimitive) is_undefined() bool {
	return !p.unknown && p.value.kind == .undefined_
}

// unintl_primitive is the static value of a node when it is a primitive, `undefined` for no node.
fn (mut c Checker) unintl_primitive(root C.vt_node, t &estree.EsTree, node int) UnintlPrimitive {
	if node < 0 {
		return UnintlPrimitive{}
	}
	result := c.unb_static_value_for_control_flow(root, t, node) or { return unintl_unknown }
	return if stv_is_object(result.value) {
		unintl_unknown
	} else {
		UnintlPrimitive{
			value: result.value
		}
	}
}

// unintl_traced_node is the ESTree node of a reference of the ReferenceTracker: the call or the member
// itself, not the ChainExpression around it, which has the same range.
fn (mut c Checker) unintl_traced_node(t &estree.EsTree, traced EsTraced) ?int {
	node := c.un_reference_node(t, traced.node)?
	if t.typ(node) == .chain_expression {
		return t.node(node, .expression)
	}
	return node
}

// ---- Temporal

// unintl_is_temporal_member ports isTemporalType of the rules: `Temporal.<name>`.
fn unintl_is_temporal_member(t &estree.EsTree, node int, name string) bool {
	return un_is_member(t, node, objects: ['Temporal'], properties: [name], optional: false)
}

// unintl_is_temporal_type: the symbol of the type is one of those types of the namespace Temporal
// (`isTargetType` of the checkers of Temporal).
fn (mut c Checker) unintl_is_temporal_type(typ TypeResponse, types []string) !bool {
	if typ.symbol == 0 {
		return false
	}
	symbol := c.symbol_of(typ)!
	if symbol.is_null() || symbol.name !in types {
		return false
	}
	name := c.client.fully_qualified_name(c.snapshot, c.project, symbol.id)!
	return types.any(name == 'Temporal.${it}' || name.ends_with('.Temporal.${it}'))
}

// ---- shared/buffer-reference.js

const unintl_buffer_factories = ['from', 'of', 'alloc', 'allocUnsafe', 'allocUnsafeSlow', 'concat',
	'copyBytesFrom']

const unintl_array_buffer_types = ['ArrayBuffer', 'SharedArrayBuffer', 'DataView']

const unintl_non_buffer_expression_types = [estree.NodeType.array_expression,
	.arrow_function_expression, .binary_expression, .class_expression, .function_expression, .literal,
	.new_expression, .object_expression, .template_literal, .unary_expression, .update_expression]

const unintl_buffer_imports = {
	'buffer':      ['Buffer']
	'node:buffer': ['Buffer']
}

// unintl_constructor_names is constructorNames.
fn unintl_constructor_names() []string {
	mut constructors := ['Array']
	constructors << unintl_array_buffer_types
	constructors << upsp_typed_array_types
	return constructors
}

// unintl_ctx is the UnCtx a hook of a type checker needs for isBufferReference.
fn (mut c Checker) unintl_ctx(t &estree.EsTree, ctx &UnbTypeContext) UnCtx {
	return c.un_ctx(ctx.root, t, c.un_tokens(t), ctx.abs_path)
}

// unintl_is_constructor_reference ports isConstructorReference.
fn (mut c Checker) unintl_is_constructor_reference(t &estree.EsTree, node int, mut ctx UnCtx) bool {
	if c.upsp_is_buffer_reference(mut ctx, node) {
		return true
	}
	constructors := unintl_constructor_names()
	if unternary_name(t, node) in constructors {
		return true
	}
	if !un_is_member(t, node, properties: constructors, computed: false, optional: false) {
		return false
	}
	object := unternary_node(t, node, .object)
	return unternary_name(t, object) in upsp_global_object_names
		&& c.unb_is_global_identifier(ctx.root, t, object)
}

// unintl_is_buffer_expression ports isBufferExpression: `Buffer.from(…)` and the other factories,
// `new Buffer(…)` or `Buffer(…)`.
fn (mut c Checker) unintl_is_buffer_expression(t &estree.EsTree, node int, mut ctx UnCtx) bool {
	callee := unternary_node(t, node, .callee)
	if un_is_method_call(t, node,
		methods:         unintl_buffer_factories
		computed:        false
		optional_call:   false
		optional_member: false
	) && c.upsp_is_buffer_reference(mut ctx, unternary_node(t, callee, .object)) {
		return true
	}
	return (un_is_new(t, node) || un_is_call(t, node, optional: false))
		&& c.upsp_is_buffer_reference(mut ctx, callee)
}

// unintl_buffer_hook is the isTargetNode of bufferTypeCheckerOptions.
fn unintl_buffer_hook(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if t.typ(node) !in [.call_expression, .new_expression] {
		return false
	}
	mut file := c.unintl_ctx(t, ctx)
	return c.unintl_is_buffer_expression(t, node, mut file)
}

// unintl_non_buffer_hook is the isNonTargetNode of bufferTypeCheckerOptions.
fn unintl_non_buffer_hook(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	if t.typ(node) in unintl_non_buffer_expression_types {
		return true
	}
	mut file := c.unintl_ctx(t, ctx)
	if c.unintl_is_constructor_reference(t, node, mut file) {
		return true
	}
	mut factories := ['Array']
	factories << upsp_typed_array_types
	return un_is_call(t, node, names: ['Array'])
		|| un_is_method_call(t, node, objects: factories, methods: ['from', 'of'])
		|| un_is_method_call(t, node, objects: ['Uint8Array'], methods: ['fromHex', 'fromBase64'])
}

// unintl_non_buffer_input_hook is the isNonTargetNode of the inputs of `Buffer.from()`: a `+` can be a
// string.
fn unintl_non_buffer_input_hook(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return !(t.typ(node) == .binary_expression && unternary_operator(t, node) == '+')
		&& unintl_non_buffer_hook(mut c, t, node, mut ctx)
}

// unintl_buffer_options is bufferTypeCheckerOptions.
fn unintl_buffer_options() UnbTypeOptions {
	mut non_targets := ['Array', 'ReadonlyArray']
	non_targets << unintl_array_buffer_types
	non_targets << upsp_typed_array_types
	return UnbTypeOptions{
		family:                        .builtin
		check_class_heritage:          false
		target_type_names:             ['Buffer']
		target_type_imports:           unintl_buffer_imports
		target_type_namespace_imports: unintl_buffer_imports
		non_target_type_names:         non_targets
		target_node_hook:              unintl_buffer_hook
		non_target_node_hook:          unintl_non_buffer_hook
	}
}

// ---- shared/buffer-decoding.js

// unintl_buffer_decoding_problem ports getBufferDecodingProblem: a call of a decoder Buffer inherits
// from Uint8Array through `Buffer` (one problem or none).
fn (mut c Checker) unintl_buffer_decoding_problem(mut ctx UnCtx, node int, method string, message_id string) ![]Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:         [method]
		computed:        false
		optional_call:   false
		optional_member: false
		allow_spread:    true
	) {
		return []
	}
	callee := unternary_node(t, node, .callee)
	object := unternary_node(t, callee, .object)
	if !c.upsp_is_buffer_reference(mut ctx, object) {
		return []
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, callee)
		message_id: message_id
		data:       {
			'method': method
		}
	}
	range := unb_node_range(t, object)
	// getCommentSafeProblem
	if c.unb_would_remove_comments(ctx.tokens, range, [], false) {
		return [finding]
	}
	has_fix, fix := c.merge_fixes([
		fix_replace_range(range.start, range.end, 'Uint8Array'),
	])!
	return [Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}]
}
