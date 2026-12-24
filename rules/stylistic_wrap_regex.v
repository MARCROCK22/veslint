module rules

import time

// Port of the `@stylistic/wrap-regex` rule of @stylistic/eslint-plugin 6.1.1, with its fixes.

const swrx_messages = {
	'requireParens': 'Wrap the regexp literal in parens to disambiguate the slash.'
}

fn (mut c Checker) lint_stylistic_wrap_regex(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if step.leave || !un_is_regex_literal(t, node) {
			continue
		}
		stats.checked++
		parent := t.nodes[node].parent
		if parent < 0 || t.typ(parent) != .member_expression
			|| t.node(parent, .object) or { -1 } != node
			|| c.slay_is_parenthesised(t, tokens, node) {
			continue
		}
		start := t.nodes[node].start
		end := t.nodes[node].end
		findings << c.slay_finding(start, end, 'requireParens', fix_replace_range(start, end,
			'(' + c.src[start..end] + ')'))
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
