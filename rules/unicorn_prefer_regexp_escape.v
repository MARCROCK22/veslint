module rules

import estree
import time

// Port of the `unicorn/prefer-regexp-escape` rule of eslint-plugin-unicorn 81.0.2, with its fix and its
// suggestion.

const untxre_messages = {
	'prefer-regexp-escape':    'Prefer `RegExp.escape()` for escaping strings to use in regular expressions.'
	'replaceWithRegExpEscape': 'Replace with `RegExp.escape()`.'
}

const untxre_function_packages = ['escape-string-regexp', 'lodash.escaperegexp', 'lodash/escapeRegExp']

const untxre_lodash_packages = ['lodash', 'lodash-es']

// UntxreFile is what the checks of a call need: `functions` and `lodash` are the variables the
// `require` calls visited so far gave an escape function and lodash to.
struct UntxreFile {
	root C.vt_node
	t    &estree.EsTree
mut:
	functions map[int]bool
	lodash    map[int]bool
}

// untxre_required_package ports getRequiredPackageName: the package of `require('package')`, '' for
// another node.
fn untxre_required_package(t &estree.EsTree, node int) string {
	if !un_is_call(t, node, names: ['require'], arguments_length: 1, allow_spread: true) {
		return ''
	}
	arguments := t.list(node, .arguments) or { return '' }
	return un_static_string_value(t, arguments[0]) or { '' }
}

// untxre_visit_declarator remembers the variables that `const _ = require('lodash')`,
// `const {escapeRegExp} = require('lodash')`… declare.
fn (mut c Checker) untxre_visit_declarator(mut f UntxreFile, node int) {
	t := f.t
	package := untxre_required_package(t, t.node(node, .init) or { return })
	id := t.node(node, .id) or { return }
	is_lodash := package in untxre_lodash_packages
	if t.typ(id) == .identifier {
		v := c.unb_find_variable(f.root, t, id)
		if v < 0 {
			return
		}
		if package in untxre_function_packages {
			f.functions[v] = true
		} else if is_lodash {
			f.lodash[v] = true
		}
		return
	}
	if t.typ(id) != .object_pattern || !is_lodash {
		return
	}
	for property in t.list(id, .properties) or { []int{} } {
		if t.typ(property) != .property
			|| !upsp_is_identifier_named(t, t.node(property, .key) or { -1 }, 'escapeRegExp') {
			continue
		}
		v := c.unb_find_variable(f.root, t, t.node(property, .value) or { continue })
		if v >= 0 {
			f.functions[v] = true
		}
	}
}

// UntxreKind is what an import gives.
enum UntxreKind {
	other
	function
	lodash
}

// untxre_imported_kind ports getImportedEscapeKind.
fn (mut c Checker) untxre_imported_kind(f &UntxreFile, v int) UntxreKind {
	if v < 0 {
		return .other
	}
	t := f.t
	for def in c.scope_tree(f.root).variables[v].defs {
		specifier := c.untext_import_specifier(t, def) or { continue }
		source := unb_import_source(t, specifier)
		typ := t.typ(specifier)
		imported := t.node(specifier, .imported) or { -1 }
		if source in untxre_function_packages && (typ == .import_default_specifier
			|| upsp_is_identifier_named(t, imported, 'default')) {
			return .function
		}
		if source in untxre_lodash_packages {
			if typ in [.import_default_specifier, .import_namespace_specifier] {
				return .lodash
			}
			if upsp_is_identifier_named(t, imported, 'escapeRegExp') {
				return .function
			}
		}
		return .other
	}
	return .other
}

// untxre_is_function_call ports isRegExpEscapeFunctionCall.
fn (mut c Checker) untxre_is_function_call(f &UntxreFile, node int) bool {
	if !un_is_call(f.t, node, arguments_length: 1, allow_spread: true, optional: false) {
		return false
	}
	v := c.unb_find_variable(f.root, f.t, f.t.node(node, .callee) or { return false })
	return v >= 0 && (f.functions[v] || c.untxre_imported_kind(f, v) == .function)
}

// untxre_is_lodash_call ports isLodashRegExpEscapeCall: `_.escapeRegExp(text)`, `_` being lodash or
// a global.
fn (mut c Checker) untxre_is_lodash_call(f &UntxreFile, node int) bool {
	t := f.t
	if !un_is_method_call(t, node,
		methods:          ['escapeRegExp']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return false
	}
	object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
	if t.typ(object) != .identifier {
		return false
	}
	v := c.unb_find_variable(f.root, t, object)
	if v >= 0 && (f.lodash[v] || c.untxre_imported_kind(f, v) == .lodash) {
		return true
	}
	return (v < 0 || c.scope_tree(f.root).variables[v].defs.len == 0)
		&& (t.string_of(object, .name) or { '' }) in ['_', 'lodash']
}

// untxre_is_not_string: the argument of the escape function is surely not a string.
fn (mut c Checker) untxre_is_not_string(f &UntxreFile, node int, mut ctx UnbTypeContext) bool {
	mut visited := map[int]bool{}
	if !c.unb_has_potentially_mutable_member_access(f.root, f.t, node, mut visited)
		&& c.unb_is_known_non_string(f.t, node, mut ctx) {
		return true
	}
	value := c.unb_static_value_if_no_side_effects(f.root, f.t, node) or { return false }
	return value.value.kind != .string_
}

fn (mut c Checker) lint_unicorn_prefer_regexp_escape(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	mut f := UntxreFile{
		root: root
		t:    t
	}
	// In the order of the traversal: a call before its `require` is not one of the escape function.
	for node in un_enter_order(t) {
		if t.typ(node) == .variable_declarator {
			c.untxre_visit_declarator(mut f, node)
			continue
		}
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		start := t.nodes[node].start
		end := t.nodes[node].end
		if unb_is_regexp_escape_replace_call(t, node) {
			object := t.node(t.node(node, .callee) or { continue }, .object) or { continue }
			if c.unb_is_known_non_string(t, object, mut ctx) {
				continue
			}
			has_fix := t.typ(object) != .super && tokens.comments_inside(start, end).len == 0
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'prefer-regexp-escape'
				has_fix:    has_fix
				fix:        if has_fix {
					fix_replace_range(start, end, 'RegExp.escape(${c.un_parenthesized_text(t, tokens, object)})')
				} else {
					Fix{}
				}
			}
			continue
		}
		if !c.untxre_is_function_call(&f, node) && !c.untxre_is_lodash_call(&f, node) {
			continue
		}
		arguments := t.list(node, .arguments) or { continue }
		argument := arguments[0]
		if t.typ(argument) == .spread_element || c.untxre_is_not_string(&f, argument, mut ctx) {
			continue
		}
		mut suggestions := []Suggestion{}
		if tokens.comments_inside(start, end).len == 0 {
			suggestions << Suggestion{
				message_id: 'replaceWithRegExpEscape'
				fix:        fix_replace_range(start, end, 'RegExp.escape(${c.un_parenthesized_text(t, tokens, argument)})')
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'prefer-regexp-escape'
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
