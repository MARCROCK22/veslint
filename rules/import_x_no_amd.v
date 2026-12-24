module rules

import time

// Port of the `import-x/no-amd` rule of eslint-plugin-import-x 4.20.4, which has no options.

const ix_no_amd_messages = {
	'amd': 'Expected imports instead of AMD {{type}}().'
}

fn (mut c Checker) lint_import_x_no_amd(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		callee := prm_child(t, node, .callee)
		args := t.list(node, .arguments) or { continue }
		if t.typ(callee) != .identifier || prm_name(t, callee) !in ['require', 'define']
			|| args.len != 2 || t.typ(args[0]) != .array_expression {
			continue
		}
		ts_node := t.ts_node(node) or { continue }
		tree := c.scope_tree(root)
		if tree.scopes[tree.get_scope(ts_node)].kind != .esmodule {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'amd'
			data:       {
				'type': prm_name(t, callee)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
