module rules

import estree
import time

// Port of the `react/button-has-type` rule of eslint-plugin-react 7.37.5: a button has a valid `type`.

const rbht_messages = {
	'missingType':    'Missing an explicit type attribute for button'
	'complexType':    'The button type attribute must be specified by a static string or a trivial ternary expression'
	'invalidValue':   '"{{value}}" is an invalid value for button type attribute'
	'forbiddenValue': '"{{value}}" is an invalid value for button type attribute'
}

struct RbhtRule {
	f       &ReaFile
	allowed map[string]bool
mut:
	findings []Finding
}

fn (c &Checker) rbht_report(mut r RbhtRule, node int, message_id string, value string) {
	r.findings << Finding{
		stmt:       c.es_tree_position(r.f.t, node)
		message_id: message_id
		data:       {
			'value': value
		}
	}
}

// rbht_check_value is checkValue. A property of Object.prototype is in the options too.
fn (c &Checker) rbht_check_value(mut r RbhtRule, node int, value string) {
	if value in rea_object_members {
		return
	}
	allowed := r.allowed[value] or {
		c.rbht_report(mut r, node, 'invalidValue', value)
		return
	}
	if !allowed {
		c.rbht_report(mut r, node, 'forbiddenValue', value)
	}
}

// rbht_check_expression is checkExpression.
fn (c &Checker) rbht_check_expression(mut r RbhtRule, node int, expression int) {
	t := r.f.t
	match t.typ(expression) {
		.literal {
			c.rbht_check_value(mut r, node, rea_value_or_null(t, expression))
		}
		.template_literal {
			quasis := t.list(expression, .quasis) or { []int{} }
			if quasis.len != 1 {
				c.rbht_report(mut r, expression, 'complexType', '')
				return
			}
			value := t.get(quasis[0], .value)
			if value is estree.TemplateValue {
				c.rbht_check_value(mut r, node, value.raw)
			}
		}
		.conditional_expression {
			c.rbht_check_expression(mut r, node, rh_child(t, expression, .consequent))
			c.rbht_check_expression(mut r, node, rh_child(t, expression, .alternate))
		}
		else {
			c.rbht_report(mut r, expression, 'complexType', '')
		}
	}
}

fn (mut c Checker) lint_react_button_has_type(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rea_options(c.rule_options(react_button_has_type))
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut r := RbhtRule{
		f:       f
		allowed: {
			'button': rea_flag(options, 'button', true)
			'submit': rea_flag(options, 'submit', true)
			'reset':  rea_flag(options, 'reset', true)
		}
	}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		if t.typ(node) == .jsx_element {
			if rea_element_name(t, node) != 'button' {
				continue
			}
			stats.checked++
			prop := jau_get_prop(t, jau_attributes(t, rh_child(t, node, .opening_element)), 'type')
			if !prop.found {
				c.rbht_report(mut r, node, 'missingType', '')
			} else if prop.value >= 0 && prop.from_spread && t.typ(prop.value) != .literal {
				c.rbht_check_expression(mut r, node, prop.value)
			} else if rh_is(t, prop.value, .jsx_expression_container) {
				c.rbht_check_expression(mut r, node, rh_child(t, prop.value, .expression))
			} else {
				value := c.jau_literal_prop_value(t, prop) or { return [] }
				c.rbht_check_value(mut r, node, utf16_to_string(stv_to_string(value) or { return [] }))
			}
		} else if t.typ(node) == .call_expression {
			arguments := rea_arguments(t, node)
			if arguments.len == 0 || rea_string_value(t, arguments[0]) or { '' } != 'button'
				|| !f.is_create_element(node) {
				continue
			}
			stats.checked++
			property := if arguments.len > 1 && t.typ(arguments[1]) == .object_expression {
				rea_find_property(t, arguments[1], 'type')
			} else {
				-1
			}
			if property < 0 {
				c.rbht_report(mut r, node, 'missingType', '')
			} else {
				c.rbht_check_expression(mut r, node, rh_child(t, property, .value))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return r.findings
}
