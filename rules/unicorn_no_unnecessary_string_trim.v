module rules

import estree
import time

// Port of the `unicorn/no-unnecessary-string-trim` rule of eslint-plugin-unicorn 81.0.2, with its fix.

const untxtr_messages = {
	'no-unnecessary-string-trim': 'Prefer `String#{{replacement}}()` before `String#{{method}}()`.'
}

// untxtr_is_zod_string ports isZodStringCall: `z.string()`, `z` being an import of `zod` that exists
// at run time.
fn (mut c Checker) untxtr_is_zod_string(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if !un_is_method_call(t, node,
		methods:          ['string']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
	v := c.unb_find_variable(root, t, object)
	if v < 0 {
		return false
	}
	for def in c.scope_tree(root).variables[v].defs {
		specifier := c.untext_import_specifier(t, def) or { continue }
		if (t.string_of(specifier, .import_kind) or { '' }) == 'type'
			|| (t.string_of(t.nodes[specifier].parent, .import_kind) or { '' }) == 'type'
			|| unb_import_source(t, specifier) != 'zod' {
			continue
		}
		if t.typ(specifier) == .import_namespace_specifier {
			return true
		}
		if t.typ(specifier) == .import_specifier {
			// `import {z}` and `import {'z' as z}`
			imported := t.node(specifier, .imported) or { continue }
			if upsp_is_identifier_named(t, imported, 'z')
				|| (un_static_string_value(t, imported) or { '' }) == 'z' {
				return true
			}
		}
	}
	return false
}

// untxtr_is_static_non_string ports isStaticNonString.
fn (mut c Checker) untxtr_is_static_non_string(root C.vt_node, t &estree.EsTree, from int) bool {
	mut node := un_unwrap_ts_expression(t, from)
	if initializer := c.un_const_initializer(root, t, node) {
		node = un_unwrap_ts_expression(t, initializer)
	}
	if t.typ(node) in [.array_expression, .arrow_function_expression, .class_expression,
		.function_expression, .object_expression] {
		return true
	}
	value := c.unb_static_value_if_no_side_effects(root, t, node) or { return false }
	return value.value.kind != .string_
}

// untxtr_is_search_safe ports getStaticSearchString and isSearchStringSafe: a static search text that
// `trimStart()` or `trimEnd()` cannot change the result of, having no whitespace at its far end.
fn (mut c Checker) untxtr_is_search_safe(root C.vt_node, t &estree.EsTree, node int, is_start bool) bool {
	value := c.unb_static_value_if_no_side_effects(root, t, node) or { return false }
	if value.value.kind !in [.null_, .bigint_, .boolean_, .number_, .string_, .undefined_] {
		return false
	}
	text := js_any_string_value(value.value) or { return false }
	characters := text.runes()
	if characters.len == 0 {
		return true
	}
	return !is_js_space(if is_start { characters[characters.len - 1] } else { characters[0] })
}

fn (mut c Checker) lint_unicorn_no_unnecessary_string_trim(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut ctx := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:           ['startsWith', 'endsWith']
			maximum_arguments: 1
			optional_call:     false
			optional_member:   false
		) {
			continue
		}
		callee := t.node(node, .callee) or { continue }
		trim_call := t.node(callee, .object) or { continue }
		if !un_is_method_call(t, trim_call,
			methods:          ['trim']
			arguments_length: 0
			optional_call:    false
			optional_member:  false
		) || unb_has_optional_chain_element(t, node) {
			continue
		}
		trim_callee := t.node(trim_call, .callee) or { continue }
		receiver := t.node(trim_callee, .object) or { continue }
		if c.untxtr_is_static_non_string(root, t, receiver)
			|| c.unb_is_known_non_string(t, receiver, mut ctx)
			|| c.untxtr_is_zod_string(root, t, receiver) {
			continue
		}
		method := t.string_of(t.node(callee, .property) or { continue }, .name) or { continue }
		is_start := method == 'startsWith'
		arguments := t.list(node, .arguments) or { continue }
		if arguments.len > 0 && !c.untxtr_is_search_safe(root, t, arguments[0], is_start) {
			continue
		}
		trim_method := t.node(trim_callee, .property) or { continue }
		replacement := if is_start { 'trimStart' } else { 'trimEnd' }
		findings << Finding{
			stmt:       c.es_tree_position(t, trim_method)
			message_id: 'no-unnecessary-string-trim'
			data:       {
				'method':      method
				'replacement': replacement
			}
			has_fix:    true
			fix:        fix_replace_range(t.nodes[trim_method].start, t.nodes[trim_method].end,
				replacement)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
