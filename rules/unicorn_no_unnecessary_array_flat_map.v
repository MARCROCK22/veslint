module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-unnecessary-array-flat-map` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion, for TypeScript: there `needsTypeReview` is true, so a
// `condition ? [value] : []` is never a `filter()` and the array wrapper has a suggestion, not a fix;
// and the types of JSDoc are not looked at.

const unuafm_messages = {
	'no-unnecessary-array-flat-map':                          'Prefer `.{{method}}(…)` over `.flatMap(…)` for this single-item array callback.'
	'no-unnecessary-array-flat-map/filter-map-suggestion':    'Replace `.flatMap(…)` with `.filter(…).map(…)`.'
	'no-unnecessary-array-flat-map/array-wrapper':            'Wrapping this value in an array is unnecessary.'
	'no-unnecessary-array-flat-map/array-wrapper-suggestion': 'Remove the array wrapper.'
}

fn (mut c Checker) lint_unicorn_no_unnecessary_array_flat_map(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.call_expression {
				stats.checked++
				if !unuafm_is_flat_map(t, node) {
					continue
				}
				callback := unarrays1_arguments(t, node)[0]
				element := unuafm_mapped_element(t, callback)
				if element < 0 || t.node(callback, .return_type) != none
					|| !c.unuafm_is_supported_call(mut ctx, node) {
					continue
				}
				findings << c.unuafm_problem(ctx, node, callback, element)!
			}
			.array_expression {
				stats.checked++
				if finding := c.unuafm_wrapper_problem(mut ctx, node) {
					findings << finding
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn unuafm_is_flat_map(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:          ['flatMap']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	)
}

// unuafm_is_filter ports isFilterCallExpression.
fn unuafm_is_filter(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:          ['filter']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	)
}

// unuafm_returned_element ports getReturnedArrayElement: the only element of the array, and the
// expression with the conditionals the array is a branch of; -1 for none.
fn unuafm_returned_element(t &estree.EsTree, node int) (int, int) {
	if !un_is_type(t, node, .array_expression) {
		return -1, -1
	}
	elements := t.list(node, .elements) or { return -1, -1 }
	if elements.len != 1 || elements[0] < 0 || t.typ(elements[0]) == .spread_element {
		return -1, -1
	}
	mut returned := node
	for {
		parent := t.nodes[returned].parent
		if !un_is_type(t, parent, .conditional_expression)
			|| t.node(parent, .test) or { -1 } == returned {
			break
		}
		returned = parent
	}
	return elements[0], returned
}

// unuafm_mapped_element ports getMethodReplacement: the element of the array that is all a callback
// with one plain parameter returns, -1 for another callback.
fn unuafm_mapped_element(t &estree.EsTree, callback int) int {
	// isSimpleSingleParameterArrowCallback
	if !un_is_type(t, callback, .arrow_function_expression) || unarrays1_flag(t, callback, .async)
		|| t.node(callback, .type_parameters) != none {
		return -1
	}
	params := t.list(callback, .params) or { return -1 }
	if params.len != 1 || t.typ(params[0]) != .identifier || unarrays1_flag(t, params[0], .optional) {
		return -1
	}
	element, _ := unuafm_returned_element(t, t.node(callback, .body) or { return -1 })
	return element
}

// unuafm_problem ports getProblem, with getProblemForFilterFlatMap.
fn (mut c Checker) unuafm_problem(ctx &UnCtx, call int, callback int, element int) !Finding {
	t := ctx.t
	property := unarrays1_property(t, call)
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'no-unnecessary-array-flat-map'
		data:       {
			'method': 'map'
		}
	}
	filter := unarrays1_object(t, call)
	array := t.node(callback, .body) or { return finding }
	if !unuafm_is_filter(t, filter) || unb_has_type_arguments(t, filter)
		|| unb_has_type_arguments(t, call)
		|| un_would_remove_comments(ctx.tokens, t.nodes[array].start, t.nodes[array].end, [
			UnRange{t.nodes[element].start, t.nodes[element].end},
		]) {
		return finding
	}
	has_fix, fix := c.merge_fixes([
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'map'),
		fix_replace_range(t.nodes[array].start, t.nodes[array].end, c.unc_concise_arrow_body_text(t,
			ctx.tokens, element)),
	])!
	return Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}
}

// unuafm_wrapper_problem ports getArrayWrapperProblem.
fn (mut c Checker) unuafm_wrapper_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	element, returned := unuafm_returned_element(t, node)
	if element < 0 {
		return none
	}
	mut callback := t.nodes[returned].parent
	if un_is_type(t, callback, .return_statement) {
		for callback >= 0 && !unb_is_function(t, callback) {
			callback = t.nodes[callback].parent
		}
	}
	if callback < 0 || !unb_is_function(t, callback) || unarrays1_flag(t, callback, .async)
		|| unarrays1_flag(t, callback, .generator) {
		return none
	}
	call := t.nodes[callback].parent
	if !un_is_type(t, call, .call_expression) || !unuafm_is_flat_map(t, call)
		|| unarrays1_arguments(t, call)[0] != callback || t.node(callback, .return_type) != none
		|| unuafm_mapped_element(t, callback) >= 0 || !c.unuafm_is_supported_call(mut ctx, call)
		|| !c.unb_is_target(t, element, unuafm_non_array_options(), mut ctx.types) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'no-unnecessary-array-flat-map/array-wrapper'
	}
	tokens := ctx.tokens
	start, end := c.un_parenthesized_range(t, tokens, element)
	if un_would_remove_comments(tokens, t.nodes[node].start, t.nodes[node].end, [UnRange{start, end}]) {
		return finding
	}
	mut replacement := if un_is_type(t, t.nodes[node].parent, .arrow_function_expression)
		&& !c.un_is_parenthesized(t, tokens, node) {
		c.unc_concise_arrow_body_text(t, tokens, element)
	} else {
		c.un_parenthesized_text(t, tokens, element)
	}
	if previous := tokens.before(t.nodes[node].start, false) {
		if c.token_text(previous) == 'return' && previous.end == t.nodes[node].start {
			replacement = ' ' + replacement
		}
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'no-unnecessary-array-flat-map/array-wrapper-suggestion'
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, replacement)
			},
		]
	}
}

// ---- isNonArrayValue

const unuafm_non_array_expressions = [estree.NodeType.literal, .object_expression,
	.function_expression, .arrow_function_expression, .class_expression, .template_literal,
	.unary_expression, .binary_expression, .update_expression]

const unuafm_primitive_annotations = [estree.NodeType.ts_big_int_keyword, .ts_boolean_keyword,
	.ts_null_keyword, .ts_number_keyword, .ts_string_keyword, .ts_symbol_keyword,
	.ts_undefined_keyword, .ts_literal_type]

const unuafm_primitive_types = ['bigint', 'boolean', 'false', 'number', 'string', 'symbol', 'true']

fn unuafm_target_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return t.typ(node) in unuafm_non_array_expressions
}

fn unuafm_target_annotation(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in unuafm_primitive_annotations
}

// unuafm_target_type is isTargetType; `true` and `false` have no intrinsicName in TypeScript 7.
fn unuafm_target_type(mut c Checker, typ TypeResponse) !bool {
	return typ.flags & (type_flag_string_literal | type_flag_number_literal | type_flag_bigint_literal | type_flag_boolean_literal) != 0
		|| typ.intrinsic_name in unuafm_primitive_types || unc_is_template_literal_type(typ)
		|| unc_is_unique_symbol_type(typ)
}

// unuafm_static_type is getStaticType: null, a primitive or a function is not an array.
fn unuafm_static_type(value JsAny, t &estree.EsTree, node int) UnbKind {
	return if value.kind in [.null_, .undefined_, .boolean_, .number_, .string_, .bigint_, .symbol_,
		.function_] {
		UnbKind.target
	} else {
		UnbKind.unknown
	}
}

fn unuafm_non_array_options() UnbTypeOptions {
	return UnbTypeOptions{
		family:                       .builtin
		check_class_heritage:         false
		allow_nullish_in_mixed_union: true
		target_node_hook:             unuafm_target_node
		target_annotation_hook:       unuafm_target_annotation
		target_type_hook:             unuafm_target_type
		static_type_hook:             unuafm_static_type
	}
}

// ---- the receiver

// unuafm_receiver_kind ports getReceiverType: the type at this place, after narrowing and the merge of
// declarations, or else what the syntax says.
fn (mut c Checker) unuafm_receiver_kind(mut ctx UnCtx, node int) UnbKind {
	options := UnbTypeOptions{
		...unb_indexed_collection_options()
		allow_nullish_in_mixed_union:    true
		treat_mixed_union_as_non_target: true
	}
	kind := c.unb_kind_of(ctx.t, node, UnbTypeOptions{
		...options
		use_type_information_only: true
	}, mut ctx.types)
	return if kind == .unknown { c.unb_kind_of(ctx.t, node, options, mut ctx.types) } else { kind }
}

// unuafm_is_supported_call ports isSupportedFlatMapCall, for a call of unuafm_is_flat_map.
fn (mut c Checker) unuafm_is_supported_call(mut ctx UnCtx, call int) bool {
	t := ctx.t
	receiver := unarrays1_object(t, call)
	kind := c.unuafm_receiver_kind(mut ctx, receiver)
	if kind == .non_target || c.unc_has_custom_method_signatures(t, call, mut ctx.types) {
		return false
	}
	// The `flatMap()` of an iterator needs an iterable: without the array it can throw.
	if kind != .target {
		mut visited := map[int]bool{}
		mut visited_sources := map[int]bool{}
		if c.unuafm_is_iterator_expression(mut ctx, receiver, mut visited)
			|| c.unuafm_has_possible_iterator_source(mut ctx, receiver, mut visited_sources)
			|| unuafm_ends_with_to_array(t, call) {
			return false
		}
	}
	return !(unuafm_is_filter(t, receiver)
		&& c.unuafm_receiver_kind(mut ctx, unarrays1_object(t, receiver)) == .non_target)
}

// unuafm_has_possible_iterator_source ports hasPossibleIteratorSource; `visited` starts empty.
fn (mut c Checker) unuafm_has_possible_iterator_source(mut ctx UnCtx, expression int, mut visited map[int]bool) bool {
	t := ctx.t
	node := un_unwrap_chain_and_ts_expression(t, expression)
	if node < 0 || node in visited {
		return false
	}
	// A computed call without arguments could be `[Symbol.iterator]()`, even when its key is unknown.
	computed_call := un_is_method_call(t, node, computed: true)
	if computed_call && unarrays1_arguments(t, node).len == 0 {
		return true
	}
	visited[node] = true
	if t.typ(node) in [.conditional_expression, .logical_expression] {
		keys := if t.typ(node) == .conditional_expression {
			[estree.Key.consequent, .alternate]
		} else {
			[estree.Key.left, .right]
		}
		for key in keys {
			branch := t.node(node, key) or { continue }
			mut fresh := map[int]bool{}
			if c.unuafm_is_iterator_expression(mut ctx, branch, mut fresh)
				|| c.unuafm_has_possible_iterator_source(mut ctx, branch, mut visited) {
				return true
			}
		}
		return false
	}
	mut computed_name := ''
	if computed_call {
		if result := c.un_static_value_for_control_flow(mut ctx, unarrays1_property(t, node)) {
			if result.value.kind == .string_ {
				computed_name = js_any_string_value(result.value) or { '' }
			}
		}
	}
	if unuafm_is_iterator_helper_method_call(t, node, computed_name) {
		object := unarrays1_object(t, node)
		mut fresh := map[int]bool{}
		return (computed_call && c.unuafm_is_iterator_expression(mut ctx, object, mut fresh))
			|| c.unuafm_has_possible_iterator_source(mut ctx, object, mut visited)
	}
	initializer := c.un_const_initializer(ctx.root, t, node) or { return false }
	return c.unuafm_has_possible_iterator_source(mut ctx, initializer, mut visited)
}

// unuafm_ends_with_to_array ports chainEndsWithIteratorToArray.
fn unuafm_ends_with_to_array(t &estree.EsTree, from int) bool {
	mut node := from
	for {
		expression := un_outermost_chain_and_ts_expression(t, node)
		member := t.nodes[expression].parent
		if !un_is_type(t, member, .member_expression)
			|| t.node(member, .object) or { -1 } != expression {
			return false
		}
		node = t.nodes[member].parent
		if node < 0 || t.node(node, .callee) or { -1 } != member {
			return false
		}
		if un_is_method_call(t, node, methods: ['toArray'], arguments_length: 0, computed: false) {
			return true
		}
		if !unuafm_is_iterator_helper_method_call(t, node, '') {
			return false
		}
	}
	return false
}

// ---- shared/iterator-helpers.js

const unuafm_iterator_types = ['ArrayIterator', 'Generator', 'IterableIterator', 'Iterator',
	'IteratorObject', 'MapIterator', 'RegExpStringIterator', 'SetIterator', 'StringIterator']

const unuafm_iterator_helpers = ['drop', 'filter', 'flatMap', 'map', 'take']

// unuafm_is_global_iterator ports isGlobalIteratorReference: `Iterator` or `globalThis.Iterator`.
fn (mut c Checker) unuafm_is_global_iterator(ctx &UnCtx, from int) bool {
	t := ctx.t
	node := unuita_unwrap(t, from)
	if un_is_type(t, node, .identifier) {
		return unarrays1_name(t, node) == 'Iterator'
			&& c.es_is_global_reference(ctx.root, t.ts_node(node) or { return false })
	}
	if !un_is_member(t, node, properties: ['Iterator'], optional: false, computed: false) {
		return false
	}
	object := unuita_unwrap(t, t.node(node, .object) or { return false })
	return unarrays1_name(t, object) == 'globalThis'
		&& c.es_is_global_reference(ctx.root, t.ts_node(object) or { return false })
}

// unuafm_is_iterator_helper_method_call ports isIteratorHelperMethodCall; `computed_name` is the name
// of a computed property, '' for none.
fn unuafm_is_iterator_helper_method_call(t &estree.EsTree, node int, computed_name string) bool {
	return un_is_method_call(t, node,
		methods:           unuafm_iterator_helpers
		minimum_arguments: 1
		computed:          false
	) || (computed_name in unuafm_iterator_helpers
		&& un_is_method_call(t, node, minimum_arguments: 1, computed: true))
}

// unuafm_immutable_value ports getImmutableValue: the function declaration, or the initializer of the
// plain `const` without a type annotation, an identifier refers to; -1 for none.
fn (mut c Checker) unuafm_immutable_value(ctx &UnCtx, node int) int {
	t := ctx.t
	if !un_is_type(t, node, .identifier) {
		return -1
	}
	v := c.unb_find_variable(ctx.root, t, node)
	tree := c.scope_tree(ctx.root)
	if v < 0 || tree.variables[v].defs.len != 1 || unb_has_write_after_initialization(tree, v) {
		return -1
	}
	def := tree.variables[v].defs[0]
	if def.kind == .function_name {
		function := c.es_index_of(t, def.node) or { return -1 }
		return if t.typ(function) == .function_declaration { function } else { -1 }
	}
	if def.kind == .variable {
		if name := c.es_index_of(t, def.name) {
			if t.node(name, .type_annotation) != none {
				return -1
			}
		}
	}
	return c.un_const_initializer(ctx.root, t, node) or { -1 }
}

// unuafm_is_generator_function ports isSynchronousGeneratorFunction.
fn (mut c Checker) unuafm_is_generator_function(ctx &UnCtx, from int, mut visited map[int]bool) bool {
	t := ctx.t
	mut node := from
	for node >= 0 {
		node = unuita_unwrap(t, node)
		if node < 0 || node in visited {
			return false
		}
		visited[node] = true
		if t.typ(node) in [.function_declaration, .function_expression] {
			return unarrays1_flag(t, node, .generator) && !unarrays1_flag(t, node, .async)
		}
		node = c.unuafm_immutable_value(ctx, node)
	}
	return false
}

// unuafm_has_iterator_type ports isKnownIteratorTypeExpression: the type of the expression is an
// iterator of the libs (a name the file declares is another type).
fn (mut c Checker) unuafm_has_iterator_type(mut ctx UnCtx, node int) bool {
	if c.un_is_array(mut ctx, node) {
		return false
	}
	mut type_names := unuafm_iterator_types.clone()
	tree := c.scope_tree(ctx.root)
	for scope := c.unb_scope_of(ctx.root, ctx.t, node); scope >= 0; scope = tree.scopes[scope].upper {
		mut left := []string{}
		for name in type_names {
			v := tree.set_get(scope, name) or { -1 }
			if v < 0 || tree.variables[v].defs.len == 0 {
				left << name
			}
		}
		type_names = left.clone()
	}
	return c.unb_is_target(ctx.t, node, UnbTypeOptions{
		allow_nullish_in_mixed_union:      true
		prefer_type_reference_definitions: true
		target_type_names:                 type_names
	}, mut ctx.types)
}

// unuafm_is_iterator_expression ports isIteratorExpression; `visited` starts empty.
fn (mut c Checker) unuafm_is_iterator_expression(mut ctx UnCtx, expression int, mut visited map[int]bool) bool {
	t := ctx.t
	node := unuita_unwrap(t, expression)
	if node < 0 || node in visited {
		return false
	}
	visited[node] = true
	// isGlobalIteratorMethodCall
	if un_is_method_call(t, node, methods: ['concat', 'from', 'zip', 'zipKeyed'], computed: false)
		&& c.unuafm_is_global_iterator(ctx, unarrays1_object(t, node)) {
		return true
	}
	// isIteratorMethodCall
	if un_is_method_call(t, node,
		methods:          ['entries', 'keys', 'values']
		arguments_length: 0
		computed:         false
	) || un_is_method_call(t, node, methods: ['matchAll'], maximum_arguments: 1, computed: false) {
		return true
	}
	// isLazyIteratorHelperCall
	if unuafm_is_iterator_helper_method_call(t, node, '')
		&& c.unuafm_is_iterator_expression(mut ctx, unarrays1_object(t, node), mut visited) {
		return true
	}
	immutable_value := c.unuafm_immutable_value(ctx, node)
	if immutable_value >= 0
		&& c.unuafm_is_iterator_expression(mut ctx, immutable_value, mut visited) {
		return true
	}
	if t.typ(node) == .call_expression && !unarrays1_flag(t, node, .optional)
		&& c.unuafm_is_generator_function(ctx, t.node(node, .callee) or { -1 }, mut visited) {
		return true
	}
	return c.unuafm_has_iterator_type(mut ctx, expression)
}
