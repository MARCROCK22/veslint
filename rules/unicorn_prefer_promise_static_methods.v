module rules

import estree
import time

// Port of the `unicorn/prefer-promise-static-methods` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unpps_messages = {
	'resolve': 'Prefer `Promise.resolve()` over a trivial `new Promise()`.'
	'reject':  'Prefer `Promise.reject()` over a trivial `new Promise()`.'
}

fn (mut c Checker) lint_unicorn_prefer_promise_static_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .new_expression {
			continue
		}
		stats.checked++
		if !un_is_new(t, node, names: ['Promise'], arguments_length: 1)
			|| !c.unb_is_global_identifier(root, t, unpromises_child(t, node, .callee)) {
			continue
		}
		executor := unpromises_list(t, node, .arguments)[0]
		if !unpps_is_supported_executor(t, executor) {
			continue
		}
		params := unpromises_list(t, executor, .params)
		call := un_function_only_expression(t, executor)
		method := unpps_method(t, call, params) or { continue }
		arguments := unpromises_list(t, call, .arguments)
		value := if arguments.len > 0 { arguments[0] } else { -1 }
		if value >= 0 && !unpps_is_usable_value(t, value, executor, params) {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: method
		}
		if text := c.unpps_replacement(mut ctx, node, executor, value, method) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpps_is_supported_executor ports isSupportedExecutor.
fn unpps_is_supported_executor(t &estree.EsTree, executor int) bool {
	if t.typ(executor) !in [.arrow_function_expression, .function_expression]
		|| unpromises_flag(t, executor, .async) || unpromises_flag(t, executor, .generator) {
		return false
	}
	params := unpromises_list(t, executor, .params)
	return params.len in [1, 2]
		&& params.all(t.typ(it) == .identifier && unpromises_name(t, it) != 'this')
		&& (params.len == 1 || unpromises_name(t, params[0]) != unpromises_name(t, params[1]))
}

// unpps_method ports getMethod.
fn unpps_method(t &estree.EsTree, call int, params []int) ?string {
	if !un_is_call(t, call, maximum_arguments: 1, optional: false) {
		return none
	}
	callee := t.node(call, .callee)?
	if t.typ(callee) != .identifier {
		return none
	}
	name := unpromises_name(t, callee)
	if name == unpromises_name(t, params[0]) {
		return 'resolve'
	}
	return if params.len == 2 && name == unpromises_name(t, params[1]) { 'reject' } else { none }
}

// unpps_is_usable_value: a simple value (isSimpleValue) that does not name anything of the executor.
fn unpps_is_usable_value(t &estree.EsTree, value int, executor int, params []int) bool {
	match t.typ(value) {
		.literal {
			return true
		}
		.template_literal {
			return unpromises_list(t, value, .expressions).len == 0
		}
		.identifier {
			name := unpromises_name(t, value)
			return !(name == 'arguments' && t.typ(executor) == .function_expression)
				&& unpromises_name(t, unpromises_child(t, executor, .id)) != name
				&& !params.any(unpromises_name(t, it) == name)
		}
		else {
			return false
		}
	}
}

// unpps_replacement ports getFix.
fn (mut c Checker) unpps_replacement(mut ctx UnCtx, node int, executor int, value int, method string) ?string {
	t := ctx.t
	if unpromises_list(t, executor, .params).any(t.node(it, .type_annotation) != none)
		|| t.node(executor, .return_type) != none || t.node(executor, .type_parameters) != none {
		return none
	}
	// `Promise.resolve(existingPromise)` can return that promise directly, unlike the executor form.
	if method == 'resolve' && (unb_has_type_arguments(t, node) || (un_is_type(t, value, .identifier)
		&& c.un_static_value_for_control_flow(mut ctx, value) == none)) {
		return none
	}
	preserved := if value >= 0 { [un_range(t, value)] } else { []UnRange{} }
	if un_would_remove_comments(ctx.tokens, t.nodes[node].start, t.nodes[node].end, preserved) {
		return none
	}
	value_text := if value >= 0 { c.un_text(t, value) } else { '' }
	text := 'Promise.${method}${c.unc_type_arguments_text(t, node)}(${value_text})'
	return if c.un_is_in_unparenthesized_new_callee(t, ctx.tokens, node) {
		'(${text})'
	} else {
		text
	}
}
