module rules

import json2
import time

// Port of the `@stylistic/jsx-self-closing-comp` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`component` and `html`) and its fixes: an element without children closes itself.

const sjsc_messages = {
	'notSelfClosing': 'Empty components are self-closing'
}

struct SjscOptions {
	component bool
	html      bool
}

fn sjsc_options(options []json2.Any) !SjscOptions {
	given := sty_option_object(options, 0)
	return SjscOptions{
		component: rea_flag(given, 'component', true)
		html:      rea_flag(given, 'html', true)
	}
}

// sjsc_is_multiline_space: white space with a line break and without a non-breaking space, which is
// text (childrenIsMultilineSpaces).
fn sjsc_is_multiline_space(text string) bool {
	return text.contains('\n') && !text.contains('\u00a0') && rea_is_blank(text)
}

fn (mut c Checker) lint_stylistic_jsx_self_closing_comp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjsc_options(c.rule_options(stylistic_jsx_self_closing_comp))!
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
		if !(options.component && is_component) && !(options.html && is_dom) {
			continue
		}
		children := rea_children(t, element)
		if children.len > 1 || (children.len == 1 && !(rea_is_text(t, children[0])
			&& sjsc_is_multiline_space(rea_child_value(t, children[0])))) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'notSelfClosing'
			has_fix:    true
			fix:        fix_replace_range(t.nodes[node].end - 1, t.nodes[closing].end, ' />')
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
