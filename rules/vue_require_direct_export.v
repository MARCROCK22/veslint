module rules

import estree
import json2
import time

// Port of the `vue/require-direct-export` rule of eslint-plugin-vue 10.14.0 (option
// `disallowFunctionalComponentFunction`): in a Vue file (.vue, .jsx, .tsx), an `export default`
// of something else than an object literal, `defineComponent({…})` or `Vue.extend({…})`; a
// function that returns something (a Vue 3 functional component) is allowed, unless the option
// says so.

const vue_require_direct_export_messages = {
	'expectedDirectExport': 'Expected the component literal to be directly exported.'
}

const vrde_function_types = [estree.NodeType.function_expression, .function_declaration,
	.arrow_function_expression]

fn vue_require_direct_export_options(options []json2.Any) !bool {
	o := option_object(vue_require_direct_export, options, ['disallowFunctionalComponentFunction'])!
	value := o.values['disallowFunctionalComponentFunction'] or { return false }
	return value is bool && value
}

fn (mut c Checker) lint_vue_require_direct_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	disallow_functional := vue_require_direct_export_options(c.rule_options(vue_require_direct_export))!
	mut findings := []Finding{}
	s := c.vue_script(root, abs_path) or { return findings }
	if !s.is_vue_file {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	// The body of the last function an `export default` had (maybeVue3Functional), and whether it
	// returns something: they stay for the exports after it, in a namespace or a module.
	mut functional_body := -1
	mut has_return_argument := false
	mut bodies := []int{}
	for step in t.steps() {
		node := step.node
		parent := t.nodes[node].parent
		typ := t.typ(node)
		is_function_body := !disallow_functional && typ == .block_statement && parent >= 0
			&& t.typ(parent) in vrde_function_types && (t.node(parent, .body) or { -1 }) == node
		if step.leave {
			if is_function_body && bodies.len > 0 {
				bodies.pop()
			} else if typ == .export_default_declaration && functional_body >= 0
				&& !has_return_argument {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'expectedDirectExport'
				}
			}
			continue
		}
		if is_function_body && functional_body >= 0 {
			bodies << node
		} else if typ == .return_statement && bodies.len > 0 && bodies.last() == functional_body
			&& t.node(node, .argument) != none {
			has_return_argument = true
		}
		if parent < 0 || t.typ(parent) != .export_default_declaration {
			continue
		}
		stats.checked++
		if typ == .object_expression || vrde_is_component_call(t, node) {
			continue
		}
		if !disallow_functional && typ in vrde_function_types {
			body := t.node(node, .body) or { -1 }
			// An arrow function with an expression body is allowed; another function must return
			// something (`ExportDefaultDeclaration:exit`).
			if typ != .arrow_function_expression || (body >= 0 && t.typ(body) == .block_statement) {
				functional_body = body
				has_return_argument = false
			}
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, parent)
			message_id: 'expectedDirectExport'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// vrde_is_component_call: `defineComponent({…})` or `Vue.extend({…})`.
fn vrde_is_component_call(t &estree.EsTree, node int) bool {
	if t.typ(node) != .call_expression {
		return false
	}
	args := t.list(node, .arguments) or { []int{} }
	if args.len == 0 || t.typ(args[0]) != .object_expression {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	if t.typ(callee) == .identifier {
		return (t.string_of(callee, .name) or { '' }) == 'defineComponent'
	}
	if t.typ(callee) == .member_expression {
		object := t.node(callee, .object) or { return false }
		property := t.node(callee, .property) or { return false }
		return t.typ(object) == .identifier && (t.string_of(object, .name) or { '' }) == 'Vue'
			&& t.typ(property) == .identifier && (t.string_of(property, .name) or { '' }) == 'extend'
	}
	return false
}
