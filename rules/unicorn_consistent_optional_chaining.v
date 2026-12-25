module rules

import estree
import time

// Port of the `unicorn/consistent-optional-chaining` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const uncoc_messages = {
	'consistent-optional-chaining/remove-optional':         'Remove unnecessary optional chaining.'
	'consistent-optional-chaining/use-optional':            'Use optional chaining consistently.'
	'consistent-optional-chaining/suggest-remove-optional': 'Remove optional chaining.'
	'consistent-optional-chaining/suggest-use-optional':    'Use optional chaining.'
}

// uncoc_base is the object of the member expression without wrappers, -1 when the node is no member
// expression or isSupportedMemberBase is false for it.
fn uncoc_base(t &estree.EsTree, member int) int {
	if !un_is_type(t, member, .member_expression) {
		return -1
	}
	base := un_unwrap_chain_and_ts_expression(t, t.node(member, .object) or { return -1 })
	mut node := base
	for t.typ(node) == .member_expression {
		node = un_unwrap_chain_and_ts_expression(t, t.node(node, .object) or { return -1 })
	}
	return if t.typ(node) in [.identifier, .this_expression, .super] { base } else { -1 }
}

fn (mut c Checker) lint_unicorn_consistent_optional_chaining(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !un_is_logical(t, node) {
			continue
		}
		stats.checked++
		left := un_unwrap_chain_and_ts_expression(t, unconditions_left(t, node))
		right := un_unwrap_chain_and_ts_expression(t, unconditions_right(t, node))
		left_base, right_base := uncoc_base(t, left), uncoc_base(t, right)
		if left_base < 0 || right_base < 0 || !c.un_is_same_reference(t, left_base, right_base) {
			continue
		}
		is_optional := t.flag(right, .optional) or { false }
		if unconditions_operator(t, node) == '&&' {
			if !is_optional {
				continue
			}
		} else if is_optional == t.flag(left, .optional) or { false } {
			continue
		}
		action := if is_optional { 'remove-optional' } else { 'use-optional' }
		finding := Finding{
			stmt:       c.es_tree_position(t, right)
			message_id: 'consistent-optional-chaining/${action}'
		}
		start, end := c.unb_member_access_operator_range(t, tokens, right)
		if un_has_comment_in_range(tokens, start, end) {
			findings << finding
			continue
		}
		computed := t.flag(right, .computed) or { false }
		replacement := if is_optional {
			if computed { '[' } else { '.' }
		} else {
			if computed { '?.[' } else { '?.' }
		}
		findings << c.unarrays2_with_suggestion(finding, 'consistent-optional-chaining/suggest-${action}', map[string]string{}, [
			fix_replace_range(start, end, replacement),
		])
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
