module rules

import time

// Port of the `regexp/prefer-regexp-exec` rule of eslint-plugin-regexp 3.3.3 (it has no options): a
// call of `match` of a string (by TypeScript's type of the object) with one argument that is not a
// static regular expression with the `g` flag.

const regexp_prefer_regexp_exec_messages = {
	'disallow': 'Use the `RegExp#exec()` method instead.'
}

fn (mut c Checker) lint_regexp_prefer_regexp_exec(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .call_expression || !rx_is_known_method_call(t, node, {
			'match': 1
		}) {
			continue
		}
		stats.checked++
		args := t.list(node, .arguments) or { continue }
		evaluated := c.rx_static_value(root, t, args[0])
		if evaluated.found && evaluated.value.kind == .regexp_
			&& js_regexp(evaluated.value).flags.contains('g') {
			continue
		}
		object := t.node(t.node(node, .callee) or { continue }, .object) or { continue }
		if !c.rx_is_string(root, t, abs_path, object) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'disallow'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
