module rules

import estree
import time

// Port of the `unicorn/no-useless-fallback-in-spread` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fix.

const unufis_messages = {
	'no-useless-fallback-in-spread': 'The empty object is useless.'
}

fn (mut c Checker) lint_unicorn_no_useless_fallback_in_spread(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .logical_expression {
			continue
		}
		stats.checked++
		if !unufis_is_useless_fallback(t, node) {
			continue
		}
		mut has_fix := false
		mut fix := Fix{}
		if fixes := c.unuca_remove_fallback(t, tokens, node) {
			has_fix, fix = c.merge_fixes(fixes)!
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, t.node(node, .right) or { continue })
			message_id: 'no-useless-fallback-in-spread'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unufis_is_useless_fallback ports isUselessFallbackInSpread (shared/useless-fallback.js):
// `{...(foo || {})}` and `{...(foo ?? {})}`.
fn unufis_is_useless_fallback(t &estree.EsTree, node int) bool {
	if !un_is_type(t, node, .logical_expression)
		|| (t.string_of(node, .operator) or { '' }) !in ['||', '??']
		|| !un_is_empty_object(t, t.node(node, .right) or { -1 }) {
		return false
	}
	spread := t.nodes[node].parent
	return un_is_type(t, spread, .spread_element)
		&& un_is_type(t, t.nodes[spread].parent, .object_expression)
}
