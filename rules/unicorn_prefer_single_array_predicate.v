module rules

import estree
import time

// Port of the `unicorn/prefer-single-array-predicate` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unpsap_messages = {
	'prefer-single-array-predicate/error':      'Prefer a single `Array#{{method}}()` with a combined predicate.'
	'prefer-single-array-predicate/suggestion': 'Merge predicates into one `Array#{{method}}()` call.'
}

// predicateBodyTypesRequiringParentheses
const unpsap_parenthesized_types = [estree.NodeType.assignment_expression, .arrow_function_expression,
	.conditional_expression, .sequence_expression, .ts_as_expression, .ts_non_null_expression,
	.ts_satisfies_expression, .ts_type_assertion, .yield_expression]

fn (mut c Checker) lint_unicorn_prefer_single_array_predicate(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .logical_expression {
			continue
		}
		stats.checked++
		operator := unarrays1_operator(t, node)
		if operator !in ['||', '&&'] || !unc_is_outermost_logical(t, node) {
			continue
		}
		method := if operator == '||' { 'some' } else { 'every' }
		calls := un_logical_operands(t, node, operator)
		if calls.any(!c.unpsap_is_predicate_call(mut ctx, it, method)) {
			continue
		}
		object := unarrays1_object(t, calls[0])
		parameter := c.unpsap_parameter_text(t, calls[0])
		if calls.any(!c.un_is_same_reference(t, object, unarrays1_object(t, it))
			|| c.unpsap_parameter_text(t, it) != parameter)
		{
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-single-array-predicate/error'
			data:       {
				'method': method
			}
		}
		if un_would_remove_comments(tokens, t.nodes[node].start, t.nodes[node].end, []UnRange{}) {
			findings << finding
			continue
		}
		mut predicates := []string{}
		for call in calls {
			predicates << c.unpsap_body_text(t, tokens, call, operator)
		}
		callee := c.un_text(t, t.node(calls[0], .callee) or { continue })
		findings << Finding{
			...finding
			suggestions: [
				Suggestion{
					message_id: 'prefer-single-array-predicate/suggestion'
					data:       {
						'method': method
					}
					fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${callee}(${parameter} => ${predicates.join(' ${operator} ')})')
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpsap_is_predicate_call ports getPredicateCall, with getCallbackInformation.
fn (mut c Checker) unpsap_is_predicate_call(mut ctx UnCtx, node int, method string) bool {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          [method]
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || unb_has_type_arguments(t, node) {
		return false
	}
	callback := unarrays1_arguments(t, node)[0]
	if t.typ(callback) != .arrow_function_expression || unarrays1_flag(t, callback, .async)
		|| t.node(callback, .return_type) != none || t.node(callback, .type_parameters) != none
		|| un_is_type(t, t.node(callback, .body) or { return false }, .block_statement) {
		return false
	}
	params := t.list(callback, .params) or { return false }
	// Resolving the receiver type is expensive, so it runs last.
	return params.len == 1 && t.typ(params[0]) == .identifier
		&& !c.un_is_known_non_indexed_collection(mut ctx, unarrays1_object(t, node))
}

// unpsap_parameter_text ports getParameterText, of the parameter of the callback of a call.
fn (c &Checker) unpsap_parameter_text(t &estree.EsTree, call int) string {
	params := t.list(unarrays1_arguments(t, call)[0], .params) or { return '' }
	text := c.un_text(t, params[0])
	return if t.node(params[0], .type_annotation) != none || unarrays1_flag(t, params[0], .optional) {
		'(${text})'
	} else {
		text
	}
}

// unpsap_body_text ports getPredicateBodyText, of the body of the callback of a call.
fn (c &Checker) unpsap_body_text(t &estree.EsTree, tokens &SourceTokens, call int, operator string) string {
	body := t.node(unarrays1_arguments(t, call)[0], .body) or { return '' }
	if c.un_is_parenthesized(t, tokens, body) {
		return c.un_parenthesized_text(t, tokens, body)
	}
	text := c.un_text(t, body)
	needs_parens := if t.typ(body) == .logical_expression {
		inner := unarrays1_operator(t, body)
		inner != operator && !(operator == '||' && inner == '&&')
	} else {
		t.typ(body) in unpsap_parenthesized_types
	}
	return if needs_parens { '(${text})' } else { text }
}
