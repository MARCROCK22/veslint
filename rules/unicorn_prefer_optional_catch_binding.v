module rules

import time

// Port of the `unicorn/prefer-optional-catch-binding` rule of eslint-plugin-unicorn 81.0.2.

const upocb_messages = {
	'with-name': 'Remove unused catch binding `{{name}}`.'
}

fn (mut c Checker) lint_unicorn_prefer_optional_catch_binding(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	tree := c.scope_tree(root)
	for clause in 0 .. t.nodes.len {
		if t.typ(clause) != .catch_clause {
			continue
		}
		stats.checked++
		node := t.node(clause, .param) or { continue }
		body := t.node(clause, .body) or { continue }
		if t.typ(node) != .identifier {
			continue
		}
		variables := c.es_declared_variables(root, t.ts_node(clause) or { continue })
		if variables.any(tree.variables[it].references.len > 0)
			|| unc_contains_node(t, body, unc_is_direct_eval_call) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'with-name'
			data:       {
				'name': t.string_of(node, .name) or { '' }
			}
		}
		// A comment inside the type annotation would go with the binding.
		if tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
			findings << finding
			continue
		}
		opening := tokens.before(t.nodes[node].start, false) or { continue }
		closing := tokens.after(t.nodes[node].end, false) or { continue }
		mut fixes := [
			fix_remove_range(opening.start, opening.end),
			fix_remove_range(t.nodes[node].start, t.nodes[node].end),
			fix_remove_range(closing.start, closing.end),
		]
		text := c.src[closing.end..t.nodes[body].start]
		spaces := text.len - unb_trim_start(text).len
		if spaces > 0 {
			fixes << fix_remove_range(closing.end, closing.end + spaces)
		}
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
