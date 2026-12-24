module rules

import estree
import time

// Port of the `unicorn/no-useless-iterator-to-array` rule of eslint-plugin-unicorn 79.0.0 (it has
// no options), with its fixes and suggestions.

const unuita_messages = {
	'iterable-accepting':            '`{{description}}` accepts an iterable, `.toArray()` is unnecessary.'
	'for-of':                        '`for…of`/`for await…of` can iterate over an iterable, `.toArray()` is unnecessary.'
	'yield-star':                    '`yield*` can delegate to an iterable, `.toArray()` is unnecessary.'
	'spread':                        'Spread works on iterables, `.toArray()` is unnecessary.'
	'iterator-method':               '`Iterator` has a `.{{method}}()` method, `.toArray()` is unnecessary.'
	'iterable-accepting/suggestion': 'Remove `.toArray()`.'
	'iterator-method/suggestion':    'Remove `.toArray()` and use `Iterator#{{method}}()`.'
}

// unuita_non_iterator_types are nonIteratorNodeTypes.
const unuita_non_iterator_types = [estree.NodeType.object_expression, .array_expression, .literal,
	.template_literal, .function_expression, .arrow_function_expression, .class_expression]

fn (mut c Checker) lint_unicorn_no_useless_iterator_to_array(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		f := match t.typ(node) {
			.new_expression { c.unuita_new(mut ctx, node) }
			.call_expression { c.unuita_call(mut ctx, node) }
			.for_of_statement { c.unuita_for_of(mut ctx, node) }
			.yield_expression { c.unuita_yield(mut ctx, node) }
			.spread_element { c.unuita_spread(mut ctx, node) }
			else { continue }
		}
		stats.checked++
		if finding := f {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unuita_unwrap ports unwrapExpression of shared/iterator-helpers.js.
fn unuita_unwrap(t &estree.EsTree, from int) int {
	mut node := from
	for node >= 0 && (un_is_ts_expression_wrapper(t, node) || t.typ(node) == .chain_expression) {
		node = t.node(node, .expression) or { return node }
	}
	return node
}

// unuita_is_known_non_iterator_value ports isKnownNonIteratorValue: a literal, a function, a class,
// or an instance of a local class.
fn (mut c Checker) unuita_is_known_non_iterator_value(mut ctx UnCtx, from int) bool {
	t := ctx.t
	node := unuita_unwrap(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) in unuita_non_iterator_types {
		return true
	}
	if t.typ(node) != .new_expression {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	if t.typ(callee) != .identifier {
		return false
	}
	v := c.un_find_variable(ctx, callee)
	if v < 0 {
		return false
	}
	return c.scope_tree(ctx.root).variables[v].defs.any(it.kind == .class_name)
}

// unuita_is_known_non_iterator ports isKnownNonIterator: such a value, or a `const` binding
// initialized with one or with a call that returns an array or a string.
fn (mut c Checker) unuita_is_known_non_iterator(mut ctx UnCtx, from int) bool {
	if c.unuita_is_known_non_iterator_value(mut ctx, from) {
		return true
	}
	t := ctx.t
	node := unuita_unwrap(t, from)
	if node < 0 || t.typ(node) != .identifier {
		return false
	}
	initializer := c.un_const_initializer(ctx.root, t, node) or { return false }
	return c.unuita_is_known_non_iterator_value(mut ctx, initializer)
		|| un_is_method_call(t, initializer,
			methods:         ['toArray', 'slice', 'concat', 'split']
			optional_call:   false
			optional_member: false
		)
}

// unuita_is_plain_to_array_call ports isToArrayCall: `.toArray()` without optional access or call.
fn unuita_is_plain_to_array_call(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:          ['toArray']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	)
}

// unuita_is_removable_to_array_call ports isRemovableToArrayCall: the call throws for a missing
// receiver, but consumers like `Set` accept `undefined`.
fn (mut c Checker) unuita_is_removable_to_array_call(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if !unuita_is_plain_to_array_call(t, node) {
		return false
	}
	object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
	return !unb_has_optional_chain_element(t, object) && !c.unuita_is_known_non_iterator(mut ctx, object)
}

// unuita_remove_fix ports getRemoveToArrayFix: none when a comment would go.
fn (c &Checker) unuita_remove_fix(ctx &UnCtx, call int) ?Fix {
	t := ctx.t
	callee := t.node(call, .callee)?
	object := t.node(callee, .object)?
	start, end := c.un_parenthesized_range(t, ctx.tokens, object)
	if un_would_remove_comments(ctx.tokens, t.nodes[call].start, t.nodes[call].end, [
		UnRange{start, end},
	]) {
		return none
	}
	_, fix := c.merge_fixes(c.un_remove_method_call(t, ctx.tokens, call)) or { return none }
	return fix
}

// unuita_suggestion ports getRemoveToArraySuggestion.
fn (c &Checker) unuita_suggestion(ctx &UnCtx, call int, message_id string, data map[string]string) []Suggestion {
	fix := c.unuita_remove_fix(ctx, call) or { return [] }
	return [Suggestion{
		message_id: message_id
		data:       data
		fix:        fix
	}]
}

// unuita_problem is the problem at the `toArray` of the call.
fn (c &Checker) unuita_problem(ctx &UnCtx, call int, message_id string, data map[string]string, fix ?Fix, suggestions []Suggestion) ?Finding {
	t := ctx.t
	callee := t.node(call, .callee)?
	property := t.node(callee, .property)?
	mut finding := Finding{
		stmt:        c.es_tree_position(t, property)
		message_id:  message_id
		data:        data
		suggestions: suggestions
	}
	if f := fix {
		finding = Finding{
			...finding
			has_fix: true
			fix:     f
		}
	}
	return finding
}

// UnuitaArgument is what an iterable-accepting call or `new` gets: a fix when its first argument is the
// only one and a suggestion otherwise, or always a suggestion.
enum UnuitaArgument {
	fix_the_only_argument
	suggest
}

// unuita_iterable_argument is the problem of a call or `new` whose first argument is a `toArray()` call.
fn (mut c Checker) unuita_iterable_argument(mut ctx UnCtx, node int, description string, mode UnuitaArgument) ?Finding {
	t := ctx.t
	arguments := t.list(node, .arguments) or { return none }
	call := arguments[0]
	if !c.unuita_is_removable_to_array_call(mut ctx, call) {
		return none
	}
	can_fix := mode == .fix_the_only_argument && arguments.len == 1
	fix := if can_fix { c.unuita_remove_fix(ctx, call) } else { none }
	suggestions := if can_fix {
		[]Suggestion{}
	} else {
		c.unuita_suggestion(ctx, call, 'iterable-accepting/suggestion', map[string]string{})
	}
	return c.unuita_problem(ctx, call, 'iterable-accepting', {
		'description': description
	}, fix, suggestions)
}

// unuita_new is case 1: `new Set(iterator.toArray())`, `new Uint8Array(iterator.toArray())`.
fn (mut c Checker) unuita_new(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !(un_is_new(t, node, names: ['Map', 'WeakMap', 'Set', 'WeakSet'], arguments_length: 1)
		|| un_is_new(t, node, names: un_typed_arrays, minimum_arguments: 1)) {
		return none
	}
	name := t.string_of(t.node(node, .callee)?, .name)?
	// Map constructors read keys and values during iteration. WeakSet can stop at an invalid value.
	mode := if name in ['Map', 'WeakMap', 'WeakSet'] {
		UnuitaArgument.suggest
	} else {
		UnuitaArgument.fix_the_only_argument
	}
	return c.unuita_iterable_argument(mut ctx, node, 'new ${name}(…)', mode)
}

// unuita_static_description is `${node.callee.object.name}.${node.callee.property.name}(…)`.
fn unuita_static_description(t &estree.EsTree, node int) string {
	callee := t.node(node, .callee) or { return '' }
	object := t.node(callee, .object) or { return '' }
	property := t.node(callee, .property) or { return '' }
	return '${t.string_of(object, .name) or { '' }}.${t.string_of(property, .name) or { '' }}(…)'
}

// unuita_call is case 2: static methods (Array.from, Object.fromEntries, Promise.all…) and the
// methods an iterator has too.
fn (mut c Checker) unuita_call(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	mut array_from := ['Array']
	array_from << un_typed_arrays
	if un_is_method_call(t, node,
		objects:           array_from
		methods:           ['from']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) {
		if f := c.unuita_iterable_argument(mut ctx, node, unuita_static_description(t, node), .fix_the_only_argument) {
			return f
		}
	}
	// `.toArray()` drains the source before `Object.fromEntries()` reads any key or value.
	if un_is_method_call(t, node,
		objects:           ['Object']
		methods:           ['fromEntries']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) {
		if f := c.unuita_iterable_argument(mut ctx, node, unuita_static_description(t, node), .suggest) {
			return f
		}
	}
	// Suggestion only: passing an iterator can change a sync throw into an async rejection.
	if un_is_method_call(t, node,
		objects:          ['Promise']
		methods:          ['all', 'allSettled', 'any', 'race']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		if f := c.unuita_iterable_argument(mut ctx, node, unuita_static_description(t, node), .suggest) {
			return f
		}
	}
	return c.unuita_iterator_method(mut ctx, node)
}

// unuita_can_observe_array_argument ports canObserveArrayArgument.
fn (c &Checker) unuita_can_observe_array_argument(ctx &UnCtx, from int, array_parameter_index int) bool {
	if from < 0 {
		return false
	}
	t := ctx.t
	callback := unuita_unwrap(t, from)
	if t.typ(callback) !in [.arrow_function_expression, .function_expression] {
		// A named callback is opaque here.
		return true
	}
	params := t.list(callback, .params) or { []int{} }
	if params.len > array_parameter_index
		|| (params.len > 0 && t.typ(params.last()) == .rest_element) {
		return true
	}
	return t.typ(callback) == .function_expression
		&& ctx.tokens.inside(t.nodes[callback].start, t.nodes[callback].end, false).any(it.kind == .identifier
			&& c.src[it.start..it.end] == 'arguments')
}

// unuita_iterator_method ports getIteratorMethodProblem.
fn (mut c Checker) unuita_iterator_method(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !(un_is_method_call(t, node,
		methods:           ['every', 'find', 'forEach', 'some']
		maximum_arguments: 1
		optional_call:     false
		optional_member:   false
	) || un_is_method_call(t, node,
		methods:           ['reduce']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	)) {
		return none
	}
	callee := t.node(node, .callee)?
	to_array := t.node(callee, .object)?
	if !c.unuita_is_removable_to_array_call(mut ctx, to_array) {
		return none
	}
	arguments := t.list(node, .arguments) or { []int{} }
	method := t.string_of(t.node(callee, .property)?, .name)?
	index := if method == 'reduce' { 3 } else { 2 }
	if c.unuita_can_observe_array_argument(ctx, if arguments.len > 0 { arguments[0] } else { -1 },
		index) {
		return none
	}
	data := {
		'method': method
	}
	return c.unuita_problem(ctx, to_array, 'iterator-method', data, none, c.unuita_suggestion(ctx,
		to_array, 'iterator-method/suggestion', data))
}

// unuita_for_of is case 3: `for (const x of iterator.toArray())`, a suggestion only.
fn (mut c Checker) unuita_for_of(mut ctx UnCtx, node int) ?Finding {
	right := ctx.t.node(node, .right)?
	if !c.unuita_is_removable_to_array_call(mut ctx, right) {
		return none
	}
	return c.unuita_problem(ctx, right, 'for-of', map[string]string{}, none, c.unuita_suggestion(ctx,
		right, 'iterable-accepting/suggestion', map[string]string{}))
}

// unuita_yield is case 4: `yield* iterator.toArray()`, a suggestion only.
fn (mut c Checker) unuita_yield(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !(t.flag(node, .delegate) or { false }) {
		return none
	}
	argument := t.node(node, .argument)?
	if !c.unuita_is_removable_to_array_call(mut ctx, argument) {
		return none
	}
	return c.unuita_problem(ctx, argument, 'yield-star', map[string]string{}, none, c.unuita_suggestion(ctx,
		argument, 'iterable-accepting/suggestion', map[string]string{}))
}

// unuita_spread is case 5: `[...iterator.toArray()]`, `call(...iterator.toArray())`.
fn (mut c Checker) unuita_spread(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	argument := t.node(node, .argument)?
	if !c.unuita_is_removable_to_array_call(mut ctx, argument) {
		return none
	}
	parent := t.nodes[node].parent
	if parent < 0 || t.typ(parent) !in [.array_expression, .call_expression, .new_expression] {
		return none
	}
	return c.unuita_problem(ctx, argument, 'spread', map[string]string{}, c.unuita_remove_fix(ctx,
		argument), []Suggestion{})
}

// The names of the types of an iterator (iteratorTypeNames of shared/iterator-helpers.js).
const unuita_iterator_type_names = ['ArrayIterator', 'Generator', 'IterableIterator', 'Iterator',
	'IteratorObject', 'MapIterator', 'RegExpStringIterator', 'SetIterator', 'StringIterator']

const unuita_iterator_helper_methods = ['drop', 'filter', 'flatMap', 'map', 'take']

// unuita_is_global_iterator_reference ports isGlobalIteratorReference: `Iterator` or
// `globalThis.Iterator`.
fn (mut c Checker) unuita_is_global_iterator_reference(ctx &UnCtx, from int) bool {
	t := ctx.t
	node := unuita_unwrap(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) == .identifier {
		return (t.string_of(node, .name) or { '' }) == 'Iterator'
			&& c.es_is_global_reference(ctx.root, t.ts_node(node) or { return false })
	}
	if !un_is_member(t, node, properties: ['Iterator'], optional: false, computed: false) {
		return false
	}
	object := unuita_unwrap(t, t.node(node, .object) or { return false })
	return un_is_type(t, object, .identifier)
		&& (t.string_of(object, .name) or { '' }) == 'globalThis'
		&& c.es_is_global_reference(ctx.root, t.ts_node(object) or { return false })
}

// unuita_is_iterator_helper_method_call ports isIteratorHelperMethodCall; `computed_name` is the name
// of a computed property, '' for none.
fn unuita_is_iterator_helper_method_call(t &estree.EsTree, node int, computed_name string) bool {
	return un_is_method_call(t, node,
		methods:           unuita_iterator_helper_methods
		minimum_arguments: 1
		computed:          false
	) || (computed_name in unuita_iterator_helper_methods
		&& un_is_method_call(t, node, minimum_arguments: 1, computed: true))
}

// unuita_is_lazy_iterator_helper_call ports isLazyIteratorHelperCall.
fn (mut c Checker) unuita_is_lazy_iterator_helper_call(mut ctx UnCtx, node int, mut visited map[int]bool) bool {
	t := ctx.t
	return unuita_is_iterator_helper_method_call(t, node, '')
		&& c.unuita_is_iterator_expression(mut ctx, t.node(t.node(node, .callee) or { return false }, .object) or {
			return false
		}, mut visited)
}

// unuita_immutable_value ports getImmutableValue: the function declaration, or the initializer of the
// plain `const` without a type annotation, an identifier refers to; -1 for none.
fn (mut c Checker) unuita_immutable_value(ctx &UnCtx, node int) int {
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

// unuita_is_synchronous_generator_function ports isSynchronousGeneratorFunction.
fn (mut c Checker) unuita_is_synchronous_generator_function(ctx &UnCtx, from int, mut visited map[int]bool) bool {
	t := ctx.t
	mut node := from
	for node >= 0 {
		node = unuita_unwrap(t, node)
		if node < 0 || node in visited {
			return false
		}
		visited[node] = true
		if t.typ(node) in [.function_declaration, .function_expression] {
			return (t.flag(node, .generator) or { false }) && !(t.flag(node, .async) or { false })
		}
		node = c.unuita_immutable_value(ctx, node)
	}
	return false
}

// unuita_is_known_iterator_type_expression ports isKnownIteratorTypeExpression: the type of the
// expression is an iterator of the libs (a name the file declares is another type).
fn (mut c Checker) unuita_is_known_iterator_type_expression(mut ctx UnCtx, node int) bool {
	if c.un_is_array(mut ctx, node) {
		return false
	}
	mut names_left := unuita_iterator_type_names.clone()
	tree := c.scope_tree(ctx.root)
	for scope := c.unb_scope_of(ctx.root, ctx.t, node); scope >= 0; scope = tree.scopes[scope].upper {
		mut left := []string{}
		for name in names_left {
			v := tree.set_get(scope, name) or { -1 }
			if v < 0 || tree.variables[v].defs.len == 0 {
				left << name
			}
		}
		names_left = left.clone()
	}
	return c.unb_is_target(ctx.t, node, UnbTypeOptions{
		allow_nullish_in_mixed_union:      true
		prefer_type_reference_definitions: true
		target_type_names:                 names_left
	}, mut ctx.types)
}

// unuita_is_iterator_expression ports isIteratorExpression; `visited` starts empty.
fn (mut c Checker) unuita_is_iterator_expression(mut ctx UnCtx, expression int, mut visited map[int]bool) bool {
	t := ctx.t
	node := unuita_unwrap(t, expression)
	if node < 0 || node in visited {
		return false
	}
	visited[node] = true
	immutable_value := c.unuita_immutable_value(ctx, node)
	// isGlobalIteratorMethodCall
	if un_is_method_call(t, node, methods: ['concat', 'from', 'zip', 'zipKeyed'], computed: false) {
		object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
		if c.unuita_is_global_iterator_reference(ctx, object) {
			return true
		}
	}
	// isIteratorMethodCall
	if un_is_method_call(t, node,
		methods:          ['entries', 'keys', 'values']
		arguments_length: 0
		computed:         false
	) || un_is_method_call(t, node, methods: ['matchAll'], maximum_arguments: 1, computed: false) {
		return true
	}
	if c.unuita_is_lazy_iterator_helper_call(mut ctx, node, mut visited) {
		return true
	}
	if immutable_value >= 0
		&& c.unuita_is_iterator_expression(mut ctx, immutable_value, mut visited) {
		return true
	}
	if t.typ(node) == .call_expression && !(t.flag(node, .optional) or { false }) {
		if callee := t.node(node, .callee) {
			if c.unuita_is_synchronous_generator_function(ctx, callee, mut visited) {
				return true
			}
		}
	}
	return c.unuita_is_known_iterator_type_expression(mut ctx, expression)
}
