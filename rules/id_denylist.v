module rules

import estree
import json2
import time

// Port of the `id-denylist` rule of ESLint 10.17.0: its options are the names.

const idd_messages = {
	'restricted':        "Identifier '{{name}}' is restricted."
	'restrictedPrivate': "Identifier '#{{name}}' is restricted."
}

fn idd_options(options []json2.Any) !map[string]bool {
	mut names_denied := map[string]bool{}
	for option in options {
		if option !is string {
			return error('the options of `${id_denylist}` must be names')
		}
		names_denied[option as string] = true
	}
	return names_denied
}

// idd_is_renamed_import ports isRenamedImport: the name of the module in an import or in a re-export
// (typescript-estree has two nodes for it and for the local one, even when they are written once).
fn idd_is_renamed_import(t &estree.EsTree, node int) bool {
	parent := cna_parent(t, node)
	if cna_is(t, parent, .import_specifier) {
		return cna_has(t, parent, .imported, node)
	}
	return cna_is(t, parent, .export_specifier)
		&& cna_child(t, cna_parent(t, parent), .source) >= 0 && cna_has(t, parent, .local, node)
}

// idd_should_check ports shouldCheck, but for isReferenceToGlobalVariable.
fn idd_should_check(t &estree.EsTree, node int) bool {
	parent := cna_parent(t, node)
	if parent < 0 || t.typ(parent) == .meta_property || cna_is_import_attribute_key(t, node) {
		return false
	}
	match t.typ(parent) {
		.member_expression {
			// A read of a property is allowed; a write may create it.
			if cna_has(t, parent, .property, node) && !cna_flag(t, parent, .computed) {
				return cna_is_assignment_target(t, parent)
			}
		}
		.call_expression, .new_expression {
			return false
		}
		.property {
			// isPropertyNameInDestructuring
			if !cna_flag(t, parent, .computed) && cna_has(t, parent, .key, node)
				&& cna_is(t, cna_parent(t, parent), .object_pattern) {
				return false
			}
		}
		else {}
	}
	return !idd_is_renamed_import(t, node)
}

fn (mut c Checker) lint_id_denylist(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	denied := idd_options(c.rule_options(id_denylist))!
	if denied.len == 0 {
		return findings
	}
	mut file := c.cna_file(root, abs_path) or { return findings }
	t := file.t
	// The two nodes of a shorthand property are one report.
	mut reported := map[u64]bool{}
	for step in file.steps {
		node := step.node
		if step.leave || t.typ(node) !in [.identifier, .private_identifier] {
			continue
		}
		stats.checked++
		name := t.string_of(node, .name) or { continue }
		if name !in denied || !idd_should_check(t, node) {
			continue
		}
		// `parent.property === node` of a member that is not computed has returned before.
		is_property := cna_has(t, cna_parent(t, node), .property, node)
			&& !cna_flag(t, cna_parent(t, node), .computed)
			&& cna_is(t, cna_parent(t, node), .member_expression)
		if !is_property && c.cna_is_global_reference(mut file, node) {
			continue
		}
		range := cna_range_key(t.nodes[node].start, t.nodes[node].end)
		if range in reported {
			continue
		}
		reported[range] = true
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if t.typ(node) == .private_identifier {
				'restrictedPrivate'
			} else {
				'restricted'
			}
			data:       {
				'name': name
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
