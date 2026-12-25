module rules

import estree
import time

// Port of the `unicorn/prefer-block-statement-over-iife` rule of eslint-plugin-unicorn 81.0.2.

const upbsi_messages = {
	'prefer-block-statement-over-iife': 'Prefer a block statement over an IIFE used only for scoping.'
}

fn (mut c Checker) lint_unicorn_prefer_block_statement_over_iife(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	is_script := c.ix_source_type() == 'script'
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .expression_statement || c.svelte_wrapper_es_statement(t, node) {
			continue
		}
		stats.checked++
		call := t.node(node, .expression) or { continue }
		if t.typ(call) != .call_expression || (t.flag(call, .optional) or { false })
			|| (t.list(call, .arguments) or { []int{} }).len > 0 {
			continue
		}
		callee := t.node(call, .callee) or { continue }
		if t.typ(callee) !in [.function_expression, .arrow_function_expression]
			|| t.node(callee, .id) != none || (t.flag(callee, .async) or { false })
			|| (t.flag(callee, .generator) or { false })
			|| (t.list(callee, .params) or { []int{} }).len > 0 {
			continue
		}
		body := t.node(callee, .body) or { continue }
		if t.typ(body) != .block_statement
			|| (t.list(body, .body) or { []int{} }).any(unc_is_directive(t, it))
			|| unc_contains_node_outside(t, body, upbsi_is_function_only, unb_is_function)
			|| (is_script
				&& unc_contains_node_outside(t, body, upbsi_is_function_declaration, unb_is_function))
			|| (t.typ(callee) == .function_expression
				&& unc_contains_node_outside(t, body, upbsi_is_context_reference, unc_is_non_arrow_function)) {
			continue
		}
		commented := c.unb_would_remove_comments(tokens, unb_node_range(t, node),
			[unb_node_range(t, body)], false)
		findings << Finding{
			stmt:       c.es_tree_position(t, call)
			message_id: 'prefer-block-statement-over-iife'
			has_fix:    !commented
			fix:        if commented {
				Fix{}
			} else {
				fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.un_text(t, body))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upbsi_is_function_only ports isFunctionOnlyBehavior: what means something else in a block.
fn upbsi_is_function_only(t &estree.EsTree, node int) bool {
	return t.typ(node) == .return_statement
		|| (t.typ(node) == .variable_declaration && (t.string_of(node, .kind) or { '' }) == 'var')
		|| unc_is_direct_eval_call(t, node)
}

fn upbsi_is_function_declaration(t &estree.EsTree, node int) bool {
	return t.typ(node) == .function_declaration
}

// upbsi_is_context_reference ports isFunctionContextReference.
fn upbsi_is_context_reference(t &estree.EsTree, node int) bool {
	return t.typ(node) == .this_expression || unc_is_new_target(t, node)
		|| upsp_is_identifier_named(t, node, 'arguments')
}
