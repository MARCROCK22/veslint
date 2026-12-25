module rules

import estree
import json2
import time

// Port of the `import-x/prefer-default-export` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_prefer_default_export_messages = {
	'single': 'Prefer default export on a file with single export.'
	'any':    'Prefer default export to be present on every file that has export.'
}

fn ix_prefer_default_export_options(options []json2.Any) !string {
	target := option_object(import_x_prefer_default_export, options, ['target'])!.string_value('target',
		['single', 'any'])!
	return if target == '' { 'single' } else { target }
}

// ix_captured_names ports captureDeclaration: how many names a pattern exports, with a rest element of
// an object, which has no `value`, as one.
fn ix_captured_names(t &estree.EsTree, node int) int {
	if node < 0 {
		return 1
	}
	mut count := 0
	match t.typ(node) {
		.object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				count += ix_captured_names(t, prm_child(t, property, .value))
			}
		}
		.array_pattern {
			for element in t.list(node, .elements) or { []int{} } {
				if element >= 0 {
					count += ix_captured_names(t, element)
				}
			}
		}
		.assignment_pattern {
			count = ix_captured_names(t, prm_child(t, node, .left))
		}
		.rest_element {
			count = ix_captured_names(t, prm_child(t, node, .argument))
		}
		else {
			count = 1
		}
	}
	return count
}

fn (mut c Checker) lint_import_x_prefer_default_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	target := ix_prefer_default_export_options(c.rule_options(import_x_prefer_default_export))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut count := 0
	mut last := -1
	for node in ix_nodes(t, [.export_default_declaration, .export_all_declaration,
		.export_named_declaration, .export_specifier]) {
		stats.checked++
		match t.typ(node) {
			.export_named_declaration {
				declaration := prm_child(t, node, .declaration)
				if declaration < 0 {
					continue
				}
				if t.typ(declaration) in [.ts_type_alias_declaration, .ts_interface_declaration] {
					return findings
				}
				if declarators := t.list(declaration, .declarations) {
					for declarator in declarators {
						count += ix_captured_names(t, prm_child(t, declarator, .id))
					}
				} else {
					count++
				}
				last = node
			}
			.export_specifier {
				if ix_value(t, prm_child(t, node, .exported)) == 'default' {
					return findings
				}
				count++
				last = node
			}
			.export_all_declaration {
				// `export * as ns from` exports one name, and `export * from` the ones nobody counts.
				exported := prm_child(t, node, .exported)
				if exported < 0 || ix_value(t, exported) == 'default'
					|| t.string_of(node, .export_kind) or { '' } == 'type' {
					return findings
				}
				count++
				last = node
			}
			else {
				return findings
			}
		}
	}
	if last >= 0 && ((target == 'single' && count == 1) || (target == 'any' && count > 0)) {
		findings << Finding{
			stmt:       c.es_tree_position(t, last)
			message_id: target
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
