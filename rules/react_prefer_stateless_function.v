module rules

import estree
import json2
import time

// Port of the `react/prefer-stateless-function` rule of eslint-plugin-react 7.37.5: a component that
// uses nothing of a class is a function.

const rpsf_messages = {
	'componentShouldBePure': 'Component should be written as a pure function'
}

fn rpsf_check_options(options []json2.Any) ! {
	rpsf_ignore_pure(options)!
}

fn rpsf_ignore_pure(options []json2.Any) !bool {
	o := option_object(react_prefer_stateless_function, options, ['ignorePureComponents'])!
	return o.bool_value('ignorePureComponents')
}

// rpsf_is_redundant_constructor: a constructor that only gives its parameters to `super`.
fn rpsf_is_redundant_constructor(t &estree.EsTree, property int) bool {
	value := rh_child(t, property, .value)
	body := t.list(rh_child(t, value, .body), .body) or { return false }
	if body.len != 1 || rea_typ(t, body[0]) != .expression_statement {
		return false
	}
	call := rh_child(t, body[0], .expression)
	if rea_typ(t, call) != .call_expression || rea_typ(t, rh_child(t, call, .callee)) != .super {
		return false
	}
	params := t.list(value, .params) or { []int{} }
	if params.any(rea_typ(t, it) !in [.identifier, .rest_element]) {
		return false
	}
	arguments := t.list(call, .arguments) or { []int{} }
	if arguments.len == 1 && rea_typ(t, arguments[0]) == .spread_element {
		spread := rh_child(t, arguments[0], .argument)
		if rea_typ(t, spread) == .identifier && rh_name(t, spread) == 'arguments' {
			return true
		}
	}
	if params.len != arguments.len {
		return false
	}
	for i, param in params {
		mut given := param
		mut passed := arguments[i]
		if rea_typ(t, given) == .rest_element && rea_typ(t, passed) == .spread_element {
			given = rh_child(t, given, .argument)
			passed = rh_child(t, passed, .argument)
		}
		if rea_typ(t, given) != .identifier || rea_typ(t, passed) != .identifier
			|| rh_name(t, given) != rh_name(t, passed) {
			return false
		}
	}
	return true
}

fn rpsf_has_other_properties(t &estree.EsTree, node int) bool {
	for property in rea_component_properties(t, node) {
		name := rea_property_name(t, property)
		if name in ['displayName', 'propTypes', 'contextTypes', 'defaultProps', 'render']
			|| (name == 'props' && rh_child(t, property, .type_annotation) >= 0)
			|| (t.string_of(property, .kind) or { '' } == 'constructor'
				&& rpsf_is_redundant_constructor(t, property)) {
			continue
		}
		return true
	}
	return false
}

// rpsf_is_invalid_return: the `render` around the `return` gives what a function cannot.
fn (mut f ReaFile) rpsf_is_invalid_return(node int) bool {
	t := f.t
	mut scope := f.scope_of(node)
	mut method := -1
	for scope >= 0 {
		method = t.nodes[f.blocks[scope]].parent
		if method >= 0 && rea_typ(t, method) in [.method_definition, .property] {
			break
		}
		method = -1
		scope = f.upper(scope)
	}
	if rh_name(t, rh_child(t, method, .key)) != 'render' {
		return false
	}
	// Stateless components can return null since React 15.
	allow_null := f.version_at_least(15, 0, 0)
	if f.is_returning_jsx(node, !allow_null) {
		return false
	}
	argument := rh_child(t, node, .argument)
	value := t.prop(argument, .value) or { return true }
	return !(allow_null && (rea_is_null_literal(t, argument)
		|| (rea_typ(t, argument) == .literal && value.kind == .bool && !value.b)))
}

fn (mut c Checker) lint_react_prefer_stateless_function(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	ignore_pure := rpsf_ignore_pure(c.rule_options(react_prefer_stateless_function))!
	mut f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		if step.leave {
			continue
		}
		node := step.node
		match rea_typ(t, node) {
			.class_declaration, .class_expression {
				if (ignore_pure && f.is_pure_component(node))
					|| (t.list(node, .decorators) or { []int{} }).len > 0 {
					d.mark(node, 'needed', true)
				}
			}
			.variable_declarator {
				id := rh_child(t, node, .id)
				if rea_typ(t, id) == .object_pattern
					&& rh_is(t, rh_child(t, node, .init), .this_expression)
					&& (t.list(id, .properties) or { []int{} }).any(rea_property_name(t, it) !in [
						'props',
						'context',
					]) {
					d.mark(node, 'needed', true)
				}
			}
			.member_expression {
				property := rh_child(t, node, .property)
				if rea_typ(t, rh_child(t, node, .object)) != .this_expression {
					if rh_name(t, property) == 'childContextTypes' {
						component := d.related_component(node) or { continue }
						d.mark(component.node, 'needed', true)
					}
					continue
				}
				mut name := rh_name(t, property)
				if name == '' {
					name = rea_string_value(t, property) or { '' }
				}
				if name !in [
					'props',
					'context',
				] {
					d.mark(node, 'needed', true)
				}
			}
			.jsx_attribute {
				if f.text(rh_child(t, node, .name)) == 'ref' {
					d.mark(node, 'needed', true)
				}
			}
			.return_statement {
				if f.rpsf_is_invalid_return(node) {
					d.mark(node, 'needed', true)
				}
			}
			else {}
		}
	}
	if d.failed {
		return []
	}
	mut findings := []Finding{}
	for component in d.list() {
		stats.checked++
		if !component.marks['needed'] && !rpsf_has_other_properties(t, component.node)
			&& (f.is_es5_component(component.node) || f.is_es6_component(component.node)) {
			findings << Finding{
				stmt:       c.es_tree_position(t, component.node)
				message_id: 'componentShouldBePure'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
