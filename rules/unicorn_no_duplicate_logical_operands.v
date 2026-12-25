module rules

import estree
import time

// Port of the `unicorn/no-duplicate-logical-operands` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const unndlo_messages = {
	'no-duplicate-logical-operands':            'This operand duplicates the left operand.'
	'no-duplicate-logical-operands/suggestion': 'Remove the duplicate operand.'
}

// unndlo_is_simple_reference ports isSimpleReference: a name, `this`, `super` or a chain of members of
// one of them, without `?.` and with only names and literals between brackets.
fn unndlo_is_simple_reference(t &estree.EsTree, from int) bool {
	if from < 0 {
		return false
	}
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) in [.identifier, .super, .this_expression] {
		return true
	}
	if t.typ(node) != .member_expression || t.flag(node, .optional) or { false }
		|| !unndlo_is_simple_reference(t, t.node(node, .object) or { -1 }) {
		return false
	}
	if !(t.flag(node, .computed) or { false }) {
		return true
	}
	property := un_unwrap_ts_expression(t, t.node(node, .property) or { return false })
	return t.typ(property) in [.identifier, .this_expression, .literal]
		|| un_static_string_value(t, property) != none
}

fn unndlo_is_inside_with(t &estree.EsTree, node int) bool {
	mut current := t.nodes[node].parent
	for current >= 0 {
		if t.typ(current) == .with_statement {
			return true
		}
		current = t.nodes[current].parent
	}
	return false
}

fn (mut c Checker) lint_unicorn_no_duplicate_logical_operands(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !un_is_logical(t, node) {
			continue
		}
		stats.checked++
		left, right := unconditions_left(t, node), unconditions_right(t, node)
		adjacent := if un_is_type(t, left, .logical_expression)
			&& unconditions_operator(t, left) == unconditions_operator(t, node) {
			unconditions_right(t, left)
		} else {
			left
		}
		if !unndlo_is_simple_reference(t, adjacent) || !unndlo_is_simple_reference(t, right)
			|| !c.ups_is_same(t, adjacent, right) || unndlo_is_inside_with(t, node) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, right)
			message_id: 'no-duplicate-logical-operands'
		}
		if unc_is_reference_context(t, node) || c.unb_would_remove_comments(tokens,
			unb_node_range(t, node), [c.unb_parenthesized_range(t, tokens, left)], false) {
			findings << finding
			continue
		}
		fixes := [
			fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.un_parenthesized_text(t, tokens,
				left)),
		]
		findings << if t.typ(adjacent) in [.identifier, .this_expression]
			&& t.typ(right) in [.identifier, .this_expression] {
			c.unarrays2_with_fixes(finding, fixes)
		} else {
			c.unarrays2_with_suggestion(finding, 'no-duplicate-logical-operands/suggestion', map[string]string{},
				fixes)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
