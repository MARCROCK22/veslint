module rules

import estree
import time

// Port of the `unicorn/no-useless-re-export` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unurx_messages = {
	'no-useless-re-export': 'This export is redundant because the same module is already exported with `export *`.'
}

fn (mut c Checker) lint_unicorn_no_useless_re_export(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut wildcards := []int{}
	mut declarations := []int{}
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .export_all_declaration && t.node(node, .exported) == none {
			wildcards << node
		} else if t.typ(node) == .export_named_declaration && t.node(node, .source) != none {
			declarations << node
		}
	}
	stats.checked += declarations.len
	if wildcards.len == 0 || declarations.len == 0
		|| wildcards.any(!unc_is_same_module_request(t, it, wildcards[0])) {
		return findings
	}
	value_wildcards := wildcards.filter(!unurx_is_type(t, it))
	has_value_wildcard := value_wildcards.len > 0
	// TypeScript may erase imports or expose exports before or after the wildcard in CommonJS.
	needs_adjacent := has_value_wildcard && c.is_typescript_file()
	order_sensitive := if has_value_wildcard && !needs_adjacent && !c.is_svelte() {
		unurx_order_sensitive_export(t, wildcards[0])
	} else {
		-1
	}
	for node in declarations {
		if node == order_sensitive || !unc_is_same_module_request(t, node, wildcards[0]) {
			continue
		}
		// Only when the emit may change which declaration loads the dependency or exposes the binding.
		if needs_adjacent && !unurx_is_type(t, node)
			&& unc_previous_node(t, node) !in value_wildcards
			&& unc_next_node(t, node) !in value_wildcards {
			continue
		}
		for specifier in unpromises_list(t, node, .specifiers) {
			if unurx_is_redundant(t, node, specifier, has_value_wildcard) {
				findings << Finding{
					stmt:       c.es_tree_position(t, specifier)
					message_id: 'no-useless-re-export'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn unurx_is_type(t &estree.EsTree, node int) bool {
	return t.string_of(node, .export_kind) or { '' } == 'type'
}

// unurx_name ports getName.
fn unurx_name(t &estree.EsTree, node int) string {
	return if t.typ(node) == .identifier {
		unpromises_name(t, node)
	} else {
		t.string_of(node, .value) or { '' }
	}
}

// unurx_is_redundant ports getRedundantExportProblem.
fn unurx_is_redundant(t &estree.EsTree, declaration int, specifier int, has_value_wildcard bool) bool {
	local := unpromises_child(t, specifier, .local)
	exported := unpromises_child(t, specifier, .exported)
	name := unurx_name(t, exported)
	return name != 'default' && unurx_name(t, local) == name
		&& t.nodes[local].start == t.nodes[exported].start && (has_value_wildcard
		|| unurx_is_type(t, specifier) || unurx_is_type(t, declaration))
}

// unurx_order_sensitive_export ports getOrderSensitiveExport.
fn unurx_order_sensitive_export(t &estree.EsTree, wildcard int) int {
	mut first := -1
	for statement in unpromises_list(t, t.root, .body) {
		if t.typ(statement) !in [.import_declaration, .export_named_declaration,
			.export_all_declaration]
			|| t.node(statement, .source) == none
			|| t.string_of(statement, .import_kind) or { '' } == 'type'
			|| unurx_is_type(t, statement)
			|| unc_module_request_phase(t, statement) != 'evaluation' {
			continue
		}
		if unc_is_same_module_request(t, statement, wildcard) {
			if t.typ(statement) != .export_named_declaration
				|| unpromises_list(t, statement, .specifiers).len == 0 {
				return -1
			}
			if first < 0 {
				first = statement
			}
		} else if first >= 0 {
			// The first request stays before the other dependencies even without the later re-exports.
			return first
		}
	}
	return -1
}
