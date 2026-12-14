module rules

import jsregexp
import time

// Port of the `react/jsx-pascal-case` rule of eslint-plugin-react 7.37.5: the name of a component is in
// PascalCase.

const rjpc_messages = {
	'usePascalCase':        'Imported JSX component {{name}} must be in PascalCase'
	'usePascalOrSnakeCase': 'Imported JSX component {{name}} must be in PascalCase or SCREAMING_SNAKE_CASE'
}

fn rjpc_is_digit(unit u16) bool {
	return unit >= `0` && unit <= `9`
}

// rjpc_case is 1 for an upper case character, -1 for a lower case one and 0 for what has no case.
fn rjpc_case(unit u16) int {
	upper := jsregexp.js_to_upper([unit])
	lower := jsregexp.js_to_lower([unit])
	if upper == lower {
		return 0
	}
	if upper == [unit] {
		return 1
	}
	return if lower == [unit] { -1 } else { 2 }
}

fn rjpc_is_pascal(name []u16) bool {
	if name.len == 0 || rjpc_case(name[0]) != 1 {
		return false
	}
	rest := name[1..]
	return !rest.any(rjpc_case(it) == 0 && !rjpc_is_digit(it))
		&& rest.any(rjpc_case(it) == -1 || rjpc_is_digit(it))
}

fn rjpc_is_all_caps(name []u16) bool {
	for i, unit in name {
		if rjpc_case(unit) != 1 && !rjpc_is_digit(unit)
			&& !(unit == `_` && i > 0 && i < name.len - 1) {
			return false
		}
	}
	return name.len > 0
}

fn (mut c Checker) lint_react_jsx_pascal_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_jsx_pascal_case, c.rule_options(react_jsx_pascal_case))
	all_caps := rea_flag(options.values, 'allowAllCaps', false)
	underscore := rea_flag(options.values, 'allowLeadingUnderscore', false)
	namespace := rea_flag(options.values, 'allowNamespace', false)
	ignore := jau_json_strings(options.values['ignore'] or { '' })
	globs := rea_globs(ignore) or { []ReaGlob{} }
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element || rea_is_dom_component(t, node) {
			continue
		}
		stats.checked++
		name := jau_element_type(t, node)
		names_of := if name.contains(':') { name.split(':') } else { name.split('.') }
		for part in names_of {
			units := utf16_units(part)
			if units.len == 1 {
				break
			}
			checked := if underscore && part.starts_with('_') { units[1..] } else { units }
			if !rjpc_is_pascal(checked) && !(all_caps && rjpc_is_all_caps(checked))
				&& part !in ignore && !globs.any(it.matches(part)) {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: if all_caps { 'usePascalOrSnakeCase' } else { 'usePascalCase' }
					data:       {
						'name': part
					}
				}
				break
			}
			if namespace {
				break
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
