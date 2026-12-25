module rules

import estree
import time

// Port of the `unicorn/no-unsafe-string-replacement` rule of eslint-plugin-unicorn 81.0.2, which has no
// options and no fix.

const ununssr_messages = {
	'no-unsafe-string-replacement': 'Do not use a non-literal replacement value with `String#{{method}}()`.'
}

// ununssr_is_direct_function ports isDirectReplacementFunction: a function, or the name of one.
fn (mut c Checker) ununssr_is_direct_function(root C.vt_node, t &estree.EsTree, node int) bool {
	expression := unb_unwrap_ts(t, node)
	return unb_is_function(t, expression)
		|| (t.typ(expression) == .identifier
			&& c.unc_function_from_identifier(root, t, expression) >= 0)
}

fn ununssr_function_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return c.ununssr_is_direct_function(ctx.root, t, node)
}

fn ununssr_function_annotation(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .ts_function_type) || (un_is_type(t, node, .ts_type_literal)
		&& (t.list(node, .members) or { []int{} }).any(t.typ(it) == .ts_call_signature_declaration))
}

fn ununssr_function_jsdoc(typ UnbJsdocType) bool {
	return typ.kind == 'function'
}

// ununssr_is_callable tells whether the TypeScript type of the node has call signatures, none for an
// unknown type.
fn (mut c Checker) ununssr_is_callable(mut ctx UnCtx, node int, v int) ?bool {
	mut typ := c.un_ts_type(ctx, node)?
	tree := c.scope_tree(ctx.root)
	// TypeScript can keep a narrowed type after a call that writes a captured variable.
	if v >= 0 && tree.variables[v].references.any(tree.references[it].write
		&& tree.scopes[tree.references[it].from].variable_scope != tree.scopes[tree.variables[v].scope].variable_scope) {
		symbol := c.unb_symbol_at(ctx.t, node, mut ctx.types)?
		typ = c.symbol_type(symbol.id) or { return none }
	}
	if typ.is_null() || unc_is_unknown_type(typ) {
		return none
	}
	signatures := c.signatures_of(typ, signature_kind_call) or { return none }
	return signatures.len > 0
}

// ununssr_is_function ports isReplacementFunction.
fn (mut c Checker) ununssr_is_function(mut ctx UnCtx, node int) bool {
	if c.ununssr_is_direct_function(ctx.root, ctx.t, node) {
		return true
	}
	v := c.un_find_variable(ctx, node)
	return c.ununssr_is_callable(mut ctx, node, v) or {
		!unb_has_write_after_initialization(c.scope_tree(ctx.root), v)
			&& c.unb_is_target(ctx.t, node, UnbTypeOptions{
				family:                 .builtin
				target_node_hook:       ununssr_function_node
				target_annotation_hook: ununssr_function_annotation
				target_jsdoc_hook:      ununssr_function_jsdoc
			}, mut ctx.types)
	}
}

// ununssr_is_static_raw ports isStaticStringRawTaggedTemplate: String.raw with no `${…}`.
fn (mut c Checker) ununssr_is_static_raw(ctx &UnCtx, node int) bool {
	t := ctx.t
	if !un_is_type(t, node, .tagged_template_expression) {
		return false
	}
	tag := t.node(node, .tag) or { return false }
	quasi := t.node(node, .quasi) or { return false }
	if (t.list(quasi, .expressions) or { []int{} }).len > 0 || !un_is_member(t, tag,
		objects:    ['String']
		properties: ['raw']
		optional:   false
	) {
		return false
	}
	object := t.ts_node(t.node(tag, .object) or { return false }) or { return false }
	return c.es_is_global_reference(ctx.root, object)
}

// ununssr_is_safe_repeat ports isSafeStringRepeat: the repeated string has no `$`.
fn ununssr_is_safe_repeat(t &estree.EsTree, node int) bool {
	if !un_is_method_call(t, node,
		methods:         ['repeat']
		optional_call:   false
		optional_member: false
	) {
		return false
	}
	object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
	value := un_static_string_value(t, unb_unwrap_ts(t, object)) or { return false }
	return !value.contains('$')
}

// ununssr_is_plain_object ports isPlainObjectReplacement: the object of another replace().
fn (mut c Checker) ununssr_is_plain_object(ctx &UnCtx, node int) bool {
	t := ctx.t
	mut object := unb_unwrap_ts(t, node)
	if init := c.un_const_initializer(ctx.root, t, object) {
		object = unb_unwrap_ts(t, init)
	}
	if !un_is_type(t, object, .object_expression) {
		return false
	}
	for property in t.list(object, .properties) or { []int{} } {
		if t.typ(property) != .property || (t.flag(property, .computed) or { false })
			|| (t.flag(property, .method) or { false })
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return false
		}
		key := t.node(property, .key) or { return false }
		name := t.string_of(key, .name) or { t.string_of(key, .value) or { '' } }
		if name in ['__proto__', 'toString', 'valueOf'] {
			return false
		}
	}
	return true
}

fn ununssr_is_not_dom_node(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return unc_is_node_value_not_dom_node(t, node)
}

fn ununssr_is_object(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return t.typ(node) == .object_expression
}

// ununssr_is_object_or_class_list has isLikelyDomClassList too: `element.classList`, by its name.
fn ununssr_is_object_or_class_list(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return t.typ(node) == .object_expression || (un_is_member(t, node, properties: ['classList'])
		&& !c.unb_is_known_non_target(t, t.node(node, .object) or { return false }, UnbTypeOptions{
			...unc_dom_node_options()
			non_target_node_hook: ununssr_is_not_dom_node
		}, mut ctx))
}

fn (mut c Checker) ununssr_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node, methods: ['replace', 'replaceAll'], arguments_length: 2) {
		return none
	}
	replacement := un_argument_at(t, node, 1)
	expression := unb_unwrap_ts(t, replacement)
	if un_static_string_value(t, expression) != none || c.ununssr_is_static_raw(ctx, expression)
		|| ununssr_is_safe_repeat(t, expression) || c.ununssr_is_function(mut ctx, replacement)
		|| c.ununssr_is_plain_object(ctx, replacement) {
		return none
	}
	callee := t.node(node, .callee)?
	method := t.string_of(t.node(callee, .property)?, .name)?
	mut options := UnbTypeOptions{
		...unb_string_options()
		target_type_names:     ['string', 'String']
		non_target_type_names: ['DOMTokenList']
		non_target_node_hook:  ununssr_is_object
	}
	if method == 'replace' && !c.scope_setup.type_information {
		options = UnbTypeOptions{
			...options
			non_target_node_hook: ununssr_is_object_or_class_list
		}
	}
	if c.unb_is_known_non_target(t, t.node(callee, .object)?, options, mut ctx.types) {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(t, replacement)
		message_id: 'no-unsafe-string-replacement'
		data:       {
			'method': method
		}
	}
}

fn (mut c Checker) lint_unicorn_no_unsafe_string_replacement(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if finding := c.ununssr_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
