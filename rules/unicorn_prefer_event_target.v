module rules

import estree
import time

// Port of the `unicorn/prefer-event-target` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unevpet_messages = {
	'prefer-event-target': 'Prefer `EventTarget` over `EventEmitter`.'
}

const unevpet_ignored_packages = ['@angular/core', 'eventemitter3']

fn (mut c Checker) lint_unicorn_prefer_event_target(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .identifier || (t.string_of(node, .name) or { '' }) != 'EventEmitter' {
			continue
		}
		stats.checked++
		parent := t.nodes[node].parent
		if !((un_is_type(t, parent, .class_declaration) || un_is_type(t, parent, .class_expression))
			&& t.node(parent, .super_class) or { -1 } == node)
			&& !(un_is_type(t, parent, .new_expression)
				&& t.node(parent, .callee) or { -1 } == node) {
			continue
		}
		if c.unevpet_is_from_ignored_package(t, c.unevpet_variable_node(root, t, node)) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-event-target'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevpet_variable_node is the name of the first definition of the variable of an identifier, -1 for
// none.
fn (mut c Checker) unevpet_variable_node(root C.vt_node, t &estree.EsTree, node int) int {
	v := c.unb_find_variable(root, t, node)
	if v < 0 {
		return -1
	}
	defs := c.scope_tree(root).variables[v].defs
	return if defs.len > 0 { c.unevents_definition_name(t, defs[0]) } else { -1 }
}

// unevpet_is_const_id ports isConstVariableDeclarationId.
fn unevpet_is_const_id(t &estree.EsTree, node int) bool {
	declarator := t.nodes[node].parent
	if !un_is_type(t, declarator, .variable_declarator)
		|| t.node(declarator, .id) or { -1 } != node {
		return false
	}
	declaration := t.nodes[declarator].parent
	return un_is_type(t, declaration, .variable_declaration)
		&& (t.string_of(declaration, .kind) or { '' }) == 'const'
}

// unevpet_is_import_or_require ports isAwaitImportOrRequireFromIgnoredPackages.
fn unevpet_is_import_or_require(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	mut source := -1
	if un_is_call(t, node, names: ['require'], arguments_length: 1, optional: false) {
		source = (t.list(node, .arguments) or { return false })[0]
	} else if t.typ(node) == .await_expression {
		argument := t.node(node, .argument) or { return false }
		if t.typ(argument) != .import_expression {
			return false
		}
		source = t.node(argument, .source) or { return false }
	}
	return source >= 0
		&& un_static_string_value(t, source) or { return false } in unevpet_ignored_packages
}

// unevpet_is_from_ignored_package ports isFromIgnoredPackage of the name of a definition.
fn (mut c Checker) unevpet_is_from_ignored_package(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	declaration := unc_ancestor(t, node, [.import_declaration])
	if declaration >= 0 && unc_is_import_of(t, declaration, unevpet_ignored_packages) {
		return true
	}
	// `const {EventEmitter} = …`
	parent := t.nodes[node].parent
	if un_is_type(t, parent, .property) && t.node(parent, .value) or { -1 } == node {
		key := t.node(parent, .key) or { -1 }
		pattern := t.nodes[parent].parent
		if un_is_type(t, key, .identifier)
			&& (t.string_of(key, .name) or { '' }) == 'EventEmitter'
			&& un_is_type(t, pattern, .object_pattern) && unevpet_is_const_id(t, pattern)
			&& unevpet_is_import_or_require(t, t.node(t.nodes[pattern].parent, .init) or { -1 }) {
			return true
		}
	}
	// `const EventEmitter = (…).EventEmitter`
	if !unevpet_is_const_id(t, node) {
		return false
	}
	init := t.node(parent, .init) or { return false }
	return un_is_member(t, init, properties: ['EventEmitter'], optional: false, computed: false)
		&& unevpet_is_import_or_require(t, t.node(init, .object) or { -1 })
}
