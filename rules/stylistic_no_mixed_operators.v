module rules

import estree
import time
import x.json2

// Port of the `@stylistic/no-mixed-operators` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`groups` and `allowSamePrecedence`).

const snmo_messages = {
	'unexpectedMixedOperator': "Unexpected mix of '{{leftOperator}}' and '{{rightOperator}}'. Use parentheses to clarify the intended order of operations."
}

const snmo_node_types = [estree.NodeType.binary_expression, .logical_expression,
	.conditional_expression]

struct SnmoOptions {
	groups                [][]string
	allow_same_precedence bool
}

fn snmo_options(given []json2.Any) !SnmoOptions {
	object := sty_option_object(sty_options(given, decoded_default_options(stylistic_no_mixed_operators)),
		0)
	mut groups := [][]string{}
	if list := object['groups'] {
		if list is []json2.Any {
			for item in list {
				if item is []json2.Any {
					mut group := []string{}
					for operator in item {
						if operator is string {
							group << operator
						}
					}
					groups << group
				}
			}
		}
	}
	return SnmoOptions{
		groups:                groups
		allow_same_precedence: sty_option_bool(object, 'allowSamePrecedence') or { false }
	}
}

// snmo_operator is the operator of the node, `?:` for a conditional expression.
fn snmo_operator(t &estree.EsTree, node int) string {
	return t.string_of(node, .operator) or { '?:' }
}

// snmo_precedence ports getPrecedence for these types of nodes.
fn snmo_precedence(t &estree.EsTree, node int) int {
	return match snmo_operator(t, node) {
		'?:' { 3 }
		'||', '??' { 4 }
		'&&' { 5 }
		'|' { 6 }
		'^' { 7 }
		'&' { 8 }
		'==', '!=', '===', '!==' { 9 }
		'<', '<=', '>', '>=', 'in', 'instanceof' { 10 }
		'<<', '>>', '>>>' { 11 }
		'+', '-' { 12 }
		'*', '/', '%' { 13 }
		else { 15 }
	}
}

// snmo_child ports getChildNode.
fn snmo_child(t &estree.EsTree, node int) int {
	return if t.typ(node) == .conditional_expression {
		t.node(node, .test) or { -1 }
	} else {
		t.node(node, .left) or { -1 }
	}
}

fn (mut c Checker) lint_stylistic_no_mixed_operators(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := snmo_options(c.rule_options(stylistic_no_mixed_operators))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.binary_expression, .logical_expression] {
			continue
		}
		stats.checked++
		parent := t.nodes[node].parent
		if parent < 0 || t.typ(parent) !in snmo_node_types {
			continue
		}
		operator := snmo_operator(t, node)
		parent_operator := snmo_operator(t, parent)
		// isMixedWithParent and shouldIgnore
		if operator == parent_operator || c.slay_is_parenthesised(t, tokens, node)
			|| !options.groups.any(operator in it && parent_operator in it)
			|| (options.allow_same_precedence
				&& snmo_precedence(t, node) == snmo_precedence(t, parent)) {
			continue
		}
		// reportBothOperators
		is_left := snmo_child(t, parent) == node
		left := if is_left { node } else { parent }
		right := if is_left { parent } else { node }
		for reported in [left, right] {
			token := c.slay_not_closing_paren_after(tokens, t.nodes[snmo_child(t, reported)].end) or {
				continue
			}
			findings << Finding{
				stmt:       c.position_range(token.start, token.end)
				message_id: 'unexpectedMixedOperator'
				data:       {
					'leftOperator':  snmo_operator(t, left)
					'rightOperator': snmo_operator(t, right)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
