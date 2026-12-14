module rules

import time

// Port of the `regexp/prefer-escape-replacement-dollar-char` rule of eslint-plugin-regexp 3.3.3 (it has
// no options): a `$` that stands for itself in the replacement string literal of `replace` or
// `replaceAll` of a string with a RegExp (both by TypeScript's types).

const regexp_prefer_escape_replacement_dollar_char_messages = {
	'unexpected': 'Unexpected replacement `\$` character without escaping. Use `\$\$` instead.'
}

fn (mut c Checker) lint_regexp_prefer_escape_replacement_dollar_char(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	methods := {
		'replace':    2
		'replaceAll': 2
	}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .call_expression || !rx_is_known_method_call(t, node, methods) {
			continue
		}
		stats.checked++
		args := t.list(node, .arguments) or { continue }
		if !rx_is_string_literal(t, args[1]) {
			continue
		}
		dollars := c.rx_parse_replacements(t, args[1]).filter(it.kind == .character
			&& it.value == [u16(`$`)])
		if dollars.len == 0 {
			continue
		}
		object := t.node(t.node(node, .callee) or { continue }, .object) or { continue }
		if !c.rx_is_regexp(root, t, abs_path, args[0]) || !c.rx_is_string(root, t, abs_path, object) {
			continue
		}
		for element in dollars {
			findings << Finding{
				stmt:       c.position_range(element.start, element.end)
				message_id: 'unexpected'
				text_loc:   true
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
