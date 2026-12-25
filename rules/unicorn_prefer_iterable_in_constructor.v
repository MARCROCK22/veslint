module rules

import estree
import time

// Port of the `unicorn/prefer-iterable-in-constructor` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes and its suggestion.

const upiterctor_messages = {
	'prefer-iterable-in-constructor':            'Pass `{{source}}` directly to `new {{constructorName}}()`.'
	'prefer-iterable-in-constructor/suggestion': 'Pass the iterable directly to `new {{constructorName}}()`.'
}

const upiterctor_set_names = ['Set', 'WeakSet']
const upiterctor_map_names = ['Map', 'WeakMap']
const upiterctor_names = ['Set', 'WeakSet', 'Map', 'WeakMap', 'URLSearchParams']

fn (mut c Checker) lint_unicorn_prefer_iterable_in_constructor(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		f := match t.typ(node) {
			.variable_declaration { c.upiterctor_loop_problem(mut ctx, node) }
			.new_expression { c.upiterctor_entries_problem(mut ctx, node) }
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

// upiterctor_is_object_entries_call ports isObjectEntriesCall.
fn upiterctor_is_object_entries_call(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		objects:          ['Object']
		methods:          ['entries']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

// upiterctor_is_unsafe_source ports isUnsafeSource: the source, or what its `const` has, that the
// constructor would not read as the loop does.
fn (mut c Checker) upiterctor_is_unsafe_source(ctx &UnCtx, constructor_name string, source int) bool {
	t := ctx.t
	mut node := unb_unwrap_ts(t, source)
	if initializer := c.un_const_initializer(ctx.root, t, node) {
		node = unb_unwrap_ts(t, initializer)
	}
	// hasComputedObjectProperty
	if t.typ(node) == .object_expression
		&& (t.list(node, .properties) or { []int{} }).any(t.flag(it, .computed) or { false }) {
		return true
	}
	if constructor_name == 'URLSearchParams' {
		// isDefinitelyNotRecord
		return t.typ(node) in [.array_expression, .literal, .unary_expression, .template_literal,
			.new_expression] || (t.typ(node) == .identifier
			&& (t.string_of(node, .name) or { '' }) in ['Infinity', 'NaN', 'undefined'])
	}
	// hasUnsafeMapArrayEntry
	return constructor_name in upiterctor_map_names && t.typ(node) == .array_expression
		&& (t.list(node, .elements) or { []int{} }).any(!un_is_type(t, it, .array_expression))
}

// upiterctor_for_of_pattern ports getForOfDeclarationPattern of shared/for-of-collection-loop.js: the
// pattern of the only variable a `for…of` declares with `const` or `let`, -1 for none.
fn upiterctor_for_of_pattern(t &estree.EsTree, left int) int {
	if !un_is_type(t, left, .variable_declaration)
		|| (t.string_of(left, .kind) or { '' }) !in ['const', 'let'] {
		return -1
	}
	declarations := t.list(left, .declarations) or { return -1 }
	return if declarations.len == 1 { t.node(declarations[0], .id) or { -1 } } else { -1 }
}

// upiterctor_matches_call is true for `collection.add(value)` or `collection.set(key, value)` with the
// names of the loop (matchesSetLoop, matchesMapLoop and matchesUrlSearchParametersLoop).
fn upiterctor_matches_call(t &estree.EsTree, constructor_name string, name string, pattern int, call int) bool {
	is_set := constructor_name in upiterctor_set_names
	mut names_of_loop := [pattern]
	if !is_set {
		// isPairPattern
		if t.typ(pattern) != .array_pattern {
			return false
		}
		names_of_loop = t.list(pattern, .elements) or { return false }
		if names_of_loop.len != 2 {
			return false
		}
	}
	methods := if is_set {
		['add']
	} else if constructor_name == 'URLSearchParams' {
		['append', 'set']
	} else {
		['set']
	}
	if !un_is_method_call(t, call,
		objects:          [name]
		methods:          methods
		arguments_length: names_of_loop.len
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	for i, element in names_of_loop {
		if !upofe_is_same_identifier(t, element, un_argument_at(t, call, i)) {
			return false
		}
	}
	return true
}

// upiterctor_loop_problem ports getLoopProblem: `const set = new Set()` followed by
// `for (const value of values) set.add(value);`.
fn (mut c Checker) upiterctor_loop_problem(mut ctx UnCtx, declaration int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	declarations := t.list(declaration, .declarations)?
	if declarations.len != 1 {
		return none
	}
	declarator := declarations[0]
	id := t.node(declarator, .id)?
	new_expression := t.node(declarator, .init)?
	if t.typ(id) != .identifier || !un_is_new(t, new_expression,
		names:            upiterctor_names
		arguments_length: 0
	) {
		return none
	}
	loop := unc_next_node(t, declaration)
	if !un_is_type(t, loop, .for_of_statement) || (t.flag(loop, .await_) or { false }) {
		return none
	}
	call := unim_only_expression(t, t.node(loop, .body) or { -1 })
	if !un_is_type(t, call, .call_expression) {
		return none
	}
	callee := t.node(new_expression, .callee)?
	constructor_name := t.string_of(callee, .name)?
	right := t.node(loop, .right)?
	mut source := right
	if constructor_name == 'URLSearchParams' {
		if !upiterctor_is_object_entries_call(t, right) {
			return none
		}
		source = un_argument_at(t, right, 0)
	}
	left := t.node(loop, .left)?
	pattern := upiterctor_for_of_pattern(t, left)
	if pattern < 0 {
		return none
	}
	name := t.string_of(id, .name)?
	// The loop declares the name of the collection.
	loop_names := if t.typ(pattern) == .array_pattern {
		t.list(pattern, .elements) or { []int{} }
	} else {
		[pattern]
	}
	if loop_names.any(upofe_is_same_identifier(t, it, id)) {
		return none
	}
	if c.upiterctor_is_unsafe_source(ctx, constructor_name, source) {
		return none
	}
	v := c.upofe_declared_variable(ctx, declarator)
	if v < 0 || c.upofe_references_variable(ctx, v, right)
		|| !upiterctor_matches_call(t, constructor_name, name, pattern, call) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, loop)
		message_id: 'prefer-iterable-in-constructor'
		data:       {
			'constructorName': constructor_name
			'source':          c.un_text(t, source)
		}
	}
	// The constructor, with its type arguments and the source
	head := t.node(new_expression, .type_arguments) or { callee }
	constructor_text := c.src[t.nodes[new_expression].start..t.nodes[head].end]
	fixes := [
		fix_replace_range(t.nodes[new_expression].start, t.nodes[new_expression].end,
			'${constructor_text}(${c.un_parenthesized_text(t, tokens, source)})'),
		// Removing the loop exposes the declaration to the following statement.
		c.unc_remove_statement(t, tokens, loop, loop, false),
	]
	// A function that reads the collection during the loop would run before it is initialized.
	problem := if c.unc_is_referenced_by_nested_function(ctx.root, t, v, loop) {
		c.uncollections_suggest(finding, 'prefer-iterable-in-constructor/suggestion', {
			'constructorName': constructor_name
		}, fixes)
	} else {
		c.uncollections_add_fix(finding, fixes)
	}
	return c.uncollections_comment_safe(tokens, problem, UnbRange{t.nodes[declaration].start, t.nodes[loop].end},
		[])
}

// upiterctor_entries_problem is `new URLSearchParams(Object.entries(record))`.
fn (mut c Checker) upiterctor_entries_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_new(t, node, names: ['URLSearchParams'], arguments_length: 1) {
		return none
	}
	entries := un_argument_at(t, node, 0)
	if !upiterctor_is_object_entries_call(t, entries) {
		return none
	}
	source := un_argument_at(t, entries, 0)
	if c.upiterctor_is_unsafe_source(ctx, 'URLSearchParams', source) {
		return none
	}
	range := unb_node_range(t, entries)
	return c.uncollections_comment_safe(ctx.tokens, Finding{
		stmt:       c.es_tree_position(t, t.node(entries, .callee)?)
		message_id: 'prefer-iterable-in-constructor'
		data:       {
			'constructorName': 'URLSearchParams'
			'source':          c.un_text(t, source)
		}
		has_fix:    true
		fix:        fix_replace_range(range.start, range.end, c.un_parenthesized_text(t, ctx.tokens,
			source))
	}, range, [])
}
