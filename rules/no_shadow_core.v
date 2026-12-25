module rules

import estree
import json2
import offsets
import time
import treesitter { node_field, node_kind, node_start }

// Port of the `no-shadow` rule of ESLint 10.17.0, with its options; typescript-eslint's rule of the same
// name, with the helpers both have, is in no_shadow.v.

const censh_messages = {
	'noShadow':       "'{{name}}' is already declared in the upper scope on line {{shadowedLine}} column {{shadowedColumn}}."
	'noShadowGlobal': "'{{name}}' is already a global variable."
}

// censh_function_types are the nodes of ALLOWED_FUNCTION_VARIABLE_DEF_TYPES: functions without a body
// (a TSEmptyBodyFunctionExpression is a method signature in a class).
const censh_function_types = ['call_signature', 'function_type', 'method_signature',
	'abstract_method_signature', 'function_signature', 'construct_signature', 'constructor_type']

fn censh_options(options []json2.Any) !NshOptions {
	return nsh_options_of(core_no_shadow, options)
}

fn (mut c Checker) lint_core_no_shadow(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := censh_options(c.rule_options(core_no_shadow))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tree := c.scope_tree(root)
	definition_file := abs_path.ends_with('.d.ts') || abs_path.ends_with('.d.cts')
		|| abs_path.ends_with('.d.mts')
	mut lines := offsets.LineStarts{}
	mut has_lines := false
	mut stack := tree.scopes[tree.global_scope()].children.clone()
	for stack.len > 0 {
		scope := stack.pop()
		stack << tree.scopes[scope].children
		if nsh_is_global_augmentation(tree, scope) {
			continue
		}
		for v in tree.scopes[scope].variables {
			stats.checked++
			shadowed := c.censh_shadowed(t, tree, scope, v, o, definition_file)
			if shadowed < 0 {
				continue
			}
			name := tree.variables[v].name
			place := c.es_binding_position(tree.variables[v].identifiers[0])
			if tree.variables[shadowed].identifiers.len == 0 {
				findings << Finding{
					stmt:       place
					message_id: 'noShadowGlobal'
					data:       {
						'name': name
					}
				}
				continue
			}
			if !has_lines {
				lines = offsets.line_starts(c.src)
				has_lines = true
			}
			line, column := c.line_column(lines, node_start(tree.variables[shadowed].identifiers[0]))
			findings << Finding{
				stmt:       place
				message_id: 'noShadow'
				data:       {
					'name':           name
					'shadowedLine':   line.str()
					'shadowedColumn': column.str()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// censh_shadowed ports the checks of checkForShadows for one variable of a scope: the variable it
// shadows when that is reported, or -1.
fn (mut c Checker) censh_shadowed(t &estree.EsTree, tree &ScopeTree, scope int, v int, o NshOptions, definition_file bool) int {
	variable := tree.variables[v]
	if variable.identifiers.len == 0 || variable.name == 'this' || variable.name in o.allow {
		return -1
	}
	// isDuplicatedClassNameVariable and isDuplicatedEnumNameVariable.
	block := tree.scopes[scope].block
	if node_kind(block) in ['class_declaration', 'abstract_class_declaration', 'enum_declaration'] {
		if name := node_field(block, 'name') {
			if node_key(name) == node_key(variable.identifiers[0]) {
				return -1
			}
		}
	}
	if definition_file && variable.defs.any(nsh_is_declared(it)) {
		return -1
	}
	upper := tree.scopes[scope].upper
	if upper < 0 {
		return -1
	}
	shadowed := tree.find_variable(upper, variable.name, -1)
	if shadowed < 0 {
		return -1
	}
	outer := tree.variables[shadowed]
	if (outer.identifiers.len == 0 && !(o.builtin_globals && nsh_is_eslint_global(outer)))
		|| nsh_is_on_initializer(variable, outer)
		|| (o.ignore_on_initialization && nsh_is_init_pattern(tree, variable, outer, true))
		|| (o.hoist != 'all' && c.nsh_is_in_tdz(variable, outer, o))
		|| c.censh_is_type_value_shadow(t, variable, outer, o)
		|| (o.ignore_function_type_parameter_name_value_shadow
			&& variable.defs.any(node_kind(it.node) in censh_function_types)) {
		return -1
	}
	identifier := c.es_index_of(t, variable.identifiers[0]) or { return shadowed }
	// isTypeParameterOfStaticMethod: whatever `static` member the function (or class) is the value of.
	declaration := ceu_parent(t, ceu_parent(t, identifier))
	if ceu_is_type(t, declaration, .ts_type_parameter_declaration)
		&& ceu_flag(t, ceu_parent(t, ceu_parent(t, declaration)), .static_) {
		return -1
	}
	if c.censh_is_external_declaration_merging(t, identifier, outer) {
		return -1
	}
	return shadowed
}

// censh_is_type_value_shadow ports isTypeValueShadow: `import type X = require('x')` is a type import too.
fn (mut c Checker) censh_is_type_value_shadow(t &estree.EsTree, variable ScopeVariable, shadowed ScopeVariable, o NshOptions) bool {
	if o.ignore_type_value_shadow && shadowed.defs.len > 0
		&& shadowed.defs[0].kind == .import_binding {
		declaration := ceu_parent(t, c.es_index_of(t, shadowed.defs[0].name) or { -1 })
		if ceu_is_type(t, declaration, .ts_import_equals_declaration)
			&& ceu_text(t, declaration, .import_kind) == 'type' {
			return variable.is_value_variable()
		}
	}
	return nsh_is_type_value_shadow(variable, shadowed, o)
}

// censh_is_external_declaration_merging ports isExternalDeclarationMerging: a variable in a module
// declaration with the name of the source its shadowed type is imported from.
fn (mut c Checker) censh_is_external_declaration_merging(t &estree.EsTree, identifier int, shadowed ScopeVariable) bool {
	if shadowed.defs.len == 0 || shadowed.defs[0].kind != .import_binding {
		return false
	}
	mut declaration := c.es_index_of(t, shadowed.defs[0].name) or { return false }
	for declaration >= 0 && t.typ(declaration) != .import_declaration {
		if t.typ(declaration) == .ts_import_equals_declaration {
			return false
		}
		declaration = ceu_parent(t, declaration)
	}
	if declaration < 0 {
		return false
	}
	if ceu_text(t, declaration, .import_kind) != 'type'
		&& !(t.list(declaration, .specifiers) or { []int{} }).any(t.typ(it) == .import_specifier
			&& ceu_text(t, it, .import_kind) == 'type'
			&& ceu_name(t, ceu_child(t, it, .local)) == shadowed.name) {
		return false
	}
	mut module_declaration := ceu_parent(t, identifier)
	for module_declaration >= 0 && t.typ(module_declaration) != .ts_module_declaration {
		module_declaration = ceu_parent(t, module_declaration)
	}
	if module_declaration < 0 {
		return false
	}
	id := ceu_child(t, module_declaration, .id)
	module_name := t.string_of(id, if ceu_is_type(t, id, .literal) {
		estree.Key.value
	} else {
		estree.Key.name
	}) or { return false }
	source := t.string_of(ceu_child(t, declaration, .source), .value) or { return false }
	return source == module_name
}
