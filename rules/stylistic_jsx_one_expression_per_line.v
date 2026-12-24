module rules

import json2
import time

// Port of the `@stylistic/jsx-one-expression-per-line` rule of @stylistic/eslint-plugin 6.1.1, with
// its option `allow` and its fixes: a line has one element or expression.

const sjoe_messages = {
	'moveToNewLine': '`{{descriptor}}` must be placed on a new line'
}

// SjoeDetails is what the fix of a child writes around it.
struct SjoeDetails {
mut:
	leading_space           bool
	leading_newline         bool
	trailing_space          bool
	trailing_newline        bool
	trailing_space_deferred bool
}

fn sjoe_allow(options []json2.Any) !string {
	return rea_text_option(sty_option_object(options, 0), 'allow', 'none')
}

// sjoe_descriptor ports nodeDescriptor: the name of an element (that of `a:b` is a node), else the
// text of the child in one line.
fn (f &SjxFile) sjoe_descriptor(child int) string {
	if f.t.typ(child) == .jsx_element {
		name := rh_child(f.t, rh_child(f.t, child, .opening_element), .name)
		if rh_is(f.t, name, .jsx_identifier) {
			return rh_name(f.t, name)
		}
		if rh_is(f.t, name, .jsx_namespaced_name) {
			return '[object Object]'
		}
	}
	return f.text(child).replace('\n', '')
}

fn (c &Checker) sjoe_finding(f &SjxFile, child int, fix Fix) Finding {
	return Finding{
		stmt:       c.es_tree_position(f.t, child)
		message_id: 'moveToNewLine'
		data:       {
			'descriptor': f.sjoe_descriptor(child)
		}
		has_fix:    true
		fix:        fix
	}
}

// sjoe_is_single_line: the children are in one line, that of the tags or one of their own.
fn (f &SjxFile) sjoe_is_single_line(children []int) bool {
	first := children[0]
	last := children[children.len - 1]
	mut line_breaks := 0
	if rea_is_text(f.t, first) && rea_leading_space(f.text(first)).contains('\n') {
		line_breaks++
	}
	if rea_is_text(f.t, last) && rea_trailing_space(f.text(last)).contains('\n') {
		line_breaks++
	}
	difference := rea_end_line(f.t, last) - rea_start_line(f.t, first)
	return difference == line_breaks && difference in [0, 2]
}

// sjoe_lines are the children that start or end in each line, without the blank texts.
fn (f &SjxFile) sjoe_lines(children []int) map[int][]int {
	t := f.t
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
	return lines
}

// sjoe_blank_between: the first token between two nodes is white space.
fn (f &SjxFile) sjoe_blank_between(left int, right int) bool {
	between := f.tokens.inside(f.end(left), f.start(right), false)
	return between.len > 0 && rea_is_blank(f.t.src[between[0].start..between[0].end])
}

fn (mut c Checker) lint_stylistic_jsx_one_expression_per_line(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow := sjoe_allow(c.rule_options(stylistic_jsx_one_expression_per_line))!
	f := c.sjx_file(root, abs_path) or { return [] }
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
			&& (allow in ['single-child', 'single-line']
				|| (allow == 'literal' && rea_is_text(t, children[0]))) {
			continue
		}
		if allow == 'single-line' && f.sjoe_is_single_line(children) {
			continue
		}
		opening_line := rea_end_line(t, opening)
		closing_line := rea_start_line(t, closing)
		lines := f.sjoe_lines(children)
		mut numbers := lines.keys()
		numbers.sort()
		if numbers.len == 1 && allow == 'single-line' {
			on_line := lines[numbers[0]]
			if numbers[0] == opening_line {
				findings << c.sjoe_finding(f, on_line[0], fix_replace_range(f.start(on_line[0]),
					f.start(on_line[0]), '\n'))
			}
			if numbers[0] == closing_line {
				last := on_line[on_line.len - 1]
				findings << c.sjoe_finding(f, last, fix_replace_range(f.end(last), f.end(last),
					'\n'))
			}
			continue
		}
		mut details := map[int]SjoeDetails{}
		for line in numbers {
			on_line := lines[line]
			for i, child in on_line {
				is_last := i == on_line.len - 1
				previous := if i > 0 {
					on_line[i - 1]
				} else if line == opening_line {
					opening
				} else {
					-1
				}
				next := if is_last && line == closing_line { closing } else { -1 }
				if previous < 0 && next < 0 {
					continue
				}
				mut detail := details[child] or { SjoeDetails{} }
				text := if rea_is_text(t, child) { f.text(child) } else { '' }
				if previous >= 0 {
					detail.leading_newline = true
					// A text with a child before it is fixed too, and keeps its own space.
					keeps_space := i > 1 || (i == 1 && line == opening_line)
					if text.starts_with(' ') || (!keeps_space && rea_is_text(t, previous)
						&& f.text(previous).ends_with(' ')) || f.sjoe_blank_between(previous, child) {
						detail.leading_space = true
					}
					// The next child is fixed in a later pass, when the space is no longer there.
					if !is_last && text.ends_with(' ') {
						detail.trailing_space_deferred = true
					}
				}
				if next >= 0 {
					detail.trailing_newline = true
					if text.ends_with(' ') || f.sjoe_blank_between(child, next) {
						detail.trailing_space = true
					}
				}
				details[child] = detail
			}
		}
		for child, detail in details {
			mut fixed := f.text(child).trim(' ')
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
			} else if detail.trailing_space_deferred {
				fixed += "\n{' '}"
			}
			findings << c.sjoe_finding(f, child, fix_replace_range(f.start(child), f.end(child),
				fixed))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
