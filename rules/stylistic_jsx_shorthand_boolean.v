module rules

import time

// Port of the `@stylistic/jsx-shorthand-boolean` rule of @stylistic/eslint-plugin 6.1.1 (no options),
// with its fixes: `<a b={true} />` is `<a b />`.

const sjsb_messages = {
	'omitBooleanValue': 'Omit the value for boolean attributes.'
}

fn (mut c Checker) lint_stylistic_jsx_shorthand_boolean(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		value := rh_child(t, node, .value)
		if !rh_is(t, value, .jsx_expression_container) {
			continue
		}
		expression := rh_child(t, value, .expression)
		if !rh_is(t, expression, .literal) || !(t.flag(expression, .value) or { false }) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'omitBooleanValue'
			has_fix:    true
			fix:        fix_replace_range(t.nodes[rh_child(t, node, .name)].end, t.nodes[value].end,
				'')
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
