module rules

import estree
import time

// Port of the `unicorn/prefer-boolean-return` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix.

const unpbr_messages = {
	'prefer-boolean-return': 'Return the boolean expression directly.'
}

// unpbr_body ports getNodeBody: the only statement of a block, or the node.
fn unpbr_body(t &estree.EsTree, node int) int {
	if un_is_type(t, node, .block_statement) {
		body := (t.list(node, .body) or { []int{} }).filter(t.typ(it) != .empty_statement)
		if body.len == 1 {
			return unpbr_body(t, body[0])
		}
	}
	return node
}

// unpbr_value ports getBooleanReturnValue: the boolean literal a `return` returns.
fn unpbr_value(t &estree.EsTree, node int) ?bool {
	if !un_is_type(t, node, .return_statement) {
		return none
	}
	return unc_boolean_literal(t, un_unwrap_ts_expression(t, t.node(node, .argument)?))
}

// unpbr_is_boolean ports isRuntimeBooleanExpression.
fn (mut c Checker) unpbr_is_boolean(root C.vt_node, t &estree.EsTree, node int) bool {
	match t.typ(node) {
		.literal {
			return unc_boolean_literal(t, node) != none
		}
		.unary_expression {
			return unconditions_operator(t, node) in ['!', 'delete']
		}
		.binary_expression {
			return unconditions_operator(t, node) in ['==', '!=', '===', '!==', '<', '<=', '>',
				'>=', 'in', 'instanceof']
		}
		.logical_expression {
			return c.unpbr_is_boolean(root, t, unconditions_left(t, node))
				&& c.unpbr_is_boolean(root, t, unconditions_right(t, node))
		}
		.call_expression {
			if c.unb_is_global_boolean_call(root, t, node) {
				return true
			}
			// `Array.isArray()`, with any arguments
			if !un_is_method_call(t, node,
				objects:         ['Array']
				methods:         ['isArray']
				optional_call:   false
				optional_member: false
			) {
				return false
			}
			object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
			return c.es_is_global_reference(root, t.ts_node(object) or { return false })
		}
		else {
			return false
		}
	}
}

// unpbr_problem ports getProblem, for a replacement of `range`.
fn (mut c Checker) unpbr_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, consequent int, alternate int, range UnbRange) ?Finding {
	test := t.node(node, .test)?
	if t.typ(test) == .conditional_expression {
		return none
	}
	value := unpbr_value(t, consequent)?
	if unpbr_value(t, alternate)? == value {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-boolean-return'
	}
	if c.unb_would_remove_comments(tokens, range, [c.unb_parenthesized_range(t, tokens, test)], false)
		|| c.unb_last_trailing_comment_on_same_line(t, tokens, alternate, false) != none {
		return finding
	}
	text := if !value {
		c.unb_negated_expression_text(t, tokens, test)
	} else if c.unpbr_is_boolean(root, t, test) {
		c.un_parenthesized_text(t, tokens, test)
	} else if c.unc_is_global_name_available(root, t, 'Boolean', node) {
		'Boolean(${c.unb_call_argument_text(t, tokens, test)})'
	} else {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(range.start, range.end, 'return ${text};')
	}
}

// unpbr_flat_problem ports getFlatProblem: `if (test) return true; return false;`. A chain of guards
// that return the same value stays.
fn (mut c Checker) unpbr_flat_problem(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	alternate := unc_next_node(t, node)
	if !un_is_type(t, alternate, .return_statement) {
		return none
	}
	consequent := unpbr_body(t, t.node(node, .consequent)?)
	value := unpbr_value(t, consequent)?
	previous := unc_previous_node(t, node)
	if un_is_type(t, previous, .if_statement) && t.node(previous, .alternate) == none {
		if previous_value := unpbr_value(t, unpbr_body(t, t.node(previous, .consequent)?)) {
			if previous_value == value {
				return none
			}
		}
	}
	return c.unpbr_problem(root, t, tokens, node, consequent, alternate, UnbRange{t.nodes[node].start, t.nodes[alternate].end})
}

fn (mut c Checker) lint_unicorn_prefer_boolean_return(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		if alternate := t.node(node, .alternate) {
			findings << c.unpbr_problem(root, t, tokens, node, unpbr_body(t, t.node(node, .consequent) or {
				continue
			}), unpbr_body(t, alternate), unb_node_range(t, node)) or { continue }
		} else {
			findings << c.unpbr_flat_problem(root, t, tokens, node) or { continue }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
