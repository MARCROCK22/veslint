module rules

import estree
import time

// Port of the `unicorn/prefer-number-is-safe-integer` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const upnsi_messages = {
	'prefer-number-is-safe-integer/error':                    'Prefer `Number.isSafeInteger()` over `Number.isInteger()`.'
	'prefer-number-is-safe-integer/suggestion':               'Replace `Number.isInteger()` with `Number.isSafeInteger()`.'
	'prefer-number-is-safe-integer/integer-check-error':      'Prefer `Number.isSafeInteger()` over this integer check.'
	'prefer-number-is-safe-integer/integer-check-suggestion': 'Replace this integer check with `Number.isSafeInteger()`.'
}

fn (mut c Checker) lint_unicorn_prefer_number_is_safe_integer(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		mut argument := -1
		match t.typ(node) {
			.call_expression {
				stats.checked++
				if upnsi_is_plain_method_call(t, node, ['Number'], ['isInteger'], -1)
					&& c.upnsi_has_global_object(root, t, node) {
					property := unternary_node(t, unternary_node(t, node, .callee), .property)
					findings << Finding{
						stmt:        c.es_tree_position(t, property)
						message_id:  'prefer-number-is-safe-integer/error'
						suggestions: [
							Suggestion{
								message_id: 'prefer-number-is-safe-integer/suggestion'
								fix:        fix_replace_range(t.nodes[property].start, t.nodes[property].end,
									'isSafeInteger')
							},
						]
					}
					continue
				}
				// getLodashIntegerCheckArgument
				if upnsi_is_plain_method_call(t, node, ['_', 'lodash', 'underscore'], [
					'isInteger',
					'isSafeInteger',
				], 1) {
					argument = unternary_arguments(t, node)[0]
				}
			}
			.binary_expression {
				stats.checked++
				if unternary_operator(t, node) != '===' {
					continue
				}
				argument = upnsi_modulo_argument(t, node)
				if argument < 0 {
					argument = c.upnsi_math_argument(root, t, node)
				}
			}
			else {}
		}
		if argument < 0 || !c.upnsi_is_number_available(root, t, node) {
			continue
		}
		findings << c.upnsi_integer_check_problem(t, tokens, node, argument)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// upnsi_is_plain_method_call: `object.method(…)`, neither optional nor computed.
fn upnsi_is_plain_method_call(t &estree.EsTree, node int, objects []string, methods []string, arguments_length int) bool {
	return un_is_method_call(t, node,
		objects:          objects
		methods:          methods
		arguments_length: arguments_length
		optional_call:    false
		optional_member:  false
		computed:         false
	)
}

// upnsi_has_global_object: `sourceCode.isGlobalReference(node.callee.object)`.
fn (mut c Checker) upnsi_has_global_object(root C.vt_node, t &estree.EsTree, call int) bool {
	object := unternary_node(t, unternary_node(t, call, .callee), .object)
	return c.es_is_global_reference(root, t.ts_node(object) or { return false })
}

// upnsi_is_number_available ports isGlobalNumberAvailable.
fn (mut c Checker) upnsi_is_number_available(root C.vt_node, t &estree.EsTree, node int) bool {
	ts := t.ts_node(node) or { return false }
	tree := c.scope_tree(root)
	v := tree.find_variable(tree.get_scope(ts), 'Number', t.nodes[node].start)
	return v < 0 || (tree.variables[v].scope == tree.global_scope()
		&& tree.variables[v].defs.len == 0)
}

// upnsi_modulo_argument ports getModuloIntegerCheckArgument: the value of `value % 1 === 0`, -1 for
// none.
fn upnsi_modulo_argument(t &estree.EsTree, node int) int {
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	mut modulo := -1
	if unb_is_number_literal_of(t, right, 0) {
		modulo = left
	} else if unb_is_number_literal_of(t, left, 0) {
		modulo = right
	}
	if un_is_type(t, modulo, .binary_expression) && unternary_operator(t, modulo) == '%'
		&& unb_is_number_literal_of(t, unternary_node(t, modulo, .right), 1) {
		return unternary_node(t, modulo, .left)
	}
	return -1
}

// upnsi_math_argument ports getMathComparisonIntegerCheckArgument: the value of
// `Math.floor(value) === value`, -1 for none.
fn (mut c Checker) upnsi_math_argument(root C.vt_node, t &estree.EsTree, node int) int {
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	for pair in [[left, right], [right, left]] {
		if upnsi_is_plain_method_call(t, pair[0], ['Math'], ['floor', 'trunc'], 1)
			&& c.upnsi_has_global_object(root, t, pair[0]) {
			argument := unternary_arguments(t, pair[0])[0]
			if c.unb_is_same_reference(t, argument, pair[1]) {
				return argument
			}
		}
	}
	return -1
}

// upnsi_integer_check_problem ports createIntegerCheckProblem.
fn (c &Checker) upnsi_integer_check_problem(t &estree.EsTree, tokens &SourceTokens, node int, argument int) !Finding {
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-number-is-safe-integer/integer-check-error'
	}
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		unb_node_range(t, argument),
	], false) {
		return finding
	}
	mut fixes := [
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'Number.isSafeInteger(${c.unb_call_argument_text(t, tokens, argument)})'),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	_, suggestion := c.suggestion('prefer-number-is-safe-integer/integer-check-suggestion',
		{}, fixes)!
	return Finding{
		...finding
		suggestions: [suggestion]
	}
}
