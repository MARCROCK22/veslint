module rules

import estree
import time

// Port of the `unicorn/no-accidental-bitwise-operator` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const unabo_messages = {
	'no-accidental-bitwise-operator/error':      'Unexpected bitwise operator `{{bitwiseOperator}}`. Did you mean the logical operator `{{logicalOperator}}`?'
	'no-accidental-bitwise-operator/suggestion': 'Replace `{{bitwiseOperator}}` with `{{logicalOperator}}`.'
}

const unabo_logical_operators = {
	'&':  '&&'
	'|':  '||'
	'|=': '||='
}

fn (mut c Checker) lint_unicorn_no_accidental_bitwise_operator(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.binary_expression, .assignment_expression] {
			continue
		}
		stats.checked++
		operator := unternary_operator(t, node)
		logical_operator := unabo_logical_operators[operator] or { continue }
		if !unabo_is_short_circuit_guard(t, node, operator) && (operator == '&'
			|| !unabo_is_not_numeric(t, unternary_node(t, node, .right))) {
			continue
		}
		token := c.unternary_operator_token(t, tokens, node, operator) or { continue }
		data := {
			'bitwiseOperator': operator
			'logicalOperator': logical_operator
		}
		mut fixes := [fix_replace_range(token.start, token.end, logical_operator)]
		parent := t.nodes[node].parent
		if !c.un_is_parenthesized(t, tokens, node) && (un_is_type(t, parent, .binary_expression)
			|| (un_is_type(t, parent, .logical_expression)
				&& (unternary_operator(t, parent) == '??' || (logical_operator == '||'
					&& unternary_operator(t, parent) == '&&')))) {
			start := t.nodes[node].start
			needs_semicolon := c.unb_needs_semicolon(t, tokens, tokens.before(start, false), '(')
			fixes << fix_insert_at(start, if needs_semicolon { ';(' } else { '(' })
			fixes << fix_insert_at(t.nodes[node].end, ')')
		}
		_, suggestion := c.suggestion('no-accidental-bitwise-operator/suggestion', data, fixes)!
		findings << Finding{
			stmt:        c.position_range(token.start, token.end)
			message_id:  'no-accidental-bitwise-operator/error'
			data:        data
			suggestions: [suggestion]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unabo_is_not_numeric ports isDefinitelyNonNumeric: no sense as a bitwise operand.
fn unabo_is_not_numeric(t &estree.EsTree, node int) bool {
	return node >= 0 && (t.typ(node) in [.object_expression, .array_expression, .class_expression,
		.template_literal] || unb_is_function(t, node) || un_is_string_literal(t, node)
		|| unc_boolean_literal(t, node) != none)
}

// unabo_is_short_circuit_guard ports isShortCircuitGuard: `object & object.property`.
fn unabo_is_short_circuit_guard(t &estree.EsTree, node int, operator string) bool {
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	if operator != '&' || !un_is_type(t, left, .identifier)
		|| !un_is_type(t, right, .member_expression) {
		return false
	}
	object := unternary_node(t, right, .object)
	return un_is_type(t, object, .identifier) && unternary_name(t, object) == unternary_name(t, left)
}
