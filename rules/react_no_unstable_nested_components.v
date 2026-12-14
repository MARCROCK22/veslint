module rules

import estree
import json2
import jsregexp
import time

// Port of the `react/no-unstable-nested-components` rule of eslint-plugin-react 7.37.5: a component is
// not made in the render of another one.

const rnun_messages = {
	'error': '{{message}}'
}

struct RnunOptions {
	allow_as_props bool
	pattern        ReaGlob
}

fn rnun_check_options(options []json2.Any) ! {
	rnun_options(options)!
}

fn rnun_options(options []json2.Any) !RnunOptions {
	o := option_object(react_no_unstable_nested_components, options, [
		'customValidators',
		'allowAsProps',
		'propNamePattern',
	])!
	o.string_list('customValidators')!
	pattern := rea_json_string(o.values['propNamePattern'] or { json2.Any('') })
	return RnunOptions{
		allow_as_props: o.bool_value('allowAsProps')!
		pattern:        new_rea_glob(if pattern == '' { 'render*' } else { pattern })!
	}
}

// rnun_closest is getClosestMatchingParent, -1 for none; the Program is not asked.
fn rnun_closest(t &estree.EsTree, node int, matcher fn (int) bool) int {
	mut at := t.nodes[node].parent
	for at >= 0 && rea_typ(t, at) != .program {
		if matcher(at) {
			return at
		}
		at = t.nodes[at].parent
	}
	return -1
}

// rnun_closest_of is getClosestMatchingParent for a type of node.
fn rnun_closest_of(t &estree.EsTree, node int, typ estree.NodeType) int {
	return rnun_closest(t, node, fn [t, typ] (at int) bool {
		return rea_typ(t, at) == typ
	})
}

fn rnun_is_map_call(t &estree.EsTree, node int) bool {
	return rh_name(t, rh_child(t, rh_child(t, node, .callee), .property)) == 'map'
}

// rnun_is_hook_return is isReturnStatementOfHook: what the function given to a hook returns.
fn rnun_is_hook_return(t &estree.EsTree, node int) bool {
	if rea_typ(t, t.nodes[node].parent) != .return_statement {
		return false
	}
	name := rh_name(t, rh_child(t, rnun_closest_of(t, node, .call_expression), .callee))
	return name.len > 3 && name.starts_with('use')
		&& ((name[3] >= `A` && name[3] <= `Z`) || name[3].is_digit())
}

fn (g ReaGlob) matches_name(t &estree.EsTree, node int) bool {
	name := rh_name(t, node)
	return name != '' && g.matches(name)
}

// rnun_in_render_prop is isComponentInRenderProp.
fn rnun_in_render_prop(t &estree.EsTree, node int, pattern ReaGlob) bool {
	parent := t.nodes[node].parent
	if rea_typ(t, parent) == .property && pattern.matches_name(t, rh_child(t, parent, .key)) {
		return true
	}
	if rea_typ(t, parent) == .jsx_expression_container
		&& rea_typ(t, t.nodes[parent].parent) == .jsx_element {
		return true
	}
	container := rnun_closest_of(t, node, .jsx_expression_container)
	if container < 0 || rea_typ(t, t.nodes[container].parent) != .jsx_attribute {
		return false
	}
	name := rh_child(t, t.nodes[container].parent, .name)
	return rea_typ(t, name) == .jsx_identifier
		&& (pattern.matches_name(t, name) || rh_name(t, name) == 'children')
}

// rnun_in_prop is isComponentInProp.
fn (mut d ReaDetect) rnun_in_prop(node int) bool {
	t := d.t
	if rea_typ(t, t.nodes[node].parent) == .property {
		return d.f.is_returning_jsx(node, false)
	}
	attribute := rnun_closest(t, node, fn [t] (at int) bool {
		return rea_typ(t, at) == .jsx_attribute
			&& rh_is(t, rh_child(t, at, .value), .jsx_expression_container)
	})
	if attribute >= 0 {
		return d.f.is_returning_jsx(node, false)
	}
	d.get(node) or { return false }
	f := d.f
	call := rnun_closest(t, node, fn [t, f] (at int) bool {
		return rea_typ(t, at) == .call_expression && f.is_create_element(at)
	})
	if call < 0 {
		return false
	}
	arguments := t.list(call, .arguments) or { []int{} }
	object := rnun_closest_of(t, node, .object_expression)
	return if arguments.len > 1 { arguments[1] == object } else { object < 0 }
}

// rnun_message is the message for a node, '' when it is not reported.
fn (mut d ReaDetect) rnun_message(node int, options RnunOptions) string {
	t := d.t
	parent := t.nodes[node].parent
	in_prop := d.rnun_in_prop(node)
	is_component := d.get(node) != none
	class_component := d.parent_component(node)
	in_class := rh_is(t, class_component, .class_declaration)
	if !is_component && !in_prop {
		stateless := d.parent_stateless_component(node)
		if stateless < 0 || !in_class || d.stateless_component(stateless) < 0
			|| !d.f.is_returning_jsx(node, false) {
			return ''
		}
	}
	if (in_prop && (options.allow_as_props || rnun_in_render_prop(t, node, options.pattern)))
		|| rnun_is_map_call(t, node) || rnun_is_map_call(t, parent) || rnun_is_hook_return(t, node) {
		return ''
	}
	key := rh_child(t, parent, .key)
	if (rea_typ(t, parent) == .property && rea_typ(t, key) == .identifier
		&& options.pattern.matches_name(t, key))
		|| (in_class && rea_typ(t, parent) == .method_definition && rh_name(t, key) == 'render') {
		return ''
	}
	component := d.stateless_component(node)
	if component >= 0 && !d.f.is_returning_jsx(component, false) {
		return ''
	}
	mut outer := parent
	for outer >= 0 && d.get(outer) == none {
		outer = t.nodes[outer].parent
	}
	if outer < 0 || rea_typ(t, outer) == .program {
		return ''
	}
	mut name := rh_name(t, rh_child(t, outer, .id))
	if name == '' && rea_typ(t, outer) == .arrow_function_expression {
		name = rh_name(t, rh_child(t, t.nodes[outer].parent, .id))
	}
	if name != '' {
		first := utf16_units(name)[..1]
		if jsregexp.js_to_lower(first) == first {
			return ''
		}
	}
	shown := if name != '' { ' “${name}” ' } else { ' ' }
	message := 'Do not define components during render. React will see a new component type on every render and destroy the entire subtree’s DOM nodes and state (https://reactjs.org/docs/reconciliation.html#elements-of-different-types). Instead, move this component definition out of the parent component${shown}and pass data as props.'
	return if in_prop && !options.allow_as_props {
		message +
			' If you want to allow component creation in props, set allowAsProps option to true.'
	} else {
		message
	}
}

fn (mut c Checker) lint_react_no_unstable_nested_components(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rnun_options(c.rule_options(react_no_unstable_nested_components))!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		if step.leave || rea_typ(t, node) !in [.function_declaration, .arrow_function_expression,
			.function_expression, .class_declaration, .call_expression] {
			continue
		}
		stats.checked++
		message := d.rnun_message(node, options)
		if message != '' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'error'
				data:       {
					'message': message
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return if d.failed { []Finding{} } else { findings }
}
