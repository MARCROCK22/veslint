module rules

import estree
import json2
import time

// Port of the `react/require-optimization` rule of eslint-plugin-react 7.37.5: the components have a
// `shouldComponentUpdate`, or what stands for it.

const rreo_messages = {
	'noShouldComponentUpdate': 'Component is not optimized. Please add a shouldComponentUpdate method.'
}

fn rreo_check_options(options []json2.Any) ! {
	rreo_allow_decorators(options)!
}

fn rreo_allow_decorators(options []json2.Any) ![]string {
	o := option_object(react_require_optimization, options, ['allowDecorators'])!
	return o.string_list('allowDecorators')
}

// rreo_is_optimized: a class with the decorator `@reactMixin.decorate(PureRenderMixin)` or one of
// those allowed.
fn rreo_has_decorator(t &estree.EsTree, node int, allowed []string) bool {
	for decorator in t.list(node, .decorators) or { []int{} } {
		expression := rh_child(t, decorator, .expression)
		name := rh_name(t, expression)
		if name != '' && name in allowed {
			return true
		}
		callee := rh_child(t, expression, .callee)
		arguments := t.list(expression, .arguments) or { []int{} }
		if rh_name(t, rh_child(t, callee, .object)) == 'reactMixin'
			&& rh_name(t, rh_child(t, callee, .property)) == 'decorate' && arguments.len > 0
			&& rh_name(t, arguments[0]) == 'PureRenderMixin' {
			return true
		}
	}
	return false
}

fn (mut c Checker) lint_react_require_optimization(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allowed := rreo_allow_decorators(c.rule_options(react_require_optimization))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		if step.leave {
			continue
		}
		node := step.node
		optimized := match rea_typ(t, node) {
			.arrow_function_expression, .function_declaration, .function_expression {
				!f.in_class_declaration(node)
			}
			.class_declaration {
				rreo_has_decorator(t, node, allowed) || f.is_pure_component(node)
			}
			.method_definition {
				rh_name(t, rh_child(t, node, .key)) == 'shouldComponentUpdate'
			}
			.object_expression {
				(t.list(node, .properties) or { []int{} }).any(rreo_is_optimizing(t, it))
			}
			else {
				false
			}
		}
		if optimized {
			d.mark(node, 'hasSCU', true)
		}
	}
	if d.failed {
		return []
	}
	mut findings := []Finding{}
	for component in d.list() {
		stats.checked++
		if !component.marks['hasSCU'] {
			findings << Finding{
				stmt:       c.es_tree_position(t, component.node)
				message_id: 'noShouldComponentUpdate'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rreo_is_optimizing: `shouldComponentUpdate`, or `mixins: [PureRenderMixin]`.
fn rreo_is_optimizing(t &estree.EsTree, property int) bool {
	name := rh_name(t, rh_child(t, property, .key))
	return name == 'shouldComponentUpdate' || (name == 'mixins'
		&& (t.list(rh_child(t, property, .value), .elements) or { []int{} }).any(rh_name(t, it) == 'PureRenderMixin'))
}
