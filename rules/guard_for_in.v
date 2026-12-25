module rules

import estree
import time

// Port of the `guard-for-in` rule of ESLint 10.17.0 (it has no options).

const gfi_messages = {
	'wrap': 'The body of a for-in should be wrapped in an if statement to filter unwanted properties from the prototype.'
}

fn (mut c Checker) lint_guard_for_in(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave || t.typ(step.node) != .for_in_statement {
			continue
		}
		stats.checked++
		body := t.node(step.node, .body) or { continue }
		if !gfi_is_guarded(t, body) {
			findings << Finding{
				stmt:       c.es_tree_position(t, step.node)
				message_id: 'wrap'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// gfi_is_guarded: the body of the loop is empty, an `if`, a block with only an `if`, or a block that
// starts with an `if` that only continues.
fn gfi_is_guarded(t &estree.EsTree, body int) bool {
	if t.typ(body) in [.empty_statement, .if_statement] {
		return true
	}
	if t.typ(body) != .block_statement {
		return false
	}
	statements := t.list(body, .body) or { []int{} }
	if statements.len == 0 {
		return true
	}
	if t.typ(statements[0]) != .if_statement {
		return false
	}
	if statements.len == 1 {
		return true
	}
	consequent := t.node(statements[0], .consequent) or { return false }
	if t.typ(consequent) == .continue_statement {
		return true
	}
	if t.typ(consequent) != .block_statement {
		return false
	}
	inner := t.list(consequent, .body) or { []int{} }
	return inner.len == 1 && t.typ(inner[0]) == .continue_statement
}
