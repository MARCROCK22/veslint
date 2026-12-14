module rules

import estree
import time

// Port of the `react/jsx-no-useless-fragment` rule of eslint-plugin-react 7.37.5: a fragment has more
// than one child, and is not the child of an element of the DOM.

const rjuf_messages = {
	'NeedsMoreChildren':  'Fragments should contain more than one child - otherwise, there’s no need for a Fragment at all.'
	'ChildOfHtmlElement': 'Passing a fragment to an HTML element is useless.'
}

// rjuf_is_padding is isPaddingSpaces.
fn rjuf_is_padding(t &estree.EsTree, node int) bool {
	text := rh_text(t, node)
	return rea_is_text(t, node) && text.contains('\n') && rea_is_blank(text)
}

// rjuf_trim is trimLikeReact: the white space at an end goes away when it has a line break.
fn rjuf_trim(text string) string {
	leading := rea_leading_space(text)
	trailing := rea_trailing_space(text)
	start := if leading.contains('\n') { leading.len } else { 0 }
	end := if trailing.contains('\n') { text.len - trailing.len } else { text.len }
	return if start < end { text[start..end] } else { '' }
}

// rjuf_is_html is isChildOfHtmlElement, of the parent.
fn rjuf_is_html(t &estree.EsTree, parent int) bool {
	if !rh_is(t, parent, .jsx_element) {
		return false
	}
	name := rea_element_name(t, parent)
	return name != '' && name.bytes().all(it >= `a` && it <= `z`)
}

fn (mut c Checker) lint_react_jsx_no_useless_fragment(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	expressions := rea_flag(rea_options(c.rule_options(react_jsx_no_useless_fragment)), 'allowExpressions',
		false)
	fragment := c.rea_fragment_pragma() or { return [] }
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		is_element := t.typ(node) == .jsx_element
		opening := rh_child(t, node, if is_element { .opening_element } else { .opening_fragment })
		closing := rh_child(t, node, if is_element { .closing_element } else { .closing_fragment })
		if is_element && (!rea_is_fragment(t, node, f.pragma, fragment)
			|| jau_attributes(t, opening).any(rh_name(t, rh_child(t, it, .name)) == 'key')) {
			continue
		}
		stats.checked++
		children := rea_children(t, node)
		parent := t.nodes[node].parent
		in_jsx := rea_is_jsx(t, parent)
		is_html := rjuf_is_html(t, parent)
		content := children.filter(!rjuf_is_padding(t, it))
		mut messages := []string{}
		if content.len < 2 {
			is_expression := content.len == 1 && t.typ(content[0]) == .jsx_expression_container
			has_call := is_expression
				&& rh_is(t, rh_child(t, content[0], .expression), .call_expression)
			is_text := children.len == 1 && rea_is_text(t, children[0]) && !in_jsx
			if !has_call && !is_text && !(expressions && is_expression) {
				messages << 'NeedsMoreChildren'
			}
		}
		if is_html {
			messages << 'ChildOfHtmlElement'
		}
		in_component := rh_is(t, parent, .jsx_element) && !is_html
			&& !rea_is_fragment(t, parent, f.pragma, fragment)
		has_fix := !in_component && (in_jsx || (children.len > 0
			&& !children.any(t.typ(it) == .jsx_expression_container
				|| (rea_is_text(t, it) && !rea_is_blank(rh_text(t, it))))))
		for message_id in messages {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: message_id
				has_fix:    has_fix
				fix:        Fix{
					start: t.nodes[node].start
					end:   t.nodes[node].end
					text:  if closing < 0 {
						''
					} else {
						rjuf_trim(t.src[t.nodes[opening].end..t.nodes[closing].start])
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
