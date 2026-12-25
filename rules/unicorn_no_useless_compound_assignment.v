module rules

import time

// Port of the `unicorn/no-useless-compound-assignment` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const unucoa_messages = {
	'no-useless-compound-assignment/error':   'This compound assignment is useless as `{{operator}} {{value}}` does not change the value.'
	'no-useless-compound-assignment/remove':  'Remove the useless assignment.'
	'no-useless-compound-assignment/replace': 'Replace the useless assignment with `{{left}}`.'
}

// The arithmetic compound assignments and the right-hand value with which they do nothing.
const unucoa_no_op_values = {
	'+=':  f64(0)
	'-=':  0
	'*=':  1
	'/=':  1
	'**=': 1
}

fn (mut c Checker) lint_unicorn_no_useless_compound_assignment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .assignment_expression {
			continue
		}
		stats.checked++
		operator := unternary_operator(t, node)
		no_op_value := unucoa_no_op_values[operator] or { continue }
		left := t.node(node, .left) or { continue }
		right := t.node(node, .right) or { continue }
		if !unc_is_numeric_literal(t, right) {
			continue
		}
		value := t.get(right, .value)
		if value !is f64 || value as f64 != no_op_value {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-useless-compound-assignment/error'
			data:       {
				'operator': operator
				'value':    un_raw(t, right)
			}
		}
		parent := t.nodes[node].parent
		mut is_removable := false
		if un_is_type(t, parent, .expression_statement) {
			block := t.nodes[parent].parent
			is_removable = match t.typ(block) {
				.program { unb_is_in_program(t, parent) }
				.block_statement { !c.svelte_wrapper_es_statement(t, block) }
				.static_block, .switch_case { true }
				else { false }
			}
		}
		replaced := unb_node_range(t, if is_removable { parent } else { node })
		preserved := if is_removable {
			[]UnbRange{}
		} else {
			[c.unb_parenthesized_range(t, tokens, left)]
		}
		if unc_is_reference_context(t, node)
			|| c.unb_would_remove_comments(tokens, replaced, preserved, false) {
			findings << finding
			continue
		}
		suggestion := if is_removable {
			Suggestion{
				message_id: 'no-useless-compound-assignment/remove'
				fix:        c.unc_remove_statement(t, tokens, parent, parent, false)
			}
		} else {
			Suggestion{
				message_id: 'no-useless-compound-assignment/replace'
				data:       {
					'left': c.un_text(t, left)
				}
				fix:        fix_replace_range(replaced.start, replaced.end, c.un_parenthesized_text(t,
					tokens, left))
			}
		}
		findings << Finding{
			...finding
			suggestions: [suggestion]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
