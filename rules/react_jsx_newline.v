module rules

import estree
import time

// Port of the `react/jsx-newline` rule of eslint-plugin-react 7.37.5: the empty lines between the
// elements and expressions of an element.

const rjnl_messages = {
	'require':         'JSX element should start in a new line'
	'prevent':         'JSX element should not start in a new line'
	'allowMultilines': 'Multiline JSX elements should start in a new line'
}

// rjnl_is_block_comment is isBlockCommentInCurlyBraces: `/^\s*{\/\*/`.
fn rjnl_is_block_comment(t &estree.EsTree, node int) bool {
	text := rh_text(t, node)
	return text[rea_leading_space(text).len..].starts_with('{/*')
}

// rjnl_has_empty_line is `/\n\s*\n/.test(text)`.
fn rjnl_has_empty_line(text string) bool {
	mut line_break := false
	for r in text.runes_iterator() {
		if r == `\n` {
			if line_break {
				return true
			}
			line_break = true
		} else if !is_js_space(r) {
			line_break = false
		}
	}
	return false
}

// rjnl_replace replaces the line breaks of a text that the same ones do not follow in their line:
// `/(\n\n)(?!.*\1)/g` and `/(\n)(?!.*\1)/g`.
fn rjnl_replace(text string, line_breaks string, replacement string) string {
	mut out := ''
	mut i := 0
	for i < text.len {
		if text[i..].starts_with(line_breaks) {
			mut end := i + line_breaks.len
			for end < text.len && text[end] !in [`\n`, `\r`] && !text[end..].starts_with(' ')
				&& !text[end..].starts_with(' ') {
				end++
			}
			if !text[end..].starts_with(line_breaks) {
				out += replacement
				i += line_breaks.len
				continue
			}
		}
		out += text[i..i + 1]
		i++
	}
	return out
}

fn rjnl_is_element(t &estree.EsTree, node int) bool {
	return rh_is(t, node, .jsx_element) || rh_is(t, node, .jsx_expression_container)
}

fn (mut c Checker) lint_react_jsx_newline(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rea_options(c.rule_options(react_jsx_newline))
	prevent := rea_flag(options, 'prevent', false)
	multilines := rea_flag(options, 'allowMultilines', false)
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		children := rea_children(t, node)
		for i, element in children {
			if i + 2 >= children.len || !rjnl_is_element(t, element)
				|| !rea_is_text(t, children[i + 1]) || rjnl_is_block_comment(t, element) {
				continue
			}
			stats.checked++
			space := children[i + 1]
			without := !rjnl_has_empty_line(rea_child_value(t, space))
			mut message_id := if prevent { 'prevent' } else { 'require' }
			mut line_breaks := if prevent { '\n\n' } else { '\n' }
			mut replacement := if prevent { '\n' } else { '\n\n' }
			mut is_multiline := false
			if multilines {
				mut next := -1
				for sibling in children[i + 2..] {
					if rjnl_is_element(t, sibling) && !rjnl_is_block_comment(t, sibling) {
						next = sibling
						break
					}
				}
				is_multiline = rea_is_multiline(t, element)
					|| (next >= 0 && rea_is_multiline(t, next))
			}
			if is_multiline {
				if !without {
					continue
				}
				message_id = 'allowMultilines'
				line_breaks = '\n'
				replacement = '\n\n'
			} else if without == prevent {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, children[i + 2])
				message_id: message_id
				has_fix:    true
				fix:        Fix{
					start: t.nodes[space].start
					end:   t.nodes[space].end
					text:  rjnl_replace(rh_text(t, space), line_breaks, replacement)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
