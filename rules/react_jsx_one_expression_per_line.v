module rules

import time

// Port of the `react/jsx-one-expression-per-line` rule of eslint-plugin-react 7.37.5: a line has one
// element or expression.

const rjoe_messages = {
	'moveToNewLine': '`{{descriptor}}` must be placed on a new line'
}

struct RjoeDetails {
mut:
	leading_space    bool
	leading_newline  bool
	trailing_space   bool
	trailing_newline bool
}

fn (mut c Checker) lint_react_jsx_one_expression_per_line(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow := rea_text_option(rea_options(c.rule_options(react_jsx_one_expression_per_line)), 'allow',
		'none')
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		children := rea_children(t, node)
		if children.len == 0 || (allow == 'non-jsx' && !children.any(rea_is_jsx(t, it))) {
			continue
		}
		stats.checked++
		is_element := t.typ(node) == .jsx_element
		opening := rh_child(t, node, if is_element { .opening_element } else { .opening_fragment })
		closing := rh_child(t, node, if is_element { .closing_element } else { .closing_fragment })
		if children.len == 1 && !rea_is_multiline(t, node)
			&& (allow == 'single-child' || (allow == 'literal' && rea_is_text(t, children[0]))) {
			continue
		}
		mut lines := map[int][]int{}
		for child in children {
			mut first := rea_start_line(t, child)
			mut last := rea_end_line(t, child)
			if rea_is_text(t, child) {
				text := f.text(child)
				if rea_is_blank(text) {
					continue
				}
				// One line at most, however many line breaks there are.
				first += int(rea_leading_space(text).contains('\n'))
				last -= int(rea_trailing_space(text).contains('\n'))
			}
			lines[first] << child
			if last != first {
				lines[last] << child
			}
		}
		mut details := map[int]RjoeDetails{}
		mut numbers := lines.keys()
		numbers.sort()
		for line in numbers {
			on_line := lines[line]
			for i, child in on_line {
				previous := if i > 0 {
					on_line[i - 1]
				} else if line == rea_end_line(t, opening) {
					opening
				} else {
					-1
				}
				next := if i == on_line.len - 1 && line == rea_start_line(t, closing) {
					closing
				} else {
					-1
				}
				if previous < 0 && next < 0 {
					continue
				}
				mut detail := details[child] or { RjoeDetails{} }
				text := if rea_is_text(t, child) { f.text(child) } else { '' }
				if previous >= 0 {
					detail.leading_newline = true
					if text.starts_with(' ')
						|| (rea_is_text(t, previous) && f.text(previous).ends_with(' '))
						|| f.space_between(t.nodes[previous].end, t.nodes[child].start) {
						detail.leading_space = true
					}
				}
				if next >= 0 {
					detail.trailing_newline = true
					if text.ends_with(' ')
						|| f.space_between(t.nodes[child].end, t.nodes[next].start) {
						detail.trailing_space = true
					}
				}
				details[child] = detail
			}
		}
		for child, detail in details {
			text := f.text(child)
			mut fixed := text.trim(' ')
			if detail.leading_newline {
				fixed = '\n${fixed}'
			}
			if detail.leading_space {
				fixed = "\n{' '}${fixed}"
			}
			if detail.trailing_newline {
				fixed += '\n'
			}
			if detail.trailing_space {
				fixed += "{' '}\n"
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, child)
				message_id: 'moveToNewLine'
				data:       {
					'descriptor': if t.typ(child) == .jsx_element {
						rea_attribute_name(t, rh_child(t, child, .opening_element))
					} else {
						text.replace('\n', '')
					}
				}
				has_fix:    true
				fix:        Fix{
					start: t.nodes[child].start
					end:   t.nodes[child].end
					text:  fixed
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
