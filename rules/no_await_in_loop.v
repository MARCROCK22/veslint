module rules

import estree
import time

// Port of the `no-await-in-loop` rule of ESLint 10.17.0 (it has no options).

const nail_messages = {
	'unexpectedAwait': 'Unexpected `await` inside a loop.'
}

fn (mut c Checker) lint_no_await_in_loop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		if step.leave || !nail_awaits(t, step.node) {
			continue
		}
		stats.checked++
		mut node := step.node
		mut parent := t.nodes[node].parent
		for parent >= 0 && !nail_is_boundary(t, parent) {
			if nail_is_looped(t, node, parent) {
				findings << Finding{
					stmt:       c.es_tree_position(t, step.node)
					message_id: 'unexpectedAwait'
				}
				break
			}
			node = parent
			parent = t.nodes[node].parent
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nail_awaits: an `await`, a `for await` or an `await using`.
fn nail_awaits(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.await_expression { true }
		.for_of_statement { t.flag(node, .await_) or { false } }
		.variable_declaration { nail_is_await_using(t, node) }
		else { false }
	}
}

fn nail_is_await_using(t &estree.EsTree, node int) bool {
	return (t.string_of(node, .kind) or { '' }) == 'await using'
}

// nail_is_boundary ports isBoundary: a function, or a `for await`, which waits on purpose.
fn nail_is_boundary(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.function_declaration, .function_expression, .arrow_function_expression { true }
		.for_of_statement { t.flag(node, .await_) or { false } }
		else { false }
	}
}

// nail_is_looped ports isLooped: the parent is a loop that runs the node in each iteration.
fn nail_is_looped(t &estree.EsTree, node int, parent int) bool {
	is_body := (t.node(parent, .body) or { -1 }) == node
	return match t.typ(parent) {
		.for_statement {
			is_body || (t.node(parent, .test) or { -1 }) == node
				|| (t.node(parent, .update) or { -1 }) == node
		}
		.for_of_statement, .for_in_statement {
			is_body || ((t.node(parent, .left) or { -1 }) == node && nail_is_await_using(t, node))
		}
		.while_statement, .do_while_statement {
			is_body || (t.node(parent, .test) or { -1 }) == node
		}
		else {
			false
		}
	}
}
