module rules

import estree
import json2
import jsregexp
import time

// Port of the `unicorn/text-encoding-identifier-case` rule of eslint-plugin-unicorn 81.0.2, with
// its fix and its suggestion, for JavaScript and for the `@charset` of CSS.

const uteic_messages = {
	'text-encoding-identifier/error':      'Prefer `{{replacement}}` over `{{value}}`.'
	'text-encoding-identifier/suggestion': 'Replace `{{value}}` with `{{replacement}}`.'
}

fn uteic_options(options []json2.Any) !bool {
	o := option_object(unicorn_text_encoding_identifier_case, options, ['withDash'])!
	return o.bool_value('withDash')!
}

// uteic_replacement ports getReplacement.
fn uteic_replacement(encoding string, with_dash bool) ?string {
	return match jsregexp.lower_case(encoding) {
		'utf-8', 'utf8' {
			if with_dash { 'utf-8' } else { 'utf8' }
		}
		'ascii' { 'ascii' }
		else { none }
	}
}

// uteic_jsx_attribute ports isJsxElementAttributes: the value of one of `attributes` of the JSX
// element `element` (names in lower case).
fn uteic_jsx_attribute(t &estree.EsTree, node int, element string, attributes []string) bool {
	attribute := t.nodes[node].parent
	if attribute < 0 || t.typ(attribute) != .jsx_attribute || t.node(attribute, .value) or { -1 } != node {
		return false
	}
	name := t.node(attribute, .name) or { return false }
	if t.typ(name) != .jsx_identifier || jsregexp.lower_case(t.string_of(name, .name) or { '' }) !in attributes {
		return false
	}
	opening := t.nodes[attribute].parent
	if opening < 0 || t.typ(opening) != .jsx_opening_element
		|| attribute !in (t.list(opening, .attributes) or { []int{} }) {
		return false
	}
	element_name := t.node(opening, .name) or { return false }
	return t.typ(element_name) == .jsx_identifier
		&& jsregexp.lower_case(t.string_of(element_name, .name) or { '' }) == element
}

// uteic_enforce_dash ports shouldEnforceDash.
fn uteic_enforce_dash(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return uteic_jsx_attribute(t, node, 'meta', ['charset'])
		|| uteic_jsx_attribute(t, node, 'form', ['acceptcharset', 'accept-charset'])
		|| (un_is_new(t, parent, names: ['TextDecoder'])
			&& uteic_first_argument(t, parent) == node)
}

fn uteic_first_argument(t &estree.EsTree, node int) int {
	arguments := t.list(node, .arguments) or { return -1 }
	return if arguments.len > 0 { arguments[0] } else { -1 }
}

// uteic_value ports getStringLiteralValue.
fn (c &Checker) uteic_value(t &estree.EsTree, node int) ?string {
	if t.typ(node) == .literal {
		if t.get(node, .value) !is string {
			return none
		}
		raw := un_raw(t, node)
		return raw[1..raw.len - 1]
	}
	parent := t.nodes[node].parent
	quasis := t.list(node, .quasis) or { return none }
	if t.typ(node) == .template_literal && (parent < 0 || t.typ(parent) != .tagged_template_expression)
		&& (t.list(node, .expressions) or { []int{} }).len == 0 && quasis.len == 1 {
		return un_template_raw(t, quasis[0])
	}
	return none
}

// uteic_fs_sources are the modules whose `readFile` takes an encoding.
const uteic_fs_sources = ['fs', 'node:fs', 'fs/promises', 'node:fs/promises']

// uteic_fs_receiver ports getFsModuleReceiver: `fs` of `fs.promises`.
fn uteic_fs_receiver(t &estree.EsTree, from int) int {
	node := un_unwrap_ts_expression(t, from)
	if un_is_member(t, node, properties: ['promises'], optional: false) {
		return un_unwrap_ts_expression(t, t.node(node, .object) or { return node })
	}
	return node
}

// uteic_is_fs_require ports isFsRequire: `require('fs')` with the global `require`.
fn (mut c Checker) uteic_is_fs_require(root C.vt_node, t &estree.EsTree, node int) bool {
	return unc_is_require_of(t, node, uteic_fs_sources)
		&& c.unb_is_global_identifier(root, t, t.node(node, .callee) or { -1 })
}

// uteic_is_fs_import ports isFsImport: the definition is a runtime import of the module or of its
// `promises`.
fn (mut c Checker) uteic_is_fs_import(t &estree.EsTree, def ScopeDefinition) bool {
	if def.kind != .import_binding {
		return false
	}
	name := c.es_index_of(t, def.name) or { return false }
	node := t.nodes[name].parent
	if node < 0 || unc_is_type_import_specifier(t, node) {
		return false
	}
	if t.typ(node) == .ts_import_equals_declaration {
		reference := t.node(node, .module_reference) or { return false }
		if t.typ(reference) != .ts_external_module_reference {
			return false
		}
		source := t.node(reference, .expression) or { return false }
		return t.string_of(source, .value) or { return false } in uteic_fs_sources
	}
	if !unc_is_import_of(t, t.nodes[node].parent, uteic_fs_sources) {
		return false
	}
	return t.typ(node) != .import_specifier
		|| upsp_is_identifier_named(t, t.node(node, .imported) or { -1 }, 'promises')
}

// uteic_is_fs_module ports isFsModule: the object of `readFile` is the module `fs`.
fn (mut c Checker) uteic_is_fs_module(root C.vt_node, t &estree.EsTree, node int) bool {
	receiver := uteic_fs_receiver(t, node)
	if t.typ(receiver) != .identifier {
		return c.uteic_is_fs_require(root, t, receiver)
	}
	v := c.unb_find_variable(root, t, receiver)
	tree := c.scope_tree(root)
	if v < 0 || tree.variables[v].defs.len == 0 {
		return upsp_is_identifier_named(t, receiver, 'fs')
	}
	for def in tree.variables[v].defs {
		if c.uteic_is_fs_import(t, def) {
			return true
		}
	}
	init := c.un_const_initializer(root, t, receiver) or { return false }
	return c.uteic_is_fs_require(root, t, uteic_fs_receiver(t, init))
}

// uteic_fs_read_file ports isFsReadFileEncoding: the second argument of `readFile` or
// `readFileSync` of the module `fs`.
fn (mut c Checker) uteic_fs_read_file(root C.vt_node, t &estree.EsTree, node int) bool {
	call := t.nodes[node].parent
	if !un_is_method_call(t, call,
		methods:         ['readFile', 'readFileSync']
		optional_call:   false
		optional_member: false
	) {
		return false
	}
	args := t.list(call, .arguments) or { return false }
	if args.len < 2 || args[1] != node || t.typ(args[0]) == .spread_element {
		return false
	}
	callee := t.node(call, .callee) or { return false }
	return c.uteic_is_fs_module(root, t, t.node(callee, .object) or { return false })
}

// uteic_is_module_specifier_call ports isModuleSpecifierCall: `require(…)`, `module.require(…)`,
// `require.resolve(…)`, `require.resolve.paths(…)` or `import.meta.resolve(…)`.
fn (mut c Checker) uteic_is_module_specifier_call(t &estree.EsTree, call int) bool {
	callee := un_unwrap_chain_and_ts_expression(t, t.node(call, .callee) or { return false })
	if t.typ(callee) != .member_expression {
		return upsp_is_identifier_named(t, callee, 'require')
			&& (t.list(call, .arguments) or { []int{} }).len == 1
	}
	object := un_unwrap_chain_and_ts_expression(t, t.node(callee, .object) or { return false })
	return match c.unc_static_property_name(t, callee) or { '' } {
		'require' {
			upsp_is_identifier_named(t, object, 'module')
		}
		'resolve' {
			upsp_is_identifier_named(t, object, 'require')
				|| un_node_matches_name_or_path(t, object, 'import.meta')
		}
		'paths' {
			t.typ(object) == .member_expression
				&& upsp_is_identifier_named(t, un_unwrap_chain_and_ts_expression(t, t.node(object, .object) or {
					return false
				}), 'require') && (c.unc_static_property_name(t, object) or { '' }) == 'resolve'
		}
		else {
			false
		}
	}
}

// uteic_is_module_specifier ports isModuleSpecifier: a module specifier is a package name, never a
// character encoding.
fn (mut c Checker) uteic_is_module_specifier(t &estree.EsTree, node int) bool {
	specifier := un_outermost_ts_expression(t, node)
	parent := t.nodes[specifier].parent
	if parent < 0 {
		return false
	}
	key := match t.typ(parent) {
		.import_declaration, .export_named_declaration, .export_all_declaration, .ts_import_type,
		.import_expression {
			estree.Key.source
		}
		.ts_external_module_reference {
			estree.Key.expression
		}
		.ts_module_declaration {
			estree.Key.id
		}
		.call_expression {
			return uteic_first_argument(t, parent) == specifier
				&& c.uteic_is_module_specifier_call(t, parent)
		}
		else {
			return false
		}
	}
	return (t.node(parent, key) or { -1 }) == specifier
}

fn (mut c Checker) lint_unicorn_text_encoding_identifier_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	with_dash_option := uteic_options(c.rule_options(unicorn_text_encoding_identifier_case))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.literal, .template_literal] {
			continue
		}
		stats.checked++
		value := c.uteic_value(t, node) or { continue }
		if value == '' || c.uteic_is_module_specifier(t, node) {
			continue
		}
		with_dash := with_dash_option || uteic_enforce_dash(t, node)
		replacement := uteic_replacement(value, with_dash) or { continue }
		if replacement == value {
			continue
		}
		fix := fix_replace_range(t.nodes[node].start + 1, t.nodes[node].end - 1, replacement)
		data := {
			'value':       value
			'replacement': replacement
		}
		if c.uteic_fs_read_file(root, t, node) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'text-encoding-identifier/error'
				data:       data
				has_fix:    true
				fix:        fix
			}
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'text-encoding-identifier/error'
			data:        data
			suggestions: [
				Suggestion{
					message_id: 'text-encoding-identifier/suggestion'
					data:       data
					fix:        fix
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncss_text_encoding_identifier_case is the rule on a .css file, where the encoding has always its dash.
fn (mut f CssFile) uncss_text_encoding_identifier_case() ! {
	uteic_options(f.options)!
	for i, step in f.steps {
		if step.leaves || step.node.kind != .atrule || unweb_js_lower(step.node.name) != 'charset'
			|| step.node.first == unsafe { nil } || step.node.first.children.len == 0 {
			continue
		}
		encoding := step.node.first.children[0]
		if encoding.kind != .string_ {
			continue
		}
		replacement := uteic_replacement(encoding.value, true) or { continue }
		if replacement == encoding.value {
			continue
		}
		data := {
			'value':       encoding.value
			'replacement': replacement
		}
		f.at(i, '01Atrule')
		f.report_node(encoding, Finding{
			message_id:  'text-encoding-identifier/error'
			data:        data
			suggestions: [
				Suggestion{
					message_id: 'text-encoding-identifier/suggestion'
					data:       data
					fix:        fix_replace_range(encoding.start + 1, encoding.end - 1, replacement)
				},
			]
		})
	}
}
