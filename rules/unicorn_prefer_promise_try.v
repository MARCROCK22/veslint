module rules

import estree
import time
import treesitter { node_end, node_start }

// Port of the `unicorn/prefer-promise-try` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix.

const unppt_messages = {
	'prefer-promise-try': 'Prefer `Promise.try()` over promise-wrapping boilerplate.'
}

fn (mut c Checker) lint_unicorn_prefer_promise_try(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .call_expression {
			stats.checked++
			if c.unppt_is_resolve_then_call(root, t, node) {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'prefer-promise-try'
				}
			}
			continue
		}
		if t.typ(node) != .new_expression {
			continue
		}
		stats.checked++
		if !un_is_new(t, node, names: ['Promise'], arguments_length: 1)
			|| !c.unb_is_global_identifier(root, t, unpromises_child(t, node, .callee)) {
			continue
		}
		executor := unpromises_list(t, node, .arguments)[0]
		resolved := c.unppt_resolved_call(root, t, executor)
		if resolved < 0 {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-promise-try'
		}
		fixes := c.unppt_fixes(t, tokens, node, executor, resolved)
		if fixes.len > 0 {
			has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
			finding = Finding{
				...finding
				has_fix: has_fix
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unppt_is_part_of_new_callee ports isPartOfNewExpressionCallee: also through parentheses.
fn unppt_is_part_of_new_callee(t &estree.EsTree, from int) bool {
	mut node := from
	mut parent := t.nodes[node].parent
	for (un_is_type(t, parent, .member_expression) && unpromises_child(t, parent, .object) == node)
		|| (un_is_ts_expression_wrapper(t, parent)
			&& unpromises_child(t, parent, .expression) == node) {
		node = parent
		parent = t.nodes[node].parent
	}
	return un_is_type(t, parent, .new_expression) && unpromises_child(t, parent, .callee) == node
}

// unppt_fixes ports getFix.
fn (c &Checker) unppt_fixes(t &estree.EsTree, tokens &SourceTokens, node int, executor int, resolved int) []Fix {
	params := unpromises_list(t, executor, .params)
	// The static method has different type parameters and returns `Promise<Awaited<T>>`.
	if unb_has_type_arguments(t, node) || t.node(params[0], .type_annotation) != none
		|| t.node(executor, .return_type) != none || t.node(executor, .type_parameters) != none
		|| unppt_is_part_of_new_callee(t, node) {
		return []
	}
	text := 'Promise.try(() => ${c.unc_concise_arrow_body_text(t, tokens, resolved)})'
	if start, end := c.unpromises_svelte_parentheses(t, tokens, node) {
		return if c.svelte.doc.comments.any(it.start >= start && it.end <= end) {
			[]Fix{}
		} else {
			[fix_replace_range(start, end, text)]
		}
	}
	start, end := c.un_parenthesized_range(t, tokens, node)
	if un_has_comment_in_range(tokens, start, end) {
		return []
	}
	mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
	fixes << fix_replace_range(start, end, text)
	return fixes
}

// unppt_resolved_call ports getResolvedCallExpression: the value the executor resolves with, or -1.
fn (mut c Checker) unppt_resolved_call(root C.vt_node, t &estree.EsTree, executor int) int {
	if t.typ(executor) != .arrow_function_expression || unpromises_flag(t, executor, .async)
		|| unpromises_flag(t, executor, .generator) {
		return -1
	}
	params := unpromises_list(t, executor, .params)
	if params.len != 1 || t.typ(params[0]) != .identifier {
		return -1
	}
	expression := un_function_only_expression(t, executor)
	if !un_is_call(t, expression, arguments_length: 1, optional: false)
		|| !un_is_type(t, unpromises_child(t, expression, .callee), .identifier)
		|| unpromises_name(t, unpromises_child(t, expression, .callee)) != unpromises_name(t, params[0]) {
		return -1
	}
	resolved := unpromises_list(t, expression, .arguments)[0]
	if !un_is_type(t, un_unwrap_chain_and_ts_expression(t, resolved), .call_expression) {
		return -1
	}
	// Direct eval can read the executor parameter without a static reference.
	v := c.unb_find_variable(root, t, params[0])
	if v < 0 || unc_has_direct_eval(t, resolved) {
		return -1
	}
	tree := c.scope_tree(root)
	for r in tree.variables[v].references {
		identifier := tree.references[r].identifier
		if node_start(identifier) >= t.nodes[resolved].start
			&& node_end(identifier) <= t.nodes[resolved].end {
			return -1
		}
	}
	return resolved
}

// unppt_is_resolve_then_call ports isPromiseResolveThenCall: `Promise.resolve().then(callback)`.
fn (mut c Checker) unppt_is_resolve_then_call(root C.vt_node, t &estree.EsTree, node int) bool {
	if !un_is_method_call(t, node,
		methods:          ['then']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	) {
		return false
	}
	resolve := unpromises_child(t, unpromises_child(t, node, .callee), .object)
	if !un_is_method_call(t, resolve,
		objects:          ['Promise']
		methods:          ['resolve']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	)
		|| !c.unb_is_global_identifier(root, t, unpromises_child(t, unpromises_child(t, resolve, .callee), .object)) {
		return false
	}
	callback := un_unwrap_ts_expression(t, unpromises_list(t, node, .arguments)[0])
	return match t.typ(callback) {
		.arrow_function_expression, .function_expression, .member_expression { true }
		.identifier { unpromises_name(t, callback) != 'undefined' }
		else { false }
	}
}
