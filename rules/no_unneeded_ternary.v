module rules

import estree
import json2
import time

// Port of the `no-unneeded-ternary` rule of ESLint 10.17.0, with its fixes.

const nunt_messages = {
	'unnecessaryConditionalExpression': 'Unnecessary use of boolean literals in conditional expression.'
	'unnecessaryConditionalAssignment': 'Unnecessary use of conditional expression for default assignment.'
}

// Operators that always result in a boolean value.
const nunt_boolean_operators = ['==', '===', '!=', '!==', '>', '>=', '<', '<=', 'in', 'instanceof']

// Operators like `<` and `>=` are not true inverses, since both return false with NaN.
const nunt_operator_inverses = {
	'==':  '!='
	'!=':  '=='
	'===': '!=='
	'!==': '==='
}

const nunt_or_precedence = 4
const nunt_unary_precedence = 16

fn nunt_options(options []json2.Any) !bool {
	o := option_object(no_unneeded_ternary, options, ['defaultAssignment'])!
	return o.bool_value('defaultAssignment')!
}

fn (mut c Checker) lint_no_unneeded_ternary(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	default_assignment := nunt_options(c.rule_options(no_unneeded_ternary))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .conditional_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		test := t.node(node, .test) or { continue }
		consequent := t.node(node, .consequent) or { continue }
		alternate := t.node(node, .alternate) or { continue }
		mut message_id := ''
		mut replacement := ?string(none)
		alternate_value := nunt_boolean(t, alternate)
		consequent_value := nunt_boolean(t, consequent)
		if alternate_value != .other && consequent_value != .other {
			message_id = 'unnecessaryConditionalExpression'
			if consequent_value == alternate_value {
				// `foo ? true : true` is `true`, but `foo() ? true : true` is not.
				if t.typ(test) == .identifier {
					replacement = c.nunt_same_value(t, tokens, node, consequent_value == .true_)
				}
			} else if alternate_value == .true_ {
				// `foo() ? false : true` is `!foo()`.
				replacement = c.nunt_inverted(t, tokens, test)
			} else if nunt_is_boolean_expression(t, test) {
				// `foo ? true : false` is `foo` if it is a boolean, or `!!foo` otherwise.
				replacement = c.nunt_parenthesised_text(t, tokens, test)
			} else {
				replacement = '!' + c.nunt_inverted(t, tokens, test)
			}
		} else if !default_assignment && t.typ(test) == .identifier && t.typ(consequent) == .identifier
			&& (t.string_of(test, .name) or { '' }) == (t.string_of(consequent, .name) or { '' }) {
			message_id = 'unnecessaryConditionalAssignment'
			start, _ := c.cmi_parenthesised_range(t, tokens, alternate)
			is_coalesce := t.typ(alternate) == .logical_expression
				&& (t.string_of(alternate, .operator) or { '' }) == '??'
			should_parenthesise := (cmi_precedence(t, alternate) < nunt_or_precedence || is_coalesce)
				&& start == t.nodes[alternate].start
			alternate_text := if should_parenthesise {
				'(' + c.un_text(t, alternate) + ')'
			} else {
				c.nunt_parenthesised_text(t, tokens, alternate)
			}
			replacement = c.nunt_parenthesised_text(t, tokens, test) + ' || ' + alternate_text
		} else {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: message_id
		}
		if text := replacement {
			findings << Finding{
				...finding
				has_fix: true
				fix:     fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
			}
		} else {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

enum NuntBoolean {
	other
	true_
	false_
}

// nunt_boolean ports isBooleanLiteral, with the value of the literal.
fn nunt_boolean(t &estree.EsTree, node int) NuntBoolean {
	if t.typ(node) == .literal {
		value := t.get(node, .value)
		if value is bool {
			return if value { .true_ } else { .false_ }
		}
	}
	return .other
}

// nunt_is_boolean_expression ports isBooleanExpression.
fn nunt_is_boolean_expression(t &estree.EsTree, node int) bool {
	operator := t.string_of(node, .operator) or { return false }
	return (t.typ(node) == .binary_expression && operator in nunt_boolean_operators)
		|| (t.typ(node) == .unary_expression && operator == '!')
}

fn (c &Checker) nunt_parenthesised_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	start, end := c.cmi_parenthesised_range(t, tokens, node)
	return c.src[start..end]
}

// nunt_same_value is `true` or `false`, after a space if the token before the expression needs it.
fn (c &Checker) nunt_same_value(t &estree.EsTree, tokens &SourceTokens, node int, value bool) string {
	text := value.str()
	before := tokens.before(t.nodes[node].start, false) or { return text }
	if before.end == t.nodes[node].start
		&& !es_can_adjacent(before.kind, c.token_text(before), .boolean, text) {
		return ' ' + text
	}
	return text
}

// nunt_inverted ports invertExpression.
fn (c &Checker) nunt_inverted(t &estree.EsTree, tokens &SourceTokens, node int) string {
	operator := t.string_of(node, .operator) or { '' }
	start, end := c.cmi_parenthesised_range(t, tokens, node)
	if t.typ(node) == .binary_expression {
		if inverse := nunt_operator_inverses[operator] {
			left := t.node(node, .left) or { -1 }
			right := t.node(node, .right) or { -1 }
			if left >= 0 && right >= 0 {
				for token in tokens.inside(t.nodes[left].end, t.nodes[right].start, false) {
					if c.token_text(token) == operator {
						return c.src[start..token.start] + inverse + c.src[token.end..end]
					}
				}
			}
		}
	}
	text := c.src[start..end]
	return if cmi_precedence(t, node) < nunt_unary_precedence {
		'!(' + text + ')'
	} else {
		'!' + text
	}
}
