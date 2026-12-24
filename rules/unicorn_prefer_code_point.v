module rules

import estree
import math
import time

// Port of the `unicorn/prefer-code-point` rule of eslint-plugin-unicorn 79.0.0 (it has no
// options), with its suggestions.

const upcp_messages = {
	'error/charCodeAt':         'Prefer `String#codePointAt()` over `String#charCodeAt()`.'
	'error/fromCharCode':       'Prefer `String.fromCodePoint()` over `String.fromCharCode()`.'
	'suggestion/codePointAt':   'Use `String#codePointAt()`.'
	'suggestion/fromCodePoint': 'Use `String.fromCodePoint()`.'
}

fn (mut c Checker) lint_unicorn_prefer_code_point(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.call_expression {
				stats.checked++
				if un_is_method_call(t, node, methods: ['charCodeAt'], optional_call: false) {
					property := t.node(t.node(node, .callee) or { continue }, .property) or { continue }
					findings << c.upcp_problem(t, property, 'codePointAt', !upcp_is_result_used_numerically(t,
						node))
				}
			}
			.member_expression {
				stats.checked++
				if un_is_member(t, node,
					objects:    ['String']
					properties: ['fromCharCode']
					optional:   false
				) {
					property := t.node(node, .property) or { continue }
					// `fromCharCode()` wraps and truncates numbers, while `fromCodePoint()` throws for
					// invalid code points.
					callee := unb_outermost_ts(t, node)
					parent := t.nodes[callee].parent
					mut would_throw := false
					if un_is_type(t, parent, .call_expression)
						&& (t.node(parent, .callee) or { -1 }) == callee {
						for argument in t.list(parent, .arguments) or { []int{} } {
							if c.upcp_is_invalid_code_point(mut ctx, argument) {
								would_throw = true
								break
							}
						}
					}
					findings << c.upcp_problem(t, property, 'fromCodePoint', !would_throw)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) upcp_problem(t &estree.EsTree, node int, replacement string, has_suggestion bool) Finding {
	return Finding{
		stmt:        c.es_tree_position(t, node)
		message_id:  'error/${t.string_of(node, .name) or { '' }}'
		suggestions: if has_suggestion {
			[
				Suggestion{
					message_id: 'suggestion/${replacement}'
					fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, replacement)
				},
			]
		} else {
			[]Suggestion{}
		}
	}
}

// upcp_is_invalid_code_point ports isInvalidCodePoint.
fn (mut c Checker) upcp_is_invalid_code_point(mut ctx UnCtx, node int) bool {
	result := c.un_static_value_if_no_side_effects(mut ctx, node) or { return false }
	if !unc_is_comparable_static_value(result.value) {
		return false
	}
	if result.value.kind in [.bigint_, .symbol_] {
		return true
	}
	code_point := stv_to_number(result.value) or { return false }
	return code_point != code_point || code_point != math.floor(code_point) || code_point < 0
		|| code_point > 0x10FFFF
}

// upcp_numeric_context_node ports getNumericContextNode: the node with the chains, logical
// expressions, TypeScript wrappers and branches of a conditional around it.
fn upcp_numeric_context_node(t &estree.EsTree, node int) int {
	mut current := node
	for {
		parent := t.nodes[current].parent
		if parent < 0 {
			return current
		}
		if t.typ(parent) in [.chain_expression, .logical_expression] || unb_is_ts_wrapper(t, parent) {
			current = parent
			continue
		}
		if t.typ(parent) == .conditional_expression && (t.node(parent, .consequent) or { -1 } == current
			|| t.node(parent, .alternate) or { -1 } == current) {
			current = parent
			continue
		}
		return current
	}
	return current
}

// upcp_is_result_used_numerically ports isResultUsedNumerically: `codePointAt` is not a safe
// rename when the value is used as a number (a string hash in a loop over `length` would visit
// the trailing surrogate too), so there is no suggestion then.
fn upcp_is_result_used_numerically(t &estree.EsTree, node int) bool {
	current := upcp_numeric_context_node(t, node)
	parent := t.nodes[current].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.binary_expression {
			unb_arithmetic_or_bitwise_operator(t, parent) != ''
		}
		.unary_expression {
			(t.string_of(parent, .operator) or { '' }) in ['+', '-', '~']
		}
		// Compound assignment (`hash += …`); `=`, `&&=`, `||=` and `??=` are not numeric.
		.assignment_expression {
			t.node(parent, .right) or { -1 } == current
				&& unb_arithmetic_or_bitwise_operator(t, parent) != ''
		}
		else {
			false
		}
	}
}
