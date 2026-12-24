module rules

import estree
import time

// Port of the `unicorn/no-process-exit` rule of eslint-plugin-unicorn 79.0.0 (it has no options).

const unpe_messages = {
	'no-process-exit': 'Only use `process.exit()` in CLI apps. Throw an error instead.'
}

const unpe_worker_threads_modules = ['node:worker_threads', 'worker_threads']

fn (mut c Checker) lint_unicorn_no_process_exit(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	// A file that starts with a hashbang is a CLI.
	if c.src.starts_with('#!') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .import_declaration {
			// An import or require of `worker_threads` discards the problems of the whole file.
			if unc_is_import_of(t, node, unpe_worker_threads_modules) {
				return []
			}
			continue
		}
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if unc_is_require_of(t, node, unpe_worker_threads_modules) {
			return []
		}
		if !un_is_method_call(t, node,
			objects:         ['process']
			methods:         ['exit']
			optional_call:   false
			optional_member: false
		) || unpe_is_in_process_event_handler(t, node) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-process-exit'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpe_is_in_process_event_handler: the node is inside `process.on(…)`, `process.once(…)` or one of
// their aliases.
fn unpe_is_in_process_event_handler(t &estree.EsTree, node int) bool {
	for ancestor := t.nodes[node].parent; ancestor >= 0; ancestor = t.nodes[ancestor].parent {
		if un_is_method_call(t, ancestor,
			objects:           ['process']
			methods:           ['on', 'once', 'addListener', 'prependListener', 'prependOnceListener']
			minimum_arguments: 1
			optional_call:     false
			optional_member:   false
		) {
			return true
		}
	}
	return false
}
