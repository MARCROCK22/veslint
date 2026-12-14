module rules

import estree
import time

// Port of the `react/require-render-return` rule of eslint-plugin-react 7.37.5: the `render` of a
// class component has a `return`.

const rrrr_messages = {
	'noRenderReturn': 'Your render method should have a return statement'
}

// rrrr_render_method is findRenderMethod, -1 for none.
fn rrrr_render_method(t &estree.EsTree, node int) int {
	for property in rea_component_properties(t, node) {
		if rea_property_name(t, property) == 'render'
			&& rea_is_function_expression(t, rh_child(t, property, .value)) {
			return property
		}
	}
	return -1
}

fn (mut c Checker) lint_react_require_render_return(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		if step.leave {
			continue
		}
		if rea_typ(t, node) == .return_statement {
			mut depth := 0
			mut ancestor := t.nodes[node].parent
			for ancestor >= 0 {
				if rea_is_function_type(rea_typ(t, ancestor)) {
					depth++
				}
				if depth > 1 {
					break
				}
				if rea_typ(t, ancestor) in [.method_definition, .property, .property_definition,
					.accessor_property, .ts_abstract_method_definition,
					.ts_abstract_property_definition, .ts_abstract_accessor_property]
					&& rea_property_name(t, ancestor) == 'render' {
					d.mark(node, 'hasReturnStatement', true)
				}
				ancestor = t.nodes[ancestor].parent
			}
		} else if rea_typ(t, node) == .arrow_function_expression && t.flag(node, .expression) or { true }
			&& rea_property_name(t, t.nodes[node].parent) == 'render' {
			d.mark(node, 'hasReturnStatement', true)
		}
	}
	if d.failed {
		return []
	}
	for component in d.list() {
		stats.checked++
		method := rrrr_render_method(t, component.node)
		if method >= 0 && !component.marks['hasReturnStatement']
			&& (f.is_es5_component(component.node) || f.is_es6_component(component.node)) {
			findings << Finding{
				stmt:       c.es_tree_position(t, method)
				message_id: 'noRenderReturn'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
