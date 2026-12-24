module rules

import estree
import time

// Port of the `unicorn/prefer-native-coercion-functions` rule of eslint-plugin-unicorn 79.0.0 (it
// has no options), with its fix and its suggestion.

const upncf_messages = {
	'prefer-native-coercion-functions':            '{{functionNameWithKind}} is equivalent to `{{replacementFunction}}`. Use `{{replacementFunction}}` directly.'
	'prefer-native-coercion-functions/suggestion': 'Replace with `{{replacementFunction}}`.'
}

const upncf_coercions = ['String', 'Number', 'BigInt', 'Boolean', 'Symbol']
const upncf_array_value_callbacks = ['map', 'flatMap', 'forEach', 'every', 'filter', 'find', 'findLast',
	'findIndex', 'findLastIndex', 'some']

fn upncf_name(t &estree.EsTree, node int) string {
	return t.string_of(node, .name) or { '' }
}

// upncf_coercion_call ports isNativeCoercionFunctionCall: `String(v)` of the global `String`, with
// the parameter first.
fn (mut c Checker) upncf_coercion_call(root C.vt_node, t &estree.EsTree, node int, parameter string) bool {
	if node < 0 || t.typ(node) != .call_expression || (t.flag(node, .optional) or { false }) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	args := t.list(node, .arguments) or { return false }
	return t.typ(callee) == .identifier && upncf_name(t, callee) in upncf_coercions && args.len > 0
		&& t.typ(args[0]) == .identifier && upncf_name(t, args[0]) == parameter
		&& c.unb_is_global_identifier(root, t, callee)
}

// upncf_identity ports isIdentityFunction: `v => v` or `function (v) {return v;}`. TypeScript
// wrappers can affect narrowing in methods with type predicate overloads.
fn upncf_identity(t &estree.EsTree, node int, parameter string, method string) bool {
	mut returned := un_function_return_expression(t, node)
	if returned >= 0 && method !in unc_methods_with_type_predicates {
		returned = un_unwrap_ts_expression(t, returned)
	}
	return returned >= 0 && t.typ(returned) == .identifier && upncf_name(t, returned) == parameter
}

// upncf_needs_semicolon_after ports needsSemicolonAfter: the replacement ends with a bare
// identifier, which a `(`, `[`, `+`, `-`, regular expression or template that ASI separated from
// the function would continue.
fn (c &Checker) upncf_needs_semicolon_after(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	next := tokens.after(t.nodes[node].end, false) or { return false }
	return next.start >= t.nodes[t.nodes[node].parent].end
		&& (c.token_text(next) in ['(', '[', '+', '-']
			|| next.kind in [.regular_expression, .template])
}

// upncf_array_identity ports isArrayIdentityCallback: the identity as the first argument of
// `every`, `filter`, `find`…
fn upncf_array_identity(t &estree.EsTree, node int, parameter string) bool {
	call := t.nodes[node].parent
	if t.typ(call) != .call_expression || (t.flag(call, .optional) or { false }) {
		return false
	}
	args := t.list(call, .arguments) or { return false }
	if args.len == 0 || args[0] != node {
		return false
	}
	callee := t.node(call, .callee) or { return false }
	if t.typ(callee) != .member_expression || (t.flag(callee, .computed) or { false })
		|| (t.flag(callee, .optional) or { false }) {
		return false
	}
	property := t.node(callee, .property) or { return false }
	return t.typ(property) == .identifier
		&& upncf_name(t, property) in unc_array_predicate_methods
		&& upncf_identity(t, node, parameter, upncf_name(t, property))
}

// upncf_receives_argument ports receivesArgument: `(v => String(v))(x)`.
fn upncf_receives_argument(t &estree.EsTree, node int) bool {
	call := t.nodes[node].parent
	if t.typ(call) != .call_expression || (t.node(call, .callee) or { -1 }) != node {
		return false
	}
	args := t.list(call, .arguments) or { return false }
	return args.len > 0 && t.typ(args[0]) != .spread_element
}

// upncf_receives_array_value ports receivesArrayValue: the callback of a method of an array, which
// always gives it the element.
fn (mut c Checker) upncf_receives_array_value(mut ctx UnCtx, node int) bool {
	t := ctx.t
	call := t.nodes[node].parent
	if !un_is_method_call(t, call,
		methods:         upncf_array_value_callbacks
		optional_call:   false
		optional_member: false
	) {
		return false
	}
	args := t.list(call, .arguments) or { return false }
	callee := t.node(call, .callee) or { return false }
	return args.len > 0 && args[0] == node
		&& c.un_is_indexed_collection(mut ctx, t.node(callee, .object) or { return false })
		&& !c.unc_has_custom_method_signatures(t, call, mut ctx.types)
}

// upncf_has_explicit_type_context ports hasExplicitTypeContext: JSDoc or a type assertion gives the
// function, or the literal it is in, its signature.
fn (mut c Checker) upncf_has_explicit_type_context(t &estree.EsTree, tokens &SourceTokens, from int) bool {
	if c.unb_has_function_jsdoc_comment(t, tokens, from) {
		return true
	}
	mut node := from
	for un_outermost_ts_expression(t, node) == node {
		parent := t.nodes[node].parent
		if t.typ(parent) == .array_expression {
			node = parent
		} else if t.typ(parent) == .property && (t.node(parent, .value) or { -1 }) == node
			&& t.typ(t.nodes[parent].parent) == .object_expression {
			node = t.nodes[parent].parent
		} else {
			return false
		}
		if c.unb_has_jsdoc_expression_type(t, tokens, node) {
			return true
		}
	}
	return true
}

// upncf_is_boolean_declared tells whether a definition of the file has the name `Boolean`: a
// type-only import can also block its use as a value.
fn (mut c Checker) upncf_is_boolean_declared(root C.vt_node, t &estree.EsTree, node int) bool {
	tree := c.scope_tree(root)
	v := tree.find_variable(c.unb_scope_of(root, t, t.nodes[node].parent), 'Boolean', -1)
	return v >= 0 && tree.variables[v].defs.len > 0
}

// upncf_type_predicate ports isTypeScriptTypePredicateFunction: `(v): v is T => …`.
fn upncf_type_predicate(t &estree.EsTree, node int) bool {
	return_type := t.node(node, .return_type) or { return false }
	inner := t.node(return_type, .type_annotation) or { return false }
	return t.typ(return_type) == .ts_type_annotation && t.typ(inner) == .ts_type_predicate
}

fn (mut c Checker) lint_unicorn_prefer_native_coercion_functions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.function_declaration, .function_expression, .arrow_function_expression] {
			continue
		}
		stats.checked++
		params := t.list(node, .params) or { continue }
		if (t.flag(node, .async) or { false }) || (t.flag(node, .generator) or { false })
			|| upncf_type_predicate(t, node) || params.len == 0 || t.typ(params[0]) != .identifier {
			continue
		}
		parent := t.nodes[node].parent
		kind := t.string_of(parent, .kind) or { '' }
		if ((t.typ(parent) == .method_definition && kind in ['constructor', 'set'])
			|| (t.typ(parent) == .property && kind == 'set'))
			&& t.node(parent, .value) or { -1 } == node {
			continue
		}
		parameter := upncf_name(t, params[0])
		mut replacement := ''
		mut fixes := ?[]Fix(none)
		if upncf_array_identity(t, node, parameter)
			&& !c.upncf_has_explicit_type_context(t, tokens, node)
			&& !c.upncf_is_boolean_declared(root, t, node) {
			replacement = 'Boolean'
			fixes = [fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'Boolean')]
		} else {
			// `v => String(v)`
			returned := un_function_return_expression(t, node)
			call := un_unwrap_ts_expression(t, returned)
			// Replacing the wrapper can discard its declared signature.
			if !c.upncf_coercion_call(root, t, call, parameter)
				|| t.node(params[0], .type_annotation) != none
				|| (t.flag(params[0], .optional) or { false })
				|| t.node(node, .return_type) != none || t.node(node, .type_parameters) != none
				|| unb_has_type_assertion(t, returned)
				|| c.upncf_has_explicit_type_context(t, tokens, node) {
				continue
			}
			replacement = upncf_name(t, t.node(call, .callee) or { continue })
			// `String` and `Number` distinguish an omitted argument from the explicit `undefined` that
			// a wrapper passes.
			if typ != .function_declaration && (t.list(call, .arguments) or { []int{} }).len == 1
				&& (replacement !in ['String', 'Number'] || upncf_receives_argument(t, node)
					|| c.upncf_receives_array_value(mut ctx, node)) {
				mut text := replacement
				if t.typ(parent) == .property && (t.flag(parent, .method) or { false })
					&& t.node(parent, .value) or { -1 } == node {
					text = ': ${text}'
				} else if t.typ(parent) == .method_definition {
					text = ' = ${text};'
				} else if c.upncf_needs_semicolon_after(t, tokens, node) {
					text += ';'
				}
				mut list := [fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)]
				list << c.un_fix_space_around_keyword(t, tokens, node)
				fixes = list
			}
		}
		// Passing `Boolean` directly can select a custom overload that an inline callback does not match.
		if replacement == 'Boolean' && unc_array_predicate_method(t, node) != none
			&& c.unc_has_custom_method_signatures(t, parent, mut ctx.types) {
			continue
		}
		data := {
			'functionNameWithKind': c.un_function_name_with_kind(t, node)
			'replacementFunction':  replacement
		}
		mut finding := Finding{
			stmt:       c.un_function_head_location(t, node)
			message_id: 'prefer-native-coercion-functions'
			data:       data
		}
		is_delete := t.typ(parent) == .unary_expression
			&& (t.string_of(parent, .operator) or { '' }) == 'delete'
		// No fix with comments, which would have no place, or with more parameters.
		if list := fixes {
			if !is_delete && params.len == 1
				&& tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len == 0 {
				has_fix, fix := c.merge_fixes(list)!
				if t.typ(parent) == .method_definition {
					// A class field is not on the prototype: only a suggestion.
					finding = Finding{
						...finding
						suggestions: [
							Suggestion{
								message_id: 'prefer-native-coercion-functions/suggestion'
								data:       data
								fix:        fix
							},
						]
					}
				} else {
					finding = Finding{
						...finding
						has_fix: has_fix
						fix:     fix
					}
				}
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
