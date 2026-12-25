module rules

import time

// Port of the `unicorn/prefer-global-number-constants` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes.

const upgnc_messages = {
	'prefer-global-number-constants': 'Prefer `{{replacement}}` over `Number.{{property}}`.'
}

const upgnc_replacements = {
	'NaN':               'NaN'
	'POSITIVE_INFINITY': 'Infinity'
	'NEGATIVE_INFINITY': '-Infinity'
}

fn (mut c Checker) lint_unicorn_prefer_global_number_constants(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	trace := un_trace_map(['Number.NaN', 'Number.POSITIVE_INFINITY', 'Number.NEGATIVE_INFINITY'],
		'read')
	for traced in c.es_global_references(root, trace) {
		stats.checked++
		mut node := c.un_reference_node(t, traced.node) or { continue }
		// `const {POSITIVE_INFINITY} = Number`: the reference is the Property, whose key and value have the
		// same range.
		for node >= 0 && t.typ(node) in [.identifier, .assignment_pattern] {
			node = t.nodes[node].parent
		}
		if node < 0 {
			continue
		}
		property := traced.path[traced.path.len - 1]
		replacement := upgnc_replacements[property] or { continue }
		if unb_is_left_hand_side(t, node)
			|| c.upgnc_is_shadowed(root, traced.node, if property == 'NaN' {
				'NaN'
			} else {
				'Infinity'
			}) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-global-number-constants'
			data:       {
				'property':    property
				'replacement': replacement
			}
		}
		start, end := t.nodes[node].start, t.nodes[node].end
		if property == 'NEGATIVE_INFINITY' || tokens.comments_inside(start, end).len > 0 {
			findings << finding
			continue
		}
		mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
		fixes << fix_replace_range(start, end, replacement)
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

// upgnc_is_shadowed: a scope from the node up defines the name with something other than a type (an
// import alias can hide the value from TypeScript even when the import is erased).
fn (mut c Checker) upgnc_is_shadowed(root C.vt_node, node C.vt_node, name string) bool {
	tree := c.scope_tree(root)
	for scope := tree.get_scope(node); scope >= 0; scope = tree.scopes[scope].upper {
		if v := tree.set_get(scope, name) {
			if tree.variables[v].defs.any(it.kind != .type_definition) {
				return true
			}
		}
	}
	return false
}
