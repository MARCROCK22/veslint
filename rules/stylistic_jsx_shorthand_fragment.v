module rules

import time

// Port of the `@stylistic/jsx-shorthand-fragment` rule of @stylistic/eslint-plugin 6.1.1 (no options),
// with its fixes: `<>` instead of `<Fragment>` and `<React.Fragment>` without attributes.

const sjsf_messages = {
	'preferShorthandFragment': 'Use shorthand fragment syntax `<>...</>` instead of `<{{pattern}}>...</{{pattern}}>`.'
}

fn (mut c Checker) lint_stylistic_jsx_shorthand_fragment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		pattern := jau_element_type(t, node)
		if pattern !in ['Fragment', 'React.Fragment'] || jau_attributes(t, node).len > 0 {
			continue
		}
		// `<Fragment />` has no fix; the one of the two tags goes from the first to the second.
		closing := rh_child(t, t.nodes[node].parent, .closing_element)
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'preferShorthandFragment'
			data:       {
				'pattern': pattern
			}
			has_fix:    closing >= 0
			fix:        if closing >= 0 {
				fix_replace_range(t.nodes[node].start, t.nodes[closing].end,
					'<>${t.src[t.nodes[node].end..t.nodes[closing].start]}</>')
			} else {
				Fix{}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
