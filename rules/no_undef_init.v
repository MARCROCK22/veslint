module rules

import time

// Port of the `no-undef-init` rule of ESLint 10.17.0 (it has no options), with its fix.

const nui_messages = {
	'unnecessaryUndefinedInit': "It's not necessary to initialize '{{name}}' to undefined."
}

fn (mut c Checker) lint_no_undef_init(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	tree := c.scope_tree(root)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declarator || !t.visits(node) {
			continue
		}
		stats.checked++
		if !es_tree_is_specific_id(t, t.node(node, .init) or { -1 }, 'undefined') {
			continue
		}
		// The declarator of a `{@const}` of a .svelte file is in a SvelteConstTag, which has no `kind`.
		kind := if c.is_svelte() && t.nodes[node].start in c.svelte.doc.lint_const_tags {
			''
		} else {
			t.string_of(t.nodes[node].parent, .kind) or { '' }
		}
		if kind in ['const', 'using', 'await using'] {
			continue
		}
		ts := t.ts_node(node) or { continue }
		undefined_variable := tree.find_variable(tree.get_scope(ts), 'undefined', -1)
		if undefined_variable >= 0 && tree.variables[undefined_variable].defs.len > 0 {
			continue
		}
		id := t.node(node, .id) or { continue }
		id_end := t.nodes[id].end
		end := t.nodes[node].end
		last_token := tokens.before(end, false) or { continue }
		has_fix := kind != 'var' && t.typ(id) !in [.array_pattern, .object_pattern]
			&& !tokens.comments_exist_between(id_end, last_token.start)
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'unnecessaryUndefinedInit'
			data:       {
				'name': c.src[t.nodes[id].start..id_end]
			}
			has_fix:    has_fix
			fix:        if has_fix { fix_remove_range(id_end, end) } else { Fix{} }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
