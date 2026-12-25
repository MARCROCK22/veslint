module rules

import estree
import json2
import time

// Port of the `vue/match-component-import-name` rule of eslint-plugin-vue 10.14.0 (option
// `ignoreConflictingNames`: not when the name is that of another declaration of the file): a
// property of the `components` option of a component whose value is an Identifier and whose name
// is neither its PascalCase nor its kebab-case.

const vue_match_component_import_name_messages = {
	'unexpected': 'Component alias {{importedName}} should be one of: {{expectedName}}.'
}

fn vmcin_options(options []json2.Any) !bool {
	o := option_object(vue_match_component_import_name, options, ['ignoreConflictingNames'])!
	return o.bool_value('ignoreConflictingNames')!
}

fn (mut c Checker) lint_vue_match_component_import_name(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	ignore_conflicting := vmcin_options(c.rule_options(vue_match_component_import_name))!
	mut findings := []Finding{}
	s := c.vue_script(root, abs_path) or { return findings }
	t := c.es_tree(root, abs_path) or { return findings }
	for obj in s.objects_of(vue_component_object_types) {
		components := vue_find_property(t, obj, 'components', none)
		if components < 0 || t.typ(vue_property_value(t, components)) != .object_expression {
			continue
		}
		for property in t.list(vue_property_value(t, components), .properties) or { []int{} } {
			if t.typ(property) == .spread_element {
				continue
			}
			value := vue_property_value(t, property)
			if value < 0 || t.typ(value) != .identifier || (t.flag(property, .computed) or { false }) {
				continue
			}
			stats.checked++
			imported_name := vue_static_property_name(t, property) or { '' }
			name := t.string_of(value, .name) or { '' }
			expected := [vue_pascal_case(name), vue_kebab_case(name)]
			if imported_name !in expected && !(ignore_conflicting
				&& c.vmcin_is_conflicting(root, t, property, imported_name)) {
				findings << Finding{
					stmt:       c.es_tree_position(t, property)
					message_id: 'unexpected'
					data:       {
						'importedName': imported_name
						'expectedName': expected.join(', ')
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// vmcin_is_conflicting is isConflictingName: the registered name would be right for a component
// imported under its PascalCase form, and that name is already declared.
fn (mut c Checker) vmcin_is_conflicting(root C.vt_node, t &estree.EsTree, node int, registered string) bool {
	name := vue_pascal_case(registered)
	if registered !in [name, vue_kebab_case(name)] {
		return false
	}
	tree := c.scope_tree(root)
	v := tree.find_variable(tree.get_scope(t.nodes[node].ts), name, -1)
	return v >= 0 && tree.variables[v].defs.len > 0
}
