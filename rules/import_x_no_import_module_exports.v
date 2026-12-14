module rules

import globs
import json2
import os
import time

// Port of the `import-x/no-import-module-exports` rule of eslint-plugin-import-x 4.20.1, with its option.
// ESLint moves nothing here, although the rule says it has a fix.

const ix_no_import_module_exports_messages = {
	'notAllowed': "Cannot use import declarations in modules that export using CommonJS (module.exports = 'foo' or exports.bar = 'hi')"
}

fn ix_no_import_module_exports_options(options []json2.Any) ![]string {
	o := option_object(import_x_no_import_module_exports, options, ['exceptions'])!
	return ix_texts_among(o, 'exceptions')
}

// ix_is_global_name ports declaredScope for a name: the reference has no variable, or a global one.
fn ix_is_global_name(tree &ScopeTree, identifier C.vt_node) bool {
	for reference in tree.references {
		if same_node(reference.identifier, identifier) {
			return reference.resolved < 0
				|| tree.scopes[tree.variables[reference.resolved].scope].kind == .global
		}
	}
	return true
}

fn (mut c Checker) lint_import_x_no_import_module_exports(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	exceptions := ix_no_import_module_exports_options(c.rule_options(import_x_no_import_module_exports))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut imports := []int{}
	for node in ix_nodes(t, [.import_declaration, .member_expression]) {
		if t.typ(node) == .import_declaration {
			imports << node
			continue
		}
		object := prm_child(t, node, .object)
		if t.typ(object) != .identifier || prm_name(t, object) !in ['module', 'exports'] {
			continue
		}
		stats.checked++
		identifier := t.ts_node(object) or { continue }
		if !ix_is_global_name(c.scope_tree(root), identifier) {
			continue
		}
		mut modules := c.ix_module_store().resolver(c.settings, os.getwd())
		if modules.entry_point(abs_path) == abs_path {
			break
		}
		mut excepted := false
		for pattern in exceptions {
			excepted = excepted || globs.minimatch(abs_path, pattern, globs.MinimatchOptions{
				dot:       true
				nocomment: true
			})!
		}
		if excepted {
			break
		}
		for declaration in imports {
			findings << Finding{
				stmt:       c.es_tree_position(t, declaration)
				message_id: 'notAllowed'
			}
		}
		break
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
