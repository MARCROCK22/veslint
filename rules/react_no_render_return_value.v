module rules

import time

// Port of the `react/no-render-return-value` rule of eslint-plugin-react 7.37.5: the value that
// `ReactDOM.render` returns is not used.

const rnrr_messages = {
	'noReturnValue': 'Do not depend on the return value from {{node}}.render'
}

fn (mut c Checker) lint_react_no_render_return_value(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	object_names := if f.version[0] == 0 && f.version[1] == 14 {
		['React', 'ReactDOM']
	} else if f.version[0] == 0 && f.version[1] == 13 {
		['React']
	} else {
		['ReactDOM']
	}
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || rea_typ(t, step.node) != .call_expression {
			continue
		}
		stats.checked++
		callee := rh_child(t, step.node, .callee)
		object := rh_child(t, callee, .object)
		if rea_typ(t, callee) != .member_expression || rea_typ(t, object) != .identifier
			|| rh_name(t, object) !in object_names
			|| rh_name(t, rh_child(t, callee, .property)) != 'render' {
			continue
		}
		if rea_typ(t, t.nodes[step.node].parent) in [.variable_declarator, .property,
			.return_statement, .arrow_function_expression, .assignment_expression] {
			findings << Finding{
				stmt:       c.es_tree_position(t, callee)
				message_id: 'noReturnValue'
				data:       {
					'node': rh_name(t, object)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
