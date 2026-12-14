module rules

import estree
import time

// Port of the `react/style-prop-object` rule of eslint-plugin-react 7.37.5: the prop `style` is not a
// literal.

const rspo_messages = {
	'stylePropNotObject': 'Style prop value must be an object'
}

// rspo_is_literal is isNonNullaryLiteral.
fn rspo_is_literal(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .literal) && !rea_is_null_literal(t, node)
}

// rspo_is_bad_variable is the test of checkIdentifiers: the variable is declared with a literal.
fn (f &ReaFile) rspo_is_bad_variable(node int) bool {
	return rspo_is_literal(f.t, rh_child(f.t, f.first_definition(node, rh_name(f.t, node)), .init))
}

fn (mut c Checker) lint_react_style_prop_object(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allowed := option_object_of(react_style_prop_object, c.rule_options(react_style_prop_object)).string_list('allow')!
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		mut reported := -1
		if t.typ(node) == .jsx_attribute {
			value := rh_child(t, node, .value)
			if value < 0 || rh_name(t, rh_child(t, node, .name)) != 'style' {
				continue
			}
			stats.checked++
			element := rh_name(t, rh_child(t, t.nodes[node].parent, .name))
			if element != '' && element in allowed {
				continue
			}
			expression := rh_child(t, value, .expression)
			if t.typ(value) != .jsx_expression_container || rspo_is_literal(t, expression) {
				reported = node
			} else if rh_is(t, expression, .identifier) && f.rspo_is_bad_variable(expression) {
				reported = expression
			}
		} else if t.typ(node) == .call_expression {
			arguments := rea_arguments(t, node)
			if arguments.len < 2 || !f.is_create_element(node) {
				continue
			}
			stats.checked++
			component := rh_name(t, arguments[0])
			if (component != '' && component in allowed)
				|| t.typ(arguments[1]) != .object_expression {
				continue
			}
			for property in t.list(arguments[1], .properties) or { []int{} } {
				if rh_name(t, rh_child(t, property, .key)) != 'style'
					|| t.flag(property, .computed) or { false } {
					continue
				}
				value := rh_child(t, property, .value)
				if rspo_is_literal(t, value)
					|| (rh_is(t, value, .identifier) && f.rspo_is_bad_variable(value)) {
					reported = value
				}
				break
			}
		}
		if reported >= 0 {
			findings << Finding{
				stmt:       c.es_tree_position(t, reported)
				message_id: 'stylePropNotObject'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
