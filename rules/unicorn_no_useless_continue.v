module rules

import estree
import time

// Port of the `unicorn/no-useless-continue` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix.

const unuco_messages = {
	'no-useless-continue': 'Unnecessary `continue` statement.'
}

fn (mut c Checker) lint_unicorn_no_useless_continue(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .continue_statement {
			continue
		}
		stats.checked++
		if t.node(node, .label) != none || !unuco_is_useless(t, node) {
			continue
		}
		has_fix := !un_has_comment_in_range(tokens, t.nodes[node].start, t.nodes[node].end)
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-useless-continue'
			has_fix:    has_fix
			fix:        if has_fix {
				c.unc_remove_statement(t, tokens, node, node, false)
			} else {
				Fix{}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unuco_is_useless ports isUselessContinue: the `continue` is directly in a block and is the last
// thing of the iteration of its loop. In a `switch` or a `try` it is left alone.
fn unuco_is_useless(t &estree.EsTree, node int) bool {
	if !un_is_type(t, t.nodes[node].parent, .block_statement) {
		return false
	}
	mut current := node
	for {
		parent := t.nodes[current].parent
		if parent < 0 {
			return false
		}
		if t.typ(parent) == .block_statement {
			if unexits_body(t, parent).last() != current {
				return false
			}
		} else if t.typ(parent) != .if_statement || unexits_test(t, parent) == current {
			return unc_is_loop(t, parent) && t.node(parent, .body) or { -1 } == current
		}
		current = parent
	}
	return false
}
