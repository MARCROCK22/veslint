module rules

import time

// Port of the `react/self-closing-comp` rule of eslint-plugin-react 7.37.5: an element without children
// closes itself.

const rscc_messages = {
	'notSelfClosing': 'Empty components are self-closing'
}

fn (mut c Checker) lint_react_self_closing_comp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rea_options(c.rule_options(react_self_closing_comp))
	component := rea_flag(options, 'component', true)
	html := rea_flag(options, 'html', true)
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		stats.checked++
		element := t.nodes[node].parent
		closing := rh_child(t, element, .closing_element)
		if closing < 0 {
			continue
		}
		is_dom := rea_is_dom_component(t, node)
		is_component := !is_dom
			&& t.typ(rh_child(t, node, .name)) in [.jsx_identifier, .jsx_member_expression]
		if !(component && is_component) && !(html && is_dom) {
			continue
		}
		children := rea_children(t, element)
		if children.len > 1 {
			continue
		}
		if children.len == 1 {
			if !rea_is_text(t, children[0]) {
				continue
			}
			text := rea_child_value(t, children[0])
			// A non-breaking space is text.
			if !text.contains('\n') || text.contains(' ') || !rea_is_blank(text) {
				continue
			}
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'notSelfClosing'
			has_fix:    true
			fix:        Fix{
				start: t.nodes[node].end - 1
				end:   t.nodes[closing].end
				text:  ' />'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
