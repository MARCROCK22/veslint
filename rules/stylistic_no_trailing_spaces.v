module rules

import css { Place }
import time
import x.json2

// Port of the `@stylistic/no-trailing-spaces` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`skipBlankLines` and `ignoreComments`) and its fixes.

const sntr_messages = {
	'trailingSpace': 'Trailing spaces not allowed.'
}

struct SntrOptions {
	skip_blank_lines bool
	ignore_comments  bool
}

fn sntr_options(given []json2.Any) !SntrOptions {
	options := sty_options(given, decoded_default_options(stylistic_no_trailing_spaces))
	object := sty_option_object(options, 0)
	return SntrOptions{
		skip_blank_lines: sty_option_bool(object, 'skipBlankLines') or { false }
		ignore_comments:  sty_option_bool(object, 'ignoreComments') or { false }
	}
}

fn (mut c Checker) lint_stylistic_no_trailing_spaces(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	options := sntr_options(c.rule_options(stylistic_no_trailing_spaces))!
	t := c.file_tree(c.es_tree(root, abs_path) or { return findings })
	stats.checked++
	src := c.file_text()
	// getCommentLineNumbers: the lines of the comments, but the last one of a block comment.
	mut comment_lines := map[int]bool{}
	if options.ignore_comments {
		for comment in c.file_comments(root) {
			start_line, _ := t.line_column(comment.start)
			mut end_line, _ := t.line_column(comment.end)
			if comment.kind == .block_comment {
				end_line--
			}
			for line in start_line .. end_line + 1 {
				comment_lines[line] = true
			}
		}
	}
	mut line_start := 0
	mut line_number := 1
	for {
		line_end, next_start := sntr_line_end(src, line_start)
		blank_start := uncss_blank_start(src, line_start, line_end)
		if blank_start < line_end {
			mut skip := false
			containing := sty_node_by_range_index(t, blank_start)
			if containing >= 0 && t.typ(containing) == .template_element {
				parent := t.nodes[containing].parent
				if parent >= 0 && blank_start > t.nodes[parent].start
					&& line_end < t.nodes[parent].end {
					skip = true
				}
			}
			// If the line has only white space and skipBlankLines is true, don't report it.
			if options.skip_blank_lines && blank_start == line_start {
				skip = true
			}
			if !skip && !(options.ignore_comments && line_number in comment_lines) {
				findings << Finding{
					stmt:       c.position_range(blank_start, line_end)
					message_id: 'trailingSpace'
					text_loc:   true
					has_fix:    true
					fix:        fix_remove_range(blank_start, line_end)
				}
			}
		}
		if next_start < 0 {
			break
		}
		line_start = next_start
		line_number++
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// sntr_is_blank tells whether a character (its UTF-8 bytes) is one of BLANK_CLASS.
fn sntr_is_blank(ch string) bool {
	if ch == ' ' || ch == '\t' {
		return true
	}
	if ch.len < 2 {
		return false
	}
	r := ch.runes()[0]
	return r == 0xa0 || (r >= 0x2000 && r <= 0x200b) || r == 0x3000
}

// sntr_line_end gives where the line that starts at `start` ends (before its line break: `\r\n`,
// `\r`, `\n`, U+2028 or U+2029, the lines of SourceCode) and where the next one starts, -1 for the
// last line.
fn sntr_line_end(src string, start int) (int, int) {
	mut i := start
	for i < src.len {
		b := src[i]
		if b == `\n` {
			return i, i + 1
		}
		if b == `\r` {
			return i, if i + 1 < src.len && src[i + 1] == `\n` { i + 2 } else { i + 1 }
		}
		if b == 0xe2 && i + 2 < src.len && src[i + 1] == 0x80
			&& (src[i + 2] == 0xa8 || src[i + 2] == 0xa9) {
			return i, i + 3
		}
		i++
	}
	return src.len, -1
}

// uncss_blank_start is where the run of blanks at the end of a line starts (BLANK_CLASS: space, tab,
// U+00A0, U+2000 to U+200B, U+3000).
fn uncss_blank_start(src string, line_start int, line_end int) int {
	mut blank_start := line_end
	for blank_start > line_start {
		mut first := blank_start - 1
		for first > line_start && src[first] & 0xc0 == 0x80 {
			first--
		}
		if !sntr_is_blank(src[first..blank_start]) {
			break
		}
		blank_start = first
	}
	return blank_start
}

// uncss_no_trailing_spaces is the rule on a .css file, where `ignoreComments` does nothing
// (CSSSourceCode has no getAllComments) and the columns of the reports count from 0. The rule adds up the
// lengths of the lines, which end at \r\n, \n, \r or \f, and of the line breaks of JavaScript: with
// a \f, U+2028 or U+2029 those are not the ones between the lines, and what the fix removes may be a unit
// before or after the blanks.
fn (mut f CssFile) uncss_no_trailing_spaces() ! {
	options := sntr_options(f.options)!
	apart := f.src.contains('\f') || f.src.contains('\u2028') || f.src.contains('\u2029')
	mut breaks := []int{}
	mut total := 0
	if apart {
		mut start := 0
		for {
			end, next := sntr_line_end(f.src, start)
			if next < 0 {
				break
			}
			breaks << if f.src[end] == `\r` { next - end } else { 1 }
			start = next
		}
	}
	f.uncss_on_root()
	for index, start in f.locator.starts {
		end := f.locator.line_end(index)
		line := f.src[start..end]
		blank_start := uncss_blank_start(f.src, start, end)
		if blank_start < end && !(options.skip_blank_lines && blank_start == start) {
			column := css_units(f.src[start..blank_start])
			length := css_units(line)
			mut from := blank_start
			mut to := end
			if apart {
				from = uncss_byte_offset(f.src, total + column)
				to = uncss_byte_offset(f.src, total + length)
			}
			f.report(Finding{
				message_id: 'trailingSpace'
				has_fix:    true
				fix:        fix_remove_range(from, to)
			}, blank_start, Place{index + 1, column}, Place{index + 1, length})
		}
		if apart {
			total += css_units(line) + if index < breaks.len { breaks[index] } else { 1 }
		}
	}
}
