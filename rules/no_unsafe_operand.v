module rules

import time

// Port of the `@typescript-eslint/no-unsafe-operand` rule of typescript-eslint 8.77.0 (it has no
// options).

const nuop_messages = {
	'errorOperand':  'Unsafe operand of the `{{operator}}` operator. Its type could not be resolved.'
	'unsafeOperand': 'Unsafe `any` typed operand of the `{{operator}}` operator.'
}

// CHECKED_BINARY_AND_ASSIGNMENT_OPERATORS.
const nuop_operators = ['-', '*', '/', '%', '**', '&', '|', '^', '<<', '>>', '>>>', '<', '<=', '>',
	'>=', '-=', '*=', '/=', '%=', '**=', '&=', '|=', '^=', '<<=', '>>=', '>>>=']

// NuopOperand is a call of checkOperand.
struct NuopOperand {
	node     int
	operator string
	span     Span
}

fn (mut c Checker) lint_no_unsafe_operand(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return []Finding{} }
	mut operands := []NuopOperand{}
	for step in t.steps() {
		if step.leave {
			continue
		}
		node := step.node
		typ := t.typ(node)
		if typ !in [.assignment_expression, .binary_expression, .unary_expression, .update_expression] {
			continue
		}
		operator := t.string_of(node, .operator) or { continue }
		mut checked := []int{}
		if typ in [.assignment_expression, .binary_expression] {
			if operator in nuop_operators {
				checked << t.node(node, .left) or { -1 }
				checked << t.node(node, .right) or { -1 }
			}
		} else if typ == .update_expression || operator in ['-', '~'] {
			checked << t.node(node, .argument) or { -1 }
		}
		for operand in checked {
			if operand < 0 {
				continue
			}
			ts := t.ts_node(operand) or { continue }
			operands << NuopOperand{
				node:     operand
				operator: operator
				span:     node_span(ts)
			}
		}
	}
	c.resolve_spans(operands.map(it.span), abs_path, mut stats)!
	stats.types_ms += ms(sw.elapsed())
	sw.restart()
	mut findings := []Finding{}
	for operand in operands {
		stats.checked++
		typ := c.constrained(c.span_type(operand.span) or { continue })!
		if typ.flags & type_flag_any == 0 {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, operand.node)
			message_id: if is_error_type(typ) { 'errorOperand' } else { 'unsafeOperand' }
			data:       {
				'operator': operand.operator
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
