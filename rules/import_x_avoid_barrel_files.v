module rules

import estree
import json2
import time

// Port of the `import-x/avoid-barrel-files` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_avoid_barrel_files_messages = {
	'avoidBarrel': 'Avoid barrel files, they slow down performance, and cause large module graphs with modules that go unused.'
}

// IxSurface is ModuleSurface of src/utils/barrel-file.ts: the names a module exports and the ones it
// declares, at its top level.
struct IxSurface {
mut:
	exports      int
	declarations int
}

// is_barrel ports isBarrelFileSurface.
fn (s IxSurface) is_barrel(amount f64) bool {
	return s.exports > s.declarations && f64(s.exports) > amount
}

// ix_binds_name ports bindsName: `{}`, `[,]` and `{ a: {} }` bind nothing.
fn ix_binds_name(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	return match t.typ(node) {
		.identifier {
			true
		}
		.object_pattern {
			(t.list(node, .properties) or { []int{} }).any(ix_binds_name(t, prm_child(t, it, if t.typ(it) == .rest_element {
				estree.Key.argument
			} else {
				estree.Key.value
			})))
		}
		.array_pattern {
			(t.list(node, .elements) or { []int{} }).any(ix_binds_name(t, it))
		}
		.assignment_pattern {
			ix_binds_name(t, prm_child(t, node, .left))
		}
		.rest_element {
			ix_binds_name(t, prm_child(t, node, .argument))
		}
		else {
			false
		}
	}
}

// ix_statement_surface ports countStatement.
fn ix_statement_surface(t &estree.EsTree, node int) IxSurface {
	match t.typ(node) {
		.export_named_declaration {
			type_only := t.string_of(node, .export_kind) or { '' } == 'type'
			mut surface := IxSurface{}
			declaration := prm_child(t, node, .declaration)
			if declaration >= 0 {
				match t.typ(declaration) {
					.variable_declaration {
						declarators := t.list(declaration, .declarations) or { []int{} }
						surface.declarations = declarators.len
						surface.exports = declarators.filter(ix_binds_name(t, prm_child(t, it, .id))).len
					}
					.ts_import_equals_declaration {
						surface.exports = 1
					}
					else {
						surface.exports = 1
						surface.declarations = 1
					}
				}
			}
			if type_only {
				surface.exports = 0
			} else {
				for specifier in t.list(node, .specifiers) or { []int{} } {
					if t.string_of(specifier, .export_kind) or { '' } != 'type' {
						surface.exports++
					}
				}
			}
			return surface
		}
		.export_all_declaration {
			return IxSurface{
				exports: if t.string_of(node, .export_kind) or { '' } == 'type' { 0 } else { 1 }
			}
		}
		.ts_export_assignment {
			return IxSurface{1, 0}
		}
		.export_default_declaration {
			declaration := prm_child(t, node, .declaration)
			return match t.typ(declaration) {
				.function_declaration, .class_declaration { IxSurface{1, 1} }
				.call_expression { IxSurface{0, 1} }
				.object_expression {
					IxSurface{(t.list(declaration, .properties) or {
						[]int{}
					}).len, 0}
				}
				else { IxSurface{1, 0} }
			}
		}
		.variable_declaration {
			return IxSurface{0, (t.list(node, .declarations) or { []int{} }).len}
		}
		.function_declaration, .ts_declare_function, .class_declaration, .ts_enum_declaration,
		.ts_module_declaration, .ts_type_alias_declaration, .ts_interface_declaration {
			return IxSurface{0, 1}
		}
		else {
			return IxSurface{}
		}
	}
}

// ix_module_surface ports countModuleSurface.
fn ix_module_surface(t &estree.EsTree) IxSurface {
	mut surface := IxSurface{}
	for statement in ix_body(t, t.root) {
		s := ix_statement_surface(t, statement)
		surface.exports += s.exports
		surface.declarations += s.declarations
	}
	return surface
}

fn ix_avoid_barrel_files_options(options []json2.Any) !f64 {
	o := option_object(import_x_avoid_barrel_files, options, [
		'amountOfExportsToConsiderModuleAsBarrel',
	])!
	return ix_number(o, 'amountOfExportsToConsiderModuleAsBarrel', 3)
}

// ix_number reads a number option; `missing` when it is not given.
fn ix_number(o OptionObject, key string, missing f64) !f64 {
	value := o.values[key] or { return missing }
	if value is string || value is bool || value is json2.Null || value is []json2.Any
		|| value is map[string]json2.Any {
		return error('option `${key}` of `${o.rule}` must be a number')
	}
	return value.f64()
}

fn (mut c Checker) lint_import_x_avoid_barrel_files(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	amount := ix_avoid_barrel_files_options(c.rule_options(import_x_avoid_barrel_files))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	stats.checked++
	if !c.is_svelte() && ix_module_surface(t).is_barrel(amount) {
		findings << Finding{
			stmt:       c.ix_program_position(t)
			message_id: 'avoidBarrel'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
