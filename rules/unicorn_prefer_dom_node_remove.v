module rules

import estree
import time

// Port of the `unicorn/prefer-dom-node-remove` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and suggestions.

const updnr_messages = {
	'error':      'Prefer `childNode.remove()` over `parentNode.removeChild(childNode)`.'
	'suggestion': 'Replace `parentNode.removeChild(childNode)` with `childNode{{dotOrQuestionDot}}remove()`.'
}

fn (mut c Checker) lint_unicorn_prefer_dom_node_remove(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['removeChild']
			arguments_length: 1
			optional_call:    false
		) {
			continue
		}
		stats.checked++
		findings << c.updnr_problem(t, tokens, node) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

fn (mut c Checker) updnr_problem(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	parent_node := t.node(t.node(node, .callee)?, .object)?
	child_node := (t.list(node, .arguments)?)[0]
	if unc_is_node_value_not_dom_node(t, parent_node)
		|| unc_is_node_value_not_dom_node(t, child_node) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'error'
	}
	// The call is replaced as a whole, a comment inside it would be dropped.
	has_comment := c.unb_would_remove_comments(tokens, unb_node_range(t, node), [], false)
	is_optional_parent := updnr_is_optional_object(t, parent_node)
	is_same_reference := un_is_member(t, parent_node, properties: ['parentNode'], computed: false)
		&& c.unb_is_same_reference(t, t.node(parent_node, .object)?, child_node)
	if !unb_has_possible_side_effect(t, parent_node) && unc_is_value_not_usable(t, node) {
		if is_same_reference || !is_optional_parent {
			if has_comment {
				return finding
			}
			fix := if is_same_reference {
				c.updnr_same_reference_fix(t, tokens, node, t.flag(parent_node, .optional) or { false })
			} else {
				c.updnr_fix(t, tokens, node, false)
			}
			return Finding{
				...finding
				has_fix: fix != none
				fix:     fix or { Fix{} }
			}
		}
	}
	if has_comment {
		return finding
	}
	mut suggestions := []Suggestion{}
	for optional in if is_optional_parent { [true, false] } else { [false] } {
		fix := if is_same_reference {
			c.updnr_same_reference_fix(t, tokens, node, optional)
		} else {
			c.updnr_fix(t, tokens, node, optional)
		}
		suggestions << Suggestion{
			message_id: 'suggestion'
			data:       {
				'dotOrQuestionDot': if optional { '?.' } else { '.' }
			}
			fix:        fix or { continue }
		}
	}
	return Finding{
		...finding
		suggestions: suggestions
	}
}

// updnr_is_optional_object ports isMemberExpressionOptionalObject.
fn updnr_is_optional_object(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .member_expression) || t.node(parent, .object) or { -1 } != node {
		return false
	}
	return t.flag(parent, .optional) or { false } || (t.typ(node) == .member_expression
		&& updnr_is_optional_object(t, t.node(node, .object) or { return false }))
}

// updnr_fix ports createFix: the call becomes `child.remove()`.
fn (c &Checker) updnr_fix(t &estree.EsTree, tokens &SourceTokens, node int, optional bool) ?Fix {
	child_node := (t.list(node, .arguments)?)[0]
	mut text := c.unb_member_object_text(t, tokens, child_node, node)
	if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), text) {
		text = ';${text}'
	}
	mark := if optional { '?' } else { '' }
	mut fixes := [
		fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${text}${mark}.remove()'),
	]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	has_fix, fix := c.merge_fixes(fixes) or { return none }
	return if has_fix { fix } else { none }
}

// updnr_same_reference_fix ports createSameReferenceFix: `node.parentNode.removeChild(node)` loses
// what comes after the child.
fn (c &Checker) updnr_same_reference_fix(t &estree.EsTree, tokens &SourceTokens, node int, optional bool) ?Fix {
	callee := t.node(node, .callee)?
	parent_node := t.node(callee, .object)?
	if c.un_is_parenthesized(t, tokens, callee) || c.un_is_parenthesized(t, tokens, parent_node) {
		return none
	}
	_, receiver_end := c.un_parenthesized_range(t, tokens, t.node(parent_node, .object)?)
	mark := if optional { '?' } else { '' }
	return fix_replace_range(receiver_end, t.nodes[node].end, '${mark}.remove()')
}
