module rules

import estree
import json2
import time

// Port of the `react/display-name` rule of eslint-plugin-react 7.37.5: the components have a name,
// and the contexts a `displayName`.

const rdnm_messages = {
	'noDisplayName':        'Component definition is missing display name'
	'noContextDisplayName': 'Context definition is missing display name'
}

struct RdnmOptions {
	ignore_transpiler_name bool
	check_contexts         bool
}

struct RdnmContext {
	node int
mut:
	named bool
}

fn rdnm_check_options(options []json2.Any) ! {
	rdnm_options(options)!
}

fn rdnm_options(options []json2.Any) !RdnmOptions {
	o := option_object(react_display_name, options, ['ignoreTranspilerName', 'checkContextObjects'])!
	return RdnmOptions{
		ignore_transpiler_name: o.bool_value('ignoreTranspilerName')!
		check_contexts:         o.bool_value('checkContextObjects')!
	}
}

// rdnm_has_transpiler_name is hasTranspilerName.
fn (f &ReaFile) rdnm_has_transpiler_name(node int) bool {
	t := f.t
	parent := t.nodes[node].parent
	outer := if parent >= 0 { t.nodes[parent].parent } else { -1 }
	typ := rea_typ(t, node)
	if typ == .object_expression {
		if rh_is(t, outer, .assignment_expression) {
			left := rh_child(t, outer, .left)
			object := rh_child(t, left, .object)
			if object < 0 || rh_name(t, object) != 'module'
				|| rh_name(t, rh_child(t, left, .property)) != 'exports' {
				return true
			}
		}
		return rh_is(t, outer, .variable_declarator)
	}
	if typ != .arrow_function_expression && rh_name(t, rh_child(t, node, .id)) != '' {
		return true
	}
	return rea_is_function_expression(t, node) && rea_typ(t, parent) in [
		.variable_declarator,
		.property,
	]
		&& (outer < 0 || !f.is_es5_component(outer))
}

// rdnm_context_name is the name of the variable a context is given to, as isCreateContext sees it.
fn rdnm_context_name(t &estree.EsTree, node int) ?string {
	mut value := rh_child(t, node, .init)
	mut target := rh_child(t, node, .id)
	if rea_typ(t, node) == .expression_statement {
		expression := rh_child(t, node, .expression)
		if rea_typ(t, expression) != .assignment_expression || t.string_of(expression, .operator) or {
			''
		} != '=' {
			return none
		}
		value = rh_child(t, expression, .right)
		target = rh_child(t, expression, .left)
	}
	callee := rh_child(t, value, .callee)
	if (rh_is(t, value, .call_expression) && rh_name(t, callee) == 'createContext')
		|| (rh_is(t, callee, .member_expression)
			&& rh_name(t, rh_child(t, callee, .property)) == 'createContext'
			&& (rh_is(t, value, .call_expression) || rea_typ(t, node) == .variable_declarator)) {
		return rh_name(t, target)
	}
	return none
}

fn (mut c Checker) lint_react_display_name(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rdnm_options(c.rule_options(react_display_name))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	check_contexts := options.check_contexts && f.version_at_least(16, 3, 0)
	mut contexts := map[string]RdnmContext{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		if step.leave {
			continue
		}
		node := step.node
		match rea_typ(t, node) {
			.expression_statement, .variable_declarator {
				if check_contexts {
					if name := rdnm_context_name(t, node) {
						contexts[name] = RdnmContext{
							node: node
						}
					}
				}
			}
			.property_definition {
				if rea_is_display_name(t, node) {
					d.mark(node, 'hasDisplayName', true)
				}
			}
			.method_definition {
				if rea_is_display_name(t, rh_child(t, node, .key)) {
					d.mark(node, 'hasDisplayName', true)
				}
			}
			.member_expression {
				if !rea_is_display_name(t, rh_child(t, node, .property)) {
					continue
				}
				name := rh_name(t, rh_child(t, node, .object))
				if name != '' && name in contexts {
					contexts[name].named = true
				}
				component := d.related_component(node) or { continue }
				d.mark(rea_unwrap_as(t, component.node), 'hasDisplayName', true)
			}
			.function_expression, .function_declaration, .arrow_function_expression {
				if !options.ignore_transpiler_name && f.rdnm_has_transpiler_name(node) {
					d.get(node) or { continue }
					d.mark(node, 'hasDisplayName', true)
				}
			}
			.class_expression, .class_declaration {
				if !options.ignore_transpiler_name && f.rdnm_has_transpiler_name(node) {
					d.mark(node, 'hasDisplayName', true)
				}
			}
			.object_expression {
				if f.is_es5_component(node) && ((!options.ignore_transpiler_name
					&& f.rdnm_has_transpiler_name(node))
					|| (t.list(node, .properties) or { []int{} }).any(rea_is_display_name(t, rh_child(t, it, .key)))) {
					d.mark(node, 'hasDisplayName', true)
				}
			}
			.call_expression {
				arguments := t.list(node, .arguments) or { []int{} }
				if !d.is_wrapper(node) || arguments.len == 0
					|| !rea_is_function_expression(t, arguments[0]) {
					continue
				}
				if d.component_wrapper(node) < 0 && (options.ignore_transpiler_name
					|| !f.rdnm_has_transpiler_name(arguments[0])) {
					continue
				}
				d.get(node) or { continue }
				d.mark(node, 'hasDisplayName', true)
			}
			else {}
		}
	}
	if d.failed {
		return []
	}
	mut findings := []Finding{}
	// ^0.14.10 || ^15.7.0 || >= 16.12.0
	nested_is_named := f.version_at_least(16, 12, 0)
		|| (f.version_at_least(15, 7, 0) && !f.version_at_least(16, 0, 0))
		|| (f.version_at_least(0, 14, 10) && !f.version_at_least(0, 15, 0))
	for component in d.list() {
		stats.checked++
		if component.marks['hasDisplayName'] {
			continue
		}
		arguments := t.list(component.node, .arguments) or { []int{} }
		if nested_is_named && rh_is(t, component.node, .call_expression) && arguments.len > 0
			&& rea_typ(t, arguments[0]) == .call_expression && d.is_wrapper(component.node) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, component.node)
			message_id: 'noDisplayName'
		}
	}
	for _, context in contexts {
		if !context.named {
			findings << Finding{
				stmt:       c.es_tree_position(t, context.node)
				message_id: 'noContextDisplayName'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
