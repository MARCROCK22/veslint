module rules

import estree
import time

// Port of the `unicorn/prefer-location-assign` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unevpla_messages = {
	'prefer-location-assign': 'Prefer `Location#assign()` over assigning to `Location#href`.'
}

fn (mut c Checker) lint_unicorn_prefer_location_assign(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for assignment in 0 .. t.nodes.len {
		if t.typ(assignment) != .assignment_expression {
			continue
		}
		stats.checked++
		left := t.node(assignment, .left) or { continue }
		if t.typ(left) != .member_expression
			|| (c.unevents_static_property_name(t, left) or { '' }) != 'href' {
			continue
		}
		object := t.node(left, .object) or { continue }
		is_direct := c.unevpla_is_direct_location(root, t, object)
		if !is_direct {
			// isConstantLocationAlias
			initializer := c.un_const_initializer(root, t, object) or { continue }
			if !c.unevpla_is_direct_location(root, t, initializer) {
				continue
			}
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, t.node(left, .property) or { continue })
			message_id: 'prefer-location-assign'
		}
		right := t.node(assignment, .right) or { continue }
		right_start, right_end := c.un_parenthesized_range(t, tokens, right)
		if (t.string_of(assignment, .operator) or { '' }) == '='
			&& unc_is_value_not_usable(t, assignment) && is_direct
			&& !c.unb_would_remove_comments(tokens, unb_node_range(t, assignment), [
				unb_node_range(t, object),
				UnbRange{right_start, right_end},
			], false) {
			mut fixes := [
				fix_replace_range(t.nodes[assignment].start, t.nodes[assignment].end, '${c.un_text(t, object)}.assign(${c.un_parenthesized_text(t, tokens, right)})'),
			]
			fixes << c.unb_fix_space_around_keyword(t, tokens, assignment)
			has_fix, fix := c.merge_fixes(fixes) or { false, Fix{} }
			finding = Finding{
				...finding
				has_fix: has_fix
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevpla_is_direct_location ports isDirectLocationObject: the global `location`, also of `window`
// or `globalThis`.
fn (mut c Checker) unevpla_is_direct_location(root C.vt_node, t &estree.EsTree, node int) bool {
	if upsp_is_identifier_named(t, node, 'location') {
		return c.unb_is_global_identifier(root, t, node)
	}
	return un_is_member(t, node,
		objects:    ['window', 'globalThis']
		properties: ['location']
		computed:   false
	) && c.unb_is_global_identifier(root, t, t.node(node, .object) or { -1 })
}
