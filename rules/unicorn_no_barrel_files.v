module rules

import estree
import time

// Port of the `unicorn/no-barrel-files` rule of eslint-plugin-unicorn 81.0.2 (it has no options).

const unbf_messages = {
	'no-barrel-files': 'Barrel files are not allowed.'
}

fn (mut c Checker) lint_unicorn_no_barrel_files(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	// The Program of a .svelte file has the scripts and the markup, not their statements.
	if c.is_svelte() {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	stats.checked++
	if unbf_is_barrel(t) {
		findings << Finding{
			stmt:       c.es_tree_position(t, t.root)
			message_id: 'no-barrel-files'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unbf_is_barrel ports isBarrelFile.
fn unbf_is_barrel(t &estree.EsTree) bool {
	body := unpromises_list(t, t.root, .body)
	mut imported := map[string]bool{}
	for node in body {
		if t.typ(node) == .import_declaration {
			for specifier in unpromises_list(t, node, .specifiers) {
				imported[unpromises_name(t, unpromises_child(t, specifier, .local))] = true
			}
		}
	}
	mut has_re_export := false
	for node in body {
		match t.typ(node) {
			.import_declaration {
				if unpromises_list(t, node, .specifiers).len == 0 {
					return false
				}
			}
			.export_all_declaration {
				has_re_export = true
			}
			.export_named_declaration {
				specifiers := unpromises_list(t, node, .specifiers)
				if t.node(node, .declaration) != none || (t.node(node, .source) == none
					&& specifiers.any(unpromises_name(t, unpromises_child(t, it, .local)) !in imported)) {
					return false
				}
				has_re_export = has_re_export || specifiers.len > 0
			}
			.export_default_declaration {
				declaration := un_unwrap_ts_expression(t, unpromises_child(t, node, .declaration))
				if !un_is_type(t, declaration, .identifier)
					|| unpromises_name(t, declaration) !in imported {
					return false
				}
				has_re_export = true
			}
			else {
				return false
			}
		}
	}
	return has_re_export
}
