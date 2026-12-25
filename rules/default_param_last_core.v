module rules

import time

// Port of the `default-param-last` rule of ESLint 10.17.0 (it has no options); typescript-eslint's
// rule of the same name is in default_param_last.v.

const cedpl_messages = {
	'shouldBeLast': 'Default parameters should be last.'
}

fn (mut c Checker) lint_core_default_param_last(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.function_declaration, .function_expression,
			.arrow_function_expression]
			|| node in t.wrapper_functions {
			continue
		}
		stats.checked++
		params := t.list(node, .params) or { []int{} }
		mut has_seen_required_parameter := false
		for i := params.len - 1; i >= 0; i-- {
			current := params[i]
			param := if t.typ(current) == .ts_parameter_property {
				ceu_child(t, current, .parameter)
			} else {
				current
			}
			// isRequiredParameter: without a default value or a `?`.
			if t.typ(param) !in [.assignment_pattern, .rest_element]
				&& !ceu_flag(t, param, .optional) {
				has_seen_required_parameter = true
				continue
			}
			if has_seen_required_parameter {
				findings << Finding{
					stmt:       c.es_tree_position(t, current)
					message_id: 'shouldBeLast'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
