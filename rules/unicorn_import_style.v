module rules

import estree
import json2
import time

// Port of the `unicorn/import-style` rule of eslint-plugin-unicorn 81.0.2.

const unis_messages = {
	'importStyle':       'Use {{allowedStyles}} import for module `{{moduleName}}`.'
	'importStyleBanned': 'All import styles are disabled for module `{{moduleName}}`. Use the `no-restricted-imports` rule to disallow a module.'
}

const unis_default_styles = {
	'chalk': {
		'default': true
	}
	'path':  {
		'default': true
	}
	'util':  {
		'named': true
	}
}

struct UnisModule {
	allowed []string
	banned  bool // the four styles are false in the options
}

struct UnisOptions {
	styles               map[string]UnisModule
	check_import         bool
	check_dynamic_import bool
	check_export_from    bool
	check_require        bool
}

// unis_flag reads a boolean option with its default.
fn unis_flag(o OptionObject, key string, default_value bool) !bool {
	return if key in o.values { o.bool_value(key)! } else { default_value }
}

fn unis_module(styles map[string]bool) UnisModule {
	mut allowed := []string{}
	for style, is_allowed in styles {
		if is_allowed {
			allowed << style
		}
	}
	return UnisModule{
		allowed: allowed
		banned:  ['unassigned', 'default', 'namespace', 'named'].all(it in styles && !styles[it])
	}
}

fn unis_options(options []json2.Any) !UnisOptions {
	o := option_object(unicorn_import_style, options, ['checkImport', 'checkDynamicImport',
		'checkExportFrom', 'checkRequire', 'extendDefaultStyles', 'styles'])!
	mut styles := map[string]UnisModule{}
	extend := unis_flag(o, 'extendDefaultStyles', true)!
	if extend {
		for name, defaults in unis_default_styles {
			styles[name] = unis_module(defaults)
		}
	}
	if given := o.values['styles'] {
		if given !is map[string]json2.Any {
			return error('option `styles` of `${o.rule}` must be an object')
		}
		for name, value in given.as_map() {
			mut module_styles := map[string]bool{}
			if value is map[string]json2.Any {
				if extend && name in unis_default_styles {
					module_styles = unis_default_styles[name].clone()
				}
				for style, is_allowed in value {
					if is_allowed !is bool {
						return error('option `styles` of `${o.rule}`: `${name}.${style}` must be true or false')
					}
					module_styles[style] = is_allowed.bool()
				}
			} else if value !is bool || value.bool() {
				return error('option `styles` of `${o.rule}`: `${name}` must be false or an object')
			}
			styles[name] = unis_module(module_styles)
		}
	}
	return UnisOptions{
		styles:               styles
		check_import:         unis_flag(o, 'checkImport', true)!
		check_dynamic_import: unis_flag(o, 'checkDynamicImport', true)!
		check_export_from:    unis_flag(o, 'checkExportFrom', false)!
		check_require:        unis_flag(o, 'checkRequire', true)!
	}
}

fn unis_check_options(options []json2.Any) !bool {
	unis_options(options)!
	return true
}

fn (mut c Checker) lint_unicorn_import_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := unis_options(c.rule_options(unicorn_import_style))!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		mut source := -1
		mut styles := []string{}
		mut is_require := false
		match t.typ(node) {
			.import_declaration {
				if options.check_import {
					source = unpromises_child(t, node, .source)
					styles = unis_import_styles(t, node)
				}
			}
			.import_expression {
				if options.check_dynamic_import && !unis_is_assigned_import(t, node) {
					source = unpromises_child(t, node, .source)
					styles = ['unassigned']
				}
			}
			.export_all_declaration {
				if options.check_export_from {
					source = unpromises_child(t, node, .source)
					styles = ['namespace']
				}
			}
			.export_named_declaration {
				if options.check_export_from {
					source = unpromises_child(t, node, .source)
					styles = unis_export_styles(t, node)
				}
			}
			.call_expression {
				if options.check_require
					&& un_is_call(t, node, names: ['require'], arguments_length: 1, optional: false)
					&& un_is_type(t, t.nodes[node].parent, .expression_statement) {
					source = unpromises_list(t, node, .arguments)[0]
					styles = ['unassigned']
					is_require = true
				}
			}
			.variable_declarator {
				init := unpromises_child(t, node, .init)
				if un_is_type(t, init, .await_expression) {
					argument := unpromises_child(t, init, .argument)
					if options.check_dynamic_import && un_is_type(t, argument, .import_expression) {
						source = unpromises_child(t, argument, .source)
					}
				} else if options.check_require
					&& un_is_call(t, init, names: ['require'], minimum_arguments: 1) {
					source = unpromises_list(t, init, .arguments)[0]
					is_require = true
				}
				styles = unis_target_styles(t, unpromises_child(t, node, .id))
			}
			else {
				continue
			}
		}
		stats.checked++
		if source < 0 {
			continue
		}
		name := c.un_string_if_constant_in(t, source) or { continue }
		if name == '' && t.typ(node) == .variable_declarator {
			continue
		}
		if finding := c.unis_problem(t, node, name, styles, is_require, options) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unis_problem ports report.
fn (c &Checker) unis_problem(t &estree.EsTree, node int, name string, styles []string, is_require bool, options UnisOptions) ?Finding {
	allowed := options.styles[name.trim_string_left('node:')] or { return none }
	if allowed.allowed.len == 0 {
		if !allowed.banned {
			return none
		}
		return Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'importStyleBanned'
			data:       {
				'moduleName': name
			}
		}
	}
	// `const x = require('x')` can be the default export: a module of CommonJS or a compiled one.
	namespace := is_require && 'default' in allowed.allowed
	if styles.all(it in allowed.allowed || (namespace && it == 'namespace')) {
		return none
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'importStyle'
		data:       {
			'allowedStyles': unis_list(allowed.allowed)
			'moduleName':    name
		}
	}
}

// unis_list ports `new Intl.ListFormat('en-US', {type: 'disjunction'}).format(list)`.
fn unis_list(list []string) string {
	return match list.len {
		1 { list[0] }
		2 { list.join(' or ') }
		else { '${list[..list.len - 1].join(', ')}, or ${list.last()}' }
	}
}

// unis_is_assigned_import ports isAssignedDynamicImport.
fn unis_is_assigned_import(t &estree.EsTree, node int) bool {
	await_ := t.nodes[node].parent
	if !un_is_type(t, await_, .await_expression) {
		return false
	}
	declarator := t.nodes[await_].parent
	return un_is_type(t, declarator, .variable_declarator)
		&& unpromises_child(t, declarator, .init) == await_
}

// unis_import_styles ports getActualImportDeclarationStyles.
fn unis_import_styles(t &estree.EsTree, node int) []string {
	if t.string_of(node, .import_kind) or { '' } == 'type' {
		return []
	}
	specifiers := unpromises_list(t, node, .specifiers)
	if specifiers.len == 0 {
		return ['unassigned']
	}
	mut styles := []string{}
	for specifier in specifiers {
		match t.typ(specifier) {
			.import_default_specifier {
				styles << 'default'
			}
			.import_namespace_specifier {
				styles << 'namespace'
			}
			.import_specifier {
				if t.string_of(specifier, .import_kind) or { '' } != 'type' {
					styles << unis_name_style(t, unpromises_child(t, specifier, .imported))
				}
			}
			else {}
		}
	}
	return styles
}

fn unis_name_style(t &estree.EsTree, name int) string {
	return if unpromises_name(t, name) == 'default' { 'default' } else { 'named' }
}

// unis_export_styles ports getActualExportDeclarationStyles.
fn unis_export_styles(t &estree.EsTree, node int) []string {
	specifiers := unpromises_list(t, node, .specifiers)
	return if specifiers.len == 0 {
		['unassigned']
	} else {
		specifiers.map(unis_name_style(t, unpromises_child(t, it, .exported)))
	}
}

// unis_target_styles ports getActualAssignmentTargetImportStyles.
fn unis_target_styles(t &estree.EsTree, target int) []string {
	if un_is_type(t, target, .identifier) || un_is_type(t, target, .array_pattern) {
		return ['namespace']
	}
	properties := unpromises_list(t, target, .properties)
	if properties.len == 0 {
		return ['unassigned']
	}
	mut styles := []string{}
	for property in properties {
		key := unpromises_child(t, property, .key)
		if t.typ(property) == .rest_element {
			styles << 'named'
		} else if un_is_type(t, key, .identifier) {
			styles << unis_name_style(t, key)
		}
	}
	return styles
}
