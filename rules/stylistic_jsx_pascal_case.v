module rules

import json2
import time

// Port of the `@stylistic/jsx-pascal-case` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`allowAllCaps`, `allowLeadingUnderscore`, `allowNamespace` and `ignore`, names or picomatch
// globs): the name of a component is in PascalCase.

const sjpc_messages = {
	'usePascalCase':        'Imported JSX component {{name}} must be in PascalCase'
	'usePascalOrSnakeCase': 'Imported JSX component {{name}} must be in PascalCase or SCREAMING_SNAKE_CASE'
}

struct SjpcOptions {
	all_caps   bool
	underscore bool
	namespace  bool
	ignore     []string
}

fn sjpc_options(options []json2.Any) !SjpcOptions {
	given := sty_option_object(options, 0)
	return SjpcOptions{
		all_caps:   rea_flag(given, 'allowAllCaps', false)
		underscore: rea_flag(given, 'allowLeadingUnderscore', false)
		namespace:  rea_flag(given, 'allowNamespace', false)
		ignore:     jau_json_strings(given['ignore'] or { json2.Any('') })
	}
}

fn (mut c Checker) lint_stylistic_jsx_pascal_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjpc_options(c.rule_options(stylistic_jsx_pascal_case))!
	mut globs := []SpmGlob{}
	for pattern in options.ignore {
		// ESLint throws with an empty pattern, whatever the file.
		globs << spm_glob(pattern) or { return [] }
	}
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
		for part in name.split(if name.contains(':') { ':' } else { '.' }) {
			units := utf16_units(part)
			if units.len == 1 {
				break
			}
			checked := if options.underscore && part.starts_with('_') { units[1..] } else { units }
			if !rjpc_is_pascal(checked) && !(options.all_caps && rjpc_is_all_caps(checked))
				&& part !in options.ignore && !globs.any(it.matches(part)) {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: if options.all_caps {
						'usePascalOrSnakeCase'
					} else {
						'usePascalCase'
					}
					data:       {
						'name': part
					}
				}
				break
			}
			if options.namespace {
				break
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
