module rules

import estree
import time

// Port of the `unicorn/no-useless-delete-check` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const unudelchk_messages = {
	'no-useless-delete-check': 'The existence check before deletion is unnecessary.'
	'removeCheck':             'Remove the existence check.'
}

fn (mut c Checker) lint_unicorn_no_useless_delete_check(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		if finding := c.unudelchk_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unudelchk_problem ports getProblem.
fn (mut c Checker) unudelchk_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	consequent := t.node(node, .consequent)?
	mut statement := consequent
	mut has_more := false
	if t.typ(consequent) == .block_statement {
		body := t.list(consequent, .body)?
		if body.len == 0 {
			return none
		}
		statement = body[0]
		has_more = body.len > 1
	}
	if t.typ(statement) != .expression_statement {
		return none
	}
	if !has_more && (t.node(node, .alternate) != none
		|| (un_is_type(t, t.nodes[node].parent, .if_statement)
			&& t.node(t.nodes[node].parent, .alternate) or { -1 } == node)) {
		return none
	}
	expression := t.node(statement, .expression)?
	if t.typ(expression) == .unary_expression && (t.string_of(expression, .operator) or { '' }) == 'delete' {
		if has_more || !c.unudelchk_is_object_delete(mut ctx, node, expression) {
			return none
		}
		finding := c.unudelchk_finding(t, node)
		fix := c.unudelchk_fix(ctx, node, statement) or { return finding }
		return c.uncollections_suggest(finding, 'removeCheck', {}, [fix])
	}
	return c.unudelchk_collection_problem(mut ctx, node, statement, has_more)
}

fn (c &Checker) unudelchk_finding(t &estree.EsTree, node int) Finding {
	return Finding{
		stmt:       c.es_tree_position(t, t.node(node, .test) or { node })
		message_id: 'no-useless-delete-check'
	}
}

// unudelchk_fix ports getFix: the statement in the place of the `if`, none when a comment would go.
fn (c &Checker) unudelchk_fix(ctx &UnCtx, node int, statement int) ?Fix {
	t := ctx.t
	start, end := t.nodes[node].start, t.nodes[node].end
	if un_has_comment_in_range(ctx.tokens, start, end) {
		return none
	}
	mut text := c.un_text(t, statement)
	if !js_trim(text).ends_with(';') {
		text += ';'
	}
	if c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(start, false), text) {
		text = ';${text}'
	}
	return fix_replace_range(start, end, text)
}

// unudelchk_is_object_delete ports getObjectDeleteProblem: `if (key in object) delete object[key]`.
fn (mut c Checker) unudelchk_is_object_delete(mut ctx UnCtx, node int, expression int) bool {
	t := ctx.t
	test := t.node(node, .test) or { return false }
	argument := t.node(expression, .argument) or { return false }
	if t.typ(test) != .binary_expression || (t.string_of(test, .operator) or { '' }) != 'in'
		|| !un_is_member(t, argument, optional: false) {
		return false
	}
	key := t.node(test, .left) or { return false }
	object := t.node(test, .right) or { return false }
	property := t.node(argument, .property) or { return false }
	computed := t.flag(argument, .computed) or { false }
	if !c.unb_is_same_reference(t, object, t.node(argument, .object) or { return false })
		|| !c.unudelchk_is_known_object(ctx, object) || unb_has_side_effect(t, key, true)
		|| unb_has_side_effect(t, object, true)
		|| (computed && unb_has_side_effect(t, property, true)) {
		return false
	}
	if computed {
		return c.unudelchk_is_same_key(mut ctx, key, property)
	}
	if t.typ(property) != .identifier {
		return false
	}
	name := t.string_of(property, .name) or { return false }
	return c.unudelchk_static_key(mut ctx, key) or { return false } == name
}

// unudelchk_is_object_value ports isObjectValue: the value of getStaticValue is an object or a function.
fn unudelchk_is_object_value(value JsAny) bool {
	return value.kind !in [.undefined_, .null_, .boolean_, .number_, .string_, .bigint_, .symbol_,
		.hole_]
}

// unudelchk_static_key ports getStaticPropertyKey.
fn (mut c Checker) unudelchk_static_key(mut ctx UnCtx, node int) ?string {
	mut value := JsAny{}
	if result := c.un_static_value_if_no_side_effects(mut ctx, node) {
		value = result.value
	} else {
		mut visited := map[int]bool{}
		if c.unb_has_potentially_mutable_member_access(ctx.root, ctx.t, node, mut visited) {
			return none
		}
		result := c.un_static_value(ctx.t, node)
		if !result.found {
			return none
		}
		value = result.value
	}
	if value.kind == .symbol_ || unudelchk_is_object_value(value) {
		return none
	}
	return stv_units_string(stv_to_string(value)?)
}

// unudelchk_variable is the variable of an identifier (without its TypeScript wrappers), -1 for none.
fn (mut c Checker) unudelchk_variable(ctx &UnCtx, node int) int {
	identifier := unb_unwrap_ts(ctx.t, node)
	return if ctx.t.typ(identifier) == .identifier {
		c.un_find_variable(ctx, identifier)
	} else {
		-1
	}
}

// unudelchk_is_function_or_class ports isFunctionOrClassDeclarationReference.
fn (mut c Checker) unudelchk_is_function_or_class(ctx &UnCtx, node int) bool {
	v := c.unudelchk_variable(ctx, node)
	return v >= 0
		&& c.scope_tree(ctx.root).variables[v].defs.any(it.kind in [.class_name, .function_name])
}

// unudelchk_initializer is getConstVariableInitializer without its TypeScript wrappers, -1 for none.
fn (mut c Checker) unudelchk_initializer(ctx &UnCtx, node int) int {
	initializer := c.un_const_initializer(ctx.root, ctx.t, unb_unwrap_ts(ctx.t, node)) or {
		return -1
	}
	return unb_unwrap_ts(ctx.t, initializer)
}

// unudelchk_is_known_object ports isKnownObject.
fn (mut c Checker) unudelchk_is_known_object(ctx &UnCtx, node int) bool {
	t := ctx.t
	result := c.un_static_value(t, node)
	if result.found {
		return unudelchk_is_object_value(result.value)
	}
	initializer := c.unudelchk_initializer(ctx, node)
	if initializer >= 0 {
		initial := c.un_static_value(t, initializer)
		if initial.found {
			return unudelchk_is_object_value(initial.value)
		}
		if t.typ(initializer) in [.array_expression, .arrow_function_expression, .class_expression,
			.function_expression, .object_expression] {
			return true
		}
	}
	v := c.unudelchk_variable(ctx, node)
	if v < 0 || c.unudelchk_is_function_or_class(ctx, node) {
		return false
	}
	defs := c.scope_tree(ctx.root).variables[v].defs
	if defs.len == 0 {
		return false
	}
	name := c.es_index_of(t, defs[0].name) or { return false }
	annotation := t.node(name, .type_annotation) or { return false }
	return unudelchk_is_object_annotation(t, t.node(annotation, .type_annotation) or { return false })
}

// unudelchk_is_object_annotation ports isObjectTypeAnnotation: a primitive can have the shape of a type
// literal, so those are not here.
fn unudelchk_is_object_annotation(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.ts_constructor_type, .ts_function_type, .ts_object_keyword {
			true
		}
		.ts_union_type {
			(t.list(node, .types) or { []int{} }).all(unudelchk_is_object_annotation(t, it))
		}
		else {
			false
		}
	}
}

// unudelchk_is_same_key ports isSamePropertyKey.
fn (mut c Checker) unudelchk_is_same_key(mut ctx UnCtx, left int, right int) bool {
	if c.unb_is_same_reference(ctx.t, left, right) {
		return !c.unudelchk_needs_coercion(mut ctx, left)
	}
	key := c.unudelchk_static_key(mut ctx, left) or { return false }
	return c.unudelchk_static_key(mut ctx, right) or { return false } == key
}

// unudelchk_needs_coercion ports mayNeedRepeatedPropertyKeyCoercion: the key may be an object, whose
// `toString()` would run once and not twice.
fn (mut c Checker) unudelchk_needs_coercion(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if c.unudelchk_is_known_object(ctx, node) || c.unudelchk_is_function_or_class(ctx, node) {
		return true
	}
	initializer := c.unudelchk_initializer(ctx, node)
	if initializer < 0 {
		return false
	}
	if t.typ(initializer) == .new_expression {
		return true
	}
	// isOpaqueCallPropertyKey
	call := if t.typ(initializer) == .chain_expression {
		t.node(initializer, .expression) or { return false }
	} else {
		initializer
	}
	return t.typ(call) == .call_expression && c.unudelchk_static_key(mut ctx, call) == none
}

fn unudelchk_is_method_call(t &estree.EsTree, node int, method string) bool {
	return un_is_method_call(t, node,
		methods:          [method]
		arguments_length: 1
		computed:         false
		optional_call:    false
		optional_member:  false
	)
}

// unudelchk_is_known_collection ports isKnownConstCollection.
fn (mut c Checker) unudelchk_is_known_collection(ctx &UnCtx, node int) bool {
	t := ctx.t
	initializer := c.unudelchk_initializer(ctx, node)
	if initializer < 0 || t.typ(initializer) != .new_expression {
		return false
	}
	callee := t.node(initializer, .callee) or { return false }
	return t.typ(callee) == .identifier
		&& (t.string_of(callee, .name) or { '' }) in ['Map', 'Set', 'WeakMap', 'WeakSet']
		&& c.es_is_global_reference(ctx.root, t.ts_node(callee) or { return false })
}

// unudelchk_collection_problem ports getCollectionDeleteProblem: `if (set.has(x)) set.delete(x)`.
fn (mut c Checker) unudelchk_collection_problem(mut ctx UnCtx, node int, statement int, has_more bool) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	has_call := unb_unwrap_ts(t, t.node(node, .test)?)
	delete_call := unb_unwrap_ts(t, t.node(statement, .expression)?)
	if !unudelchk_is_method_call(t, has_call, 'has')
		|| !unudelchk_is_method_call(t, delete_call, 'delete') {
		return none
	}
	has_callee := t.node(has_call, .callee)?
	collection := t.node(has_callee, .object)?
	deleted_from := t.node(t.node(delete_call, .callee)?, .object)?
	key := un_argument_at(t, has_call, 0)
	if !c.unudelchk_is_known_collection(ctx, collection)
		|| !c.unc_is_same_collection_reference(ctx.root, t, collection, deleted_from)
		|| !c.unc_is_same_collection_reference(ctx.root, t, key, un_argument_at(t, delete_call, 0)) {
		return none
	}
	finding := c.unudelchk_finding(t, node)
	mut fixes := []Fix{}
	if has_more {
		// A type assertion can change the methods of the receiver.
		if t.typ(collection) != .identifier || t.typ(deleted_from) != .identifier
			|| tokens.comments_before(t.nodes[statement].start).len > 0
			|| un_last_trailing_comment_on_same_line(t, tokens, t.nodes[statement].end) != none {
			return finding
		}
		property := t.node(has_callee, .property)?
		fixes << fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'delete')
		fixes << c.unc_remove_statement(t, tokens, statement, statement, false)
	} else {
		fixes << c.unudelchk_fix(ctx, node, statement) or { return finding }
	}
	fixed := if unb_has_side_effect(t, key, true) {
		c.uncollections_suggest(finding, 'removeCheck', {}, fixes)
	} else {
		c.uncollections_add_fix(finding, fixes)
	}
	return if has_more {
		c.uncollections_comment_safe(tokens, fixed, unb_node_range(t, statement), [])
	} else {
		fixed
	}
}
