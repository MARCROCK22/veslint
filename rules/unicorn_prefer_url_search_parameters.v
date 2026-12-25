module rules

import estree
import time

// Port of the `unicorn/prefer-url-search-parameters` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion. Like unicorn's, it reads types when the parser has a program.

const upusp_messages = {
	'prefer-url-search-parameters/error':      'Prefer `URLSearchParams` over manually splitting query strings.'
	'prefer-url-search-parameters/suggestion': 'Use `{{replacement}}`.'
}

fn (mut c Checker) lint_unicorn_prefer_url_search_parameters(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.call_expression {
				stats.checked++
				if un_is_method_call(t, node,
					objects:          ['Object']
					methods:          ['fromEntries']
					arguments_length: 1
					computed:         false
					optional_call:    false
					optional_member:  false
				) && c.unc_is_global_name_available(root, t, 'Object', node) {
					if finding := c.upusp_wrapper_problem(mut ctx, node, false) {
						findings << finding
						continue
					}
				}
				if upusp_is_wrapped(t, node) {
					continue
				}
				query := c.upusp_query(mut ctx, node)
				if query >= 0 {
					findings << c.upusp_problem(ctx, node, query, c.upusp_text(ctx, query), []) or {
						continue
					}
				}
			}
			.new_expression {
				stats.checked++
				if un_is_new(t, node, names: ['Map'], arguments_length: 1)
					&& c.unc_is_global_name_available(root, t, 'Map', node) {
					findings << c.upusp_wrapper_problem(mut ctx, node, false) or { continue }
				} else if un_is_new(t, node, names: ['URLSearchParams'], arguments_length: 1) {
					findings << c.upusp_wrapper_problem(mut ctx, node, true) or { continue }
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upusp_query ports getManualSearchParametersPipeline: the query of
// `query.split('&').map(pair => pair.split('='))`, -1 for another expression.
fn (mut c Checker) upusp_query(mut ctx UnCtx, from int) int {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if !un_is_method_call(t, node,
		methods:          ['map']
		arguments_length: 1
		computed:         false
		optional_call:    false
		optional_member:  false
	) || unb_has_type_arguments(t, node) {
		return -1
	}
	receiver := t.node(t.node(node, .callee) or { return -1 }, .object) or { return -1 }
	split := un_unwrap_ts_expression(t, receiver)
	if !un_is_method_call(t, split,
		methods:          ['split']
		arguments_length: 1
		computed:         false
		optional_call:    false
		optional_member:  false
	) || !upusp_is_string(t, (t.list(split, .arguments) or { return -1 })[0], '&') {
		return -1
	}
	query := t.node(t.node(split, .callee) or { return -1 }, .object) or { return -1 }
	if c.un_is_known_non_string(mut ctx, query) {
		return -1
	}
	if value := c.un_static_value_if_no_side_effects(mut ctx, query) {
		if value.value.kind != .string_ {
			return -1
		}
	}
	callback := (t.list(node, .arguments) or { return -1 })[0]
	if t.typ(callback) !in [.arrow_function_expression, .function_expression]
		|| (t.flag(callback, .async) or { false }) || (t.flag(callback, .generator) or { false }) {
		return -1
	}
	params := t.list(callback, .params) or { return -1 }
	if params.len != 1 || t.typ(params[0]) != .identifier {
		return -1
	}
	returned := unb_function_return_expression(t, callback)
	return if returned >= 0 && c.upusp_is_equals_split(mut ctx, returned, params[0]) {
		query
	} else {
		-1
	}
}

// upusp_is_equals_split ports isEqualsSplitCall.
fn (mut c Checker) upusp_is_equals_split(mut ctx UnCtx, from int, parameter int) bool {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if !un_is_method_call(t, node,
		methods:           ['split']
		minimum_arguments: 1
		maximum_arguments: 2
		computed:          false
		optional_call:     false
		optional_member:   false
	) {
		return false
	}
	receiver := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
	arguments := t.list(node, .arguments) or { return false }
	if !upofe_is_same_identifier(t, un_unwrap_ts_expression(t, receiver), parameter)
		|| !upusp_is_string(t, arguments[0], '=') {
		return false
	}
	if arguments.len == 1 {
		return true
	}
	limit := c.un_static_value_if_no_side_effects(mut ctx, arguments[1]) or { return false }
	return limit.value.kind == .number_ && limit.value.number == 2
}

fn upusp_is_string(t &estree.EsTree, node int, value string) bool {
	return (un_static_string_value(t, un_unwrap_ts_expression(t, node)) or { return false }) == value
}

// upusp_is_wrapped ports isWrappedPipeline: the first argument of a call that may be one of the
// wrappers, where the problem is.
fn upusp_is_wrapped(t &estree.EsTree, node int) bool {
	expression := un_outermost_ts_expression(t, node)
	parent := t.nodes[expression].parent
	if parent < 0 || t.typ(parent) !in [.call_expression, .new_expression] {
		return false
	}
	arguments := t.list(parent, .arguments) or { return false }
	if arguments.len != 1 || arguments[0] != expression {
		return false
	}
	if t.typ(parent) == .new_expression {
		return un_is_new(t, parent, names: ['Map', 'URLSearchParams'], arguments_length: 1)
	}
	callee := t.node(parent, .callee) or { return false }
	if t.typ(callee) != .member_expression {
		return false
	}
	object := t.node(callee, .object) or { return false }
	property := t.node(callee, .property) or { return false }
	name := if t.flag(callee, .computed) or { false } {
		un_static_string_value(t, property) or { '' }
	} else if t.typ(property) == .identifier {
		t.string_of(property, .name) or { '' }
	} else {
		''
	}
	return t.typ(object) == .identifier && (t.string_of(object, .name) or { '' }) == 'Object'
		&& name == 'fromEntries'
}

// upusp_wrapper_problem ports getObjectFromEntriesProblem and getNewExpressionProblem: the wrapper with
// another argument, which is the query itself for `new URLSearchParams(…)`.
fn (mut c Checker) upusp_wrapper_problem(mut ctx UnCtx, node int, is_search_params bool) ?Finding {
	t := ctx.t
	argument := (t.list(node, .arguments)?)[0]
	query := c.upusp_query(mut ctx, argument)
	if query < 0 {
		return none
	}
	text := if is_search_params {
		c.unb_call_argument_text(t, ctx.tokens, query)
	} else {
		c.upusp_text(ctx, query)
	}
	range := unb_node_range(t, node)
	start, end := c.un_parenthesized_range(t, ctx.tokens, argument)
	return c.upusp_problem(ctx, node, query, c.src[range.start..start] + text +
		c.src[end..range.end], [UnbRange{range.start, start}, UnbRange{end, range.end}])
}

// upusp_text ports getUrlSearchParametersText.
fn (c &Checker) upusp_text(ctx &UnCtx, query int) string {
	return 'new URLSearchParams(${c.unb_call_argument_text(ctx.t, ctx.tokens, query)})'
}

// upusp_problem ports createProblem: nothing where `URLSearchParams` is another value of the file.
fn (mut c Checker) upusp_problem(ctx &UnCtx, node int, query int, replacement string, preserved []UnbRange) ?Finding {
	t := ctx.t
	if !c.upusp_is_available(ctx, node) {
		return none
	}
	range := unb_node_range(t, node)
	mut ranges := preserved.clone()
	ranges << unb_node_range(t, query)
	mut suggestions := []Suggestion{}
	if !c.unb_would_remove_comments(ctx.tokens, range, ranges, false) {
		suggestions << Suggestion{
			message_id: 'prefer-url-search-parameters/suggestion'
			data:       {
				'replacement': replacement
			}
			fix:        fix_replace_range(range.start, range.end, replacement)
		}
	}
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'prefer-url-search-parameters/error'
		suggestions: suggestions
	}
}

// upusp_is_available ports isUrlSearchParametersAvailable.
fn (mut c Checker) upusp_is_available(ctx &UnCtx, node int) bool {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	mut scope := c.unb_scope_of(ctx.root, t, node)
	for scope >= 0 {
		if v := tree.set_get(scope, 'URLSearchParams') {
			defs := tree.variables[v].defs
			return defs.all(c.unc_is_type_only_definition(t, it))
				|| defs.any(c.upusp_is_import(t, it))
		}
		scope = tree.scopes[scope].upper
	}
	return true
}

// upusp_is_import ports isUrlSearchParametersImport.
fn (mut c Checker) upusp_is_import(t &estree.EsTree, def ScopeDefinition) bool {
	return !c.unc_is_type_only_definition(t, def)
		&& c.unweb_is_url_import_of(t, def, 'URLSearchParams')
}
