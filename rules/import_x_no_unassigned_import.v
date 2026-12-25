module rules

import globs
import importx
import json2
import os
import time

// Port of the `import-x/no-unassigned-import` rule of eslint-plugin-import-x 4.20.4, with its options.

const ix_no_unassigned_import_messages = {
	'unassigned': 'Imported module should be assigned'
}

// Its other options (`devDependencies`…) are only in its schema.
fn ix_no_unassigned_import_options(options []json2.Any) ![]string {
	return option_object(import_x_no_unassigned_import, options, ['devDependencies',
		'optionalDependencies', 'peerDependencies', 'allow'])!.string_list('allow')!
}

// ix_matches_glob ports what the rules do with a path and a glob of their options: the glob as given
// and, with its path from the directory ESLint runs in, as an absolute path.
fn (mut c Checker) ix_matches_glob(path string, glob string, nocomment bool) !bool {
	return c.ix_minimatch(path, glob, globs.MinimatchOptions{
		dot:       true
		nocomment: nocomment
	})! || c.ix_minimatch(path, importx.resolve(os.getwd(), glob), globs.MinimatchOptions{
		dot:                     true
		nocomment:               nocomment
		windows_paths_no_escape: true
	})!
}

fn (mut c Checker) lint_import_x_no_unassigned_import(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	allow := ix_no_unassigned_import_options(c.rule_options(import_x_no_unassigned_import))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.import_declaration, .expression_statement] || !t.visits(node) {
			continue
		}
		mut place := node
		mut source := ''
		if typ == .import_declaration {
			if (t.list(node, .specifiers) or { []int{} }).len > 0 {
				continue
			}
			source = ix_source_value(t, node)
		} else {
			// An expression of a Svelte template is in no statement for ESLint.
			place = prm_child(t, node, .expression)
			if !ix_is_static_require(t, place) || c.svelte_wrapper_es_statement(t, node) {
				continue
			}
			args := t.list(place, .arguments) or { continue }
			source = ix_string(t, args[0]) or { continue }
		}
		stats.checked++
		path := if source != '' && source[0] in [`.`, `/`] {
			importx.resolve(importx.dirname(abs_path), source)
		} else {
			source
		}
		mut allowed := false
		for glob in allow {
			if c.ix_matches_glob(path, glob, true)! {
				allowed = true
				break
			}
		}
		if !allowed {
			findings << Finding{
				stmt:       c.es_tree_position(t, place)
				message_id: 'unassigned'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
