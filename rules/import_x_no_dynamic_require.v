module rules

import estree
import json2
import time

// Port of the `import-x/no-dynamic-require` rule of eslint-plugin-import-x 4.20.1, with its options.

const ix_no_dynamic_require_messages = {
	'import':  'Calls to import() should use string literals'
	'require': 'Calls to require() should use string literals'
}

fn ix_no_dynamic_require_options(options []json2.Any) !bool {
	return option_object(import_x_no_dynamic_require, options, ['esmodule'])!.bool_value('esmodule')!
}

// ix_is_static_value ports isStaticValue.
fn ix_is_static_value(t &estree.EsTree, node int) bool {
	return t.typ(node) == .literal || (t.typ(node) == .template_literal
		&& (t.list(node, .expressions) or { []int{} }).len == 0)
}

fn (mut c Checker) lint_import_x_no_dynamic_require(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	esmodule := ix_no_dynamic_require_options(c.rule_options(import_x_no_dynamic_require))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.call_expression, .import_expression] || !t.visits(node) {
			continue
		}
		stats.checked++
		mut message_id := ''
		if typ == .call_expression {
			args := t.list(node, .arguments) or { continue }
			callee := prm_child(t, node, .callee)
			if args.len > 0 && !ix_is_static_value(t, args[0]) && t.typ(callee) == .identifier
				&& prm_name(t, callee) == 'require' {
				message_id = 'require'
			}
		} else if esmodule && !ix_is_static_value(t, prm_child(t, node, .source)) {
			message_id = 'import'
		}
		if message_id != '' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: message_id
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
