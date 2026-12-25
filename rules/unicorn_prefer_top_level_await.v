module rules

import estree
import time

// Port of the `unicorn/prefer-top-level-await` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its suggestion.

const unptla_messages = {
	'promise':    'Prefer top-level await over using a promise chain.'
	'iife':       'Prefer top-level await over an async IIFE.'
	'identifier': 'Prefer top-level await over an async function `{{name}}` call.'
	'add-await':  'Insert `await`.'
}

const unptla_schema_methods = ['catch', 'default', 'nullable', 'nullish', 'optional']

// Those of terminalSchemaMethods and promiseLikeSchemaMethods.
const unptla_unsupported_schema_methods = ['parse', 'safeParse', 'spa', 'then', 'finally']

fn (mut c Checker) lint_unicorn_prefer_top_level_await(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	filename := abs_path.to_lower()
	if c.language.source_type != 'module' || c.language.ecma_version < 2022 || c.is_svelte()
		|| filename.ends_with('.cjs') || filename.ends_with('.cts') || filename.ends_with('.svelte') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if unptla_should_ignore(t, node) {
			continue
		}
		if finding := c.unptla_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) unptla_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	callee := t.node(node, .callee)?
	// Promises
	if un_is_member(t, callee, properties: unpromises_methods, computed: false) {
		object := t.node(callee, .object)?
		property := t.node(callee, .property)?
		if c.unc_is_known_non_promise(t, object, mut ctx.types) {
			return none
		}
		if unpromises_name(t, property) == 'catch' && unptla_is_non_promise_catch_object(t, object) {
			return none
		}
		return Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'promise'
		}
	}
	// IIFE
	if t.typ(callee) in [.function_expression, .arrow_function_expression]
		&& unpromises_flag(t, callee, .async) && !unpromises_flag(t, callee, .generator) {
		return Finding{
			stmt:       c.un_function_head_location(t, callee)
			message_id: 'iife'
		}
	}
	// Identifier
	if t.typ(callee) != .identifier {
		return none
	}
	def := c.unb_single_definition(ctx.root, c.unb_find_variable(ctx.root, t, callee))?
	value := if def.kind == .variable {
		if def.parent_kind != 'const' {
			return none
		}
		c.es_index_of(t, def.init?)?
	} else {
		c.es_index_of(t, def.node)?
	}
	if !unb_is_function(t, value) || unpromises_flag(t, value, .generator)
		|| !unpromises_flag(t, value, .async) {
		return none
	}
	// `foo()!` and `foo?.()` are still the left operand of `**`
	expression := un_outermost_chain_and_ts_expression(t, node)
	mut suggestions := []Suggestion{}
	// `await foo().bar` would await `.bar`, not the promise
	if !c.unptla_is_chain_object(ctx, expression) {
		argument := c.un_text(t, expression)
		mut text := if unb_should_add_parens_to_await_argument(t, expression) {
			'await (${argument})'
		} else {
			'await ${argument}'
		}
		if c.unptla_is_left_of_exponentiation(ctx, expression) {
			text = '(${text})'
		}
		suggestions << Suggestion{
			message_id: 'add-await'
			fix:        fix_replace_range(t.nodes[expression].start, t.nodes[expression].end, text)
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'identifier'
		data:        {
			'name': unpromises_name(t, callee)
		}
		suggestions: suggestions
	}
}

// unptla_should_ignore ports shouldIgnoreCallExpression.
fn unptla_should_ignore(t &estree.EsTree, node int) bool {
	return !unptla_is_top_level(t, node) || unc_is_call_value_discarded_with_void(t, node)
		|| unptla_is_promise_method_object(t, node) || unptla_is_await_argument(t, node)
		|| unptla_is_declarator_initializer(t, node) || unptla_is_assignment_value(t, node)
		|| unptla_is_in_promise_methods(t, node)
}

// unptla_is_top_level ports isTopLevelCallExpression.
fn unptla_is_top_level(t &estree.EsTree, node int) bool {
	mut ancestor := t.nodes[node].parent
	for ancestor >= 0 {
		if unb_is_function(t, ancestor) || t.typ(ancestor) in [.class_declaration, .class_expression] {
			return false
		}
		ancestor = t.nodes[ancestor].parent
	}
	return true
}

// unptla_is_promise_method_object ports isPromiseMethodCalleeObject.
fn unptla_is_promise_method_object(t &estree.EsTree, from int) bool {
	node := un_outermost_chain_and_ts_expression(t, from)
	member := t.nodes[node].parent
	if !un_is_member(t, member, properties: unpromises_methods, computed: false)
		|| unpromises_child(t, member, .object) != node {
		return false
	}
	call := t.nodes[member].parent
	return un_is_type(t, call, .call_expression) && unpromises_child(t, call, .callee) == member
}

fn unptla_is_schema_identifier(t &estree.EsTree, node int) bool {
	name := unpromises_name(t, node)
	return name == 'schema' || name.ends_with('Schema')
}

struct UnptlaMember {
	name   string
	called bool
}

// unptla_is_schema_catch_object ports getSchemaCatchChain and isSchemaCatchObject.
fn unptla_is_schema_catch_object(t &estree.EsTree, from int) bool {
	mut expression := from
	mut members := []UnptlaMember{}
	mut called := false
	for expression >= 0 {
		match t.typ(expression) {
			.chain_expression {
				expression = unpromises_child(t, expression, .expression)
			}
			.call_expression {
				expression = unpromises_child(t, expression, .callee)
				called = true
			}
			.member_expression {
				property := unpromises_child(t, expression, .property)
				name := unpromises_name(t, property)
				if unpromises_flag(t, expression, .computed) || !un_is_type(t, property, .identifier)
					|| name in unptla_unsupported_schema_methods || name.ends_with('Async')
					|| (called && name == 'coerce') {
					return false
				}
				members << UnptlaMember{name, called}
				expression = unpromises_child(t, expression, .object)
				called = false
			}
			else {
				break
			}
		}
	}
	if unptla_is_schema_identifier(t, expression) {
		return members.all(it.called && it.name in unptla_schema_methods)
	}
	if unpromises_name(t, expression) != 'z' || members.len == 0
		|| !(called || members.any(it.called)) {
		return false
	}
	// Uncalled namespace properties must be next to the root, before any method calls.
	mut uncalled := false
	for member in members {
		uncalled = uncalled || !member.called
		if uncalled && (member.called || member.name != 'coerce') {
			return false
		}
	}
	return true
}

// unptla_is_non_promise_catch_object ports isNonPromiseCatchObject.
fn unptla_is_non_promise_catch_object(t &estree.EsTree, node int) bool {
	return unpromises_name(t, node) == 'Effect' || unptla_is_schema_catch_object(t, node)
}

// unptla_is_await_argument ports isAwaitExpressionArgument.
fn unptla_is_await_argument(t &estree.EsTree, from int) bool {
	parent := t.nodes[un_outermost_chain_and_ts_expression(t, from)].parent
	return un_is_type(t, parent, .await_expression)
}

// unptla_is_declarator_initializer ports isVariableDeclaratorInitializer.
fn unptla_is_declarator_initializer(t &estree.EsTree, from int) bool {
	node := un_outermost_chain_and_ts_expression(t, from)
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .variable_declarator) && unpromises_child(t, parent, .init) == node
}

// unptla_is_assignment_value ports isPromiseAssignmentValue.
fn unptla_is_assignment_value(t &estree.EsTree, from int) bool {
	node := un_outermost_chain_and_ts_expression(t, from)
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .assignment_expression)
		&& unpromises_child(t, parent, .right) == node
		&& t.string_of(parent, .operator) or { '' } in ['=', '??=', '||=', '&&=']
}

// unptla_is_array_element_wrapper ports isArrayElementWrapper.
fn unptla_is_array_element_wrapper(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.chain_expression {
			true
		}
		.conditional_expression {
			unpromises_child(t, parent, .test) != node
		}
		.logical_expression {
			// Not `??`.
			un_is_logical(t, parent) && (unpromises_child(t, parent, .right) == node
				|| t.string_of(parent, .operator) or { '' } != '&&')
		}
		else {
			false
		}
	}
}

// unptla_is_in_promise_methods ports isInPromiseMethods: `Promise.{all,allSettled,any,race}([foo()])`.
fn unptla_is_in_promise_methods(t &estree.EsTree, node int) bool {
	mut expression := node
	for unptla_is_array_element_wrapper(t, expression) {
		expression = t.nodes[expression].parent
	}
	array := t.nodes[expression].parent
	if !un_is_type(t, array, .array_expression) {
		return false
	}
	call := t.nodes[array].parent
	return un_is_method_call(t, call,
		objects:          ['Promise']
		methods:          ['all', 'allSettled', 'any', 'race']
		arguments_length: 1
	) && unpromises_list(t, call, .arguments)[0] == array
}

// unptla_is_left_of_exponentiation ports isLeftOperandOfExponentiation: `await` is a unary expression,
// which the grammar forbids as the left operand of `**`.
fn (c &Checker) unptla_is_left_of_exponentiation(ctx &UnCtx, node int) bool {
	t := ctx.t
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .binary_expression)
		&& t.string_of(parent, .operator) or { '' } == '**'
		&& unpromises_child(t, parent, .left) == node && !c.un_is_parenthesized(t, ctx.tokens, node)
}

// unptla_is_chain_object ports isChainObject.
fn (c &Checker) unptla_is_chain_object(ctx &UnCtx, node int) bool {
	t := ctx.t
	parent := t.nodes[node].parent
	if parent < 0 || c.un_is_parenthesized(t, ctx.tokens, node) {
		return false
	}
	return match t.typ(parent) {
		.member_expression { unpromises_child(t, parent, .object) == node }
		.call_expression { unpromises_child(t, parent, .callee) == node }
		.tagged_template_expression { unpromises_child(t, parent, .tag) == node }
		else { false }
	}
}
