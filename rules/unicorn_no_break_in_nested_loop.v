module rules

import estree
import json2
import time

// Port of the `unicorn/no-break-in-nested-loop` rule of eslint-plugin-unicorn 81.0.2, with its options.

const unbinl_messages = {
	'no-break-in-nested-loop': 'Move this nested loop or switch into a function instead of using `{{keyword}}` here.'
	'switch-continue':         'An unlabeled `continue` inside a `switch` continues the surrounding loop, not the next `case`. Use a labeled `continue` if that is intentional.'
}

// unbinl_options reads checkContinue.
fn unbinl_options(options []json2.Any) !bool {
	o := option_object(unicorn_no_break_in_nested_loop, options, ['checkContinue'])!
	return o.bool_value('checkContinue')!
}

fn (mut c Checker) lint_unicorn_no_break_in_nested_loop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	check_continue := unbinl_options(c.rule_options(unicorn_no_break_in_nested_loop))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		is_continue := t.typ(node) == .continue_statement
		if !(t.typ(node) == .break_statement || (is_continue && check_continue)) {
			continue
		}
		stats.checked++
		message_id := unbinl_message_id(t, node)
		if message_id == '' {
			continue
		}
		mut data := map[string]string{}
		if message_id == 'no-break-in-nested-loop' {
			data['keyword'] = if is_continue { 'continue' } else { 'break' }
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: message_id
			data:       data
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unbinl_message_id ports getNestedControlFlowMessageId, '' for none.
fn unbinl_message_id(t &estree.EsTree, node int) string {
	if t.node(node, .label) != none {
		return ''
	}
	mut innermost := -1
	for ancestor := t.nodes[node].parent; ancestor >= 0; ancestor = t.nodes[ancestor].parent {
		if unb_is_function(t, ancestor) {
			return ''
		}
		is_loop := unc_is_loop(t, ancestor)
		if !is_loop && t.typ(ancestor) != .switch_statement {
			continue
		}
		// A loop around the innermost loop or switch makes the `break` or `continue` nested.
		if innermost >= 0 && is_loop {
			// A `continue` of a switch is of the loop around it.
			return if t.typ(node) == .continue_statement && t.typ(innermost) == .switch_statement {
				'switch-continue'
			} else {
				'no-break-in-nested-loop'
			}
		}
		if innermost < 0 {
			innermost = ancestor
		}
	}
	return ''
}
