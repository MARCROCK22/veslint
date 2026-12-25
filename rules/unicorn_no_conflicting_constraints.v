module rules

import estree
import math
import time

// Port of the `unicorn/no-conflicting-constraints` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options) for JSX: its listeners of CSS and HTML files have nothing to do in TypeScript.

const uncco_messages = {
	'no-conflicting-constraints/css':  'Conflicting constraints for `{{feature}}`: `{{lower}}` and `{{upper}}` cannot both be satisfied.'
	'no-conflicting-constraints/html': '`{{minimum}}` must not be greater than `{{maximum}}`.'
}

const uncco_text_input_types = ['text', 'search', 'url', 'tel', 'email', 'password']

// UnccoAttribute is an attribute of the element: its last expression, and its value if it is static.
struct UnccoAttribute {
	node  int = -1 // -1: the attribute is repeated
	value ?JsAny
}

fn (mut c Checker) lint_unicorn_no_conflicting_constraints(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		tag := unweb_jsx_name(t, t.node(node, .name) or { continue })
		if tag !in ['input', 'textarea']
			|| (t.list(node, .attributes) or { continue }).any(t.typ(it) == .jsx_spread_attribute) {
			continue
		}
		attributes := c.uncco_attributes(mut ctx, node)
		mut is_length := true
		if tag == 'input' {
			mut typ := ''
			if attribute := attributes['type'] {
				value := attribute.value or { continue }
				if value.kind != .string_ {
					continue
				}
				typ = unweb_js_lower(stv_units_string(value.units))
			}
			is_length = typ == '' || typ in uncco_text_input_types
			if !is_length && typ !in ['number', 'range'] {
				continue
			}
		}
		minimum_name := if is_length { 'minLength' } else { 'min' }
		maximum_name := if is_length { 'maxLength' } else { 'max' }
		minimum := uncco_number(attributes[minimum_name] or { continue }, is_length) or { continue }
		maximum := uncco_number(attributes[maximum_name] or { continue }, is_length) or { continue }
		if minimum <= maximum {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, attributes[maximum_name].node)
			message_id: 'no-conflicting-constraints/html'
			data:       {
				'minimum': minimum_name
				'maximum': maximum_name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncco_attributes ports getJsxAttributes.
fn (mut c Checker) uncco_attributes(mut ctx UnCtx, element int) map[string]UnccoAttribute {
	t := ctx.t
	mut out := map[string]UnccoAttribute{}
	for attribute in t.list(element, .attributes) or { []int{} } {
		name := unweb_jsx_attribute_name(t, attribute)
		if name !in ['type', 'min', 'max', 'minLength', 'maxLength'] {
			continue
		}
		if name in out {
			out[name] = UnccoAttribute{}
			continue
		}
		value := t.node(attribute, .value) or {
			out[name] = UnccoAttribute{
				node: attribute
			}
			continue
		}
		if t.typ(value) != .jsx_expression_container {
			out[name] = UnccoAttribute{
				node:  value
				value: uncco_literal(t, value)
			}
			continue
		}
		expression := t.node(value, .expression) or { value }
		out[name] = if result := c.un_static_value_for_control_flow(mut ctx, expression) {
			UnccoAttribute{
				node:  expression
				value: result.value
			}
		} else {
			UnccoAttribute{
				node: expression
			}
		}
	}
	return out
}

fn uncco_literal(t &estree.EsTree, node int) ?JsAny {
	return js_any_string(utf16_units(un_static_string_value(t, node)?))
}

// uncco_number ports getHtmlNumber: `^\d+$` for a length, and
// `^-?(?:\d+(?:\.\d+)?|\.\d+)(?:e[+\-]?\d+)?$` for another number.
fn uncco_number(attribute UnccoAttribute, is_length bool) ?f64 {
	value := attribute.value?
	if value.kind !in [.string_, .number_] {
		return none
	}
	text := js_any_string_value(value)?
	if (is_length && (text == '' || uncco_digits(text, 0) != text.len))
		|| (!is_length && !uncco_is_number(text)) {
		return none
	}
	number := js_string_to_number(text)
	if math.is_inf(number, 0) || math.is_nan(number)
		|| (is_length && number > 9007199254740991.0) {
		return none
	}
	return number
}

// uncco_digits is the end of the digits at `from`.
fn uncco_digits(s string, from int) int {
	mut i := from
	for i < s.len && s[i].is_digit() {
		i++
	}
	return i
}

fn uncco_is_number(s string) bool {
	mut i := if s.starts_with('-') { 1 } else { 0 }
	integer := uncco_digits(s, i)
	has_integer := integer > i
	i = integer
	if i < s.len && s[i] == `.` {
		fraction := uncco_digits(s, i + 1)
		if fraction == i + 1 {
			return false
		}
		i = fraction
	} else if !has_integer {
		return false
	}
	if i < s.len && s[i] in [`e`, `E`] {
		i++
		if i < s.len && s[i] in [`+`, `-`] {
			i++
		}
		exponent := uncco_digits(s, i)
		if exponent == i {
			return false
		}
		i = exponent
	}
	return i == s.len
}
