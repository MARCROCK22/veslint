module rules

import time
import x.json2

// Port of the `@stylistic/no-multiple-empty-lines` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`max`, 2 by default, `maxBOF` and `maxEOF`) and its fixes.

const snme_messages = {
	'blankBeginningOfFile': 'Too many blank lines at the beginning of file. Max of {{max}} allowed.'
	'blankEndOfFile':       'Too many blank lines at the end of file. Max of {{max}} allowed.'
	'consecutiveBlank':     'More than {{max}} blank {{pluralizedLines}} not allowed.'
}

struct SnmeOptions {
	max int
	eof int
	bof int
}

fn snme_options(given []json2.Any) !SnmeOptions {
	object := sty_option_object(sty_options(given, decoded_default_options(stylistic_no_multiple_empty_lines)),
		0)
	max := if value := object['max'] { slay_number(value) or { 2 } } else { 2 }
	return SnmeOptions{
		max: max
		eof: if value := object['maxEOF'] { slay_number(value) or { max } } else { max }
		bof: if value := object['maxBOF'] { slay_number(value) or { max } } else { max }
	}
}

struct SnmeCtx {
	c     &Checker
	src   string
	lines []SlayLine
	count int // the lines without the last one when it is empty
mut:
	findings []Finding
}

fn (mut c Checker) lint_stylistic_no_multiple_empty_lines(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := snme_options(c.rule_options(stylistic_no_multiple_empty_lines))!
	t := c.file_tree(c.es_tree(root, abs_path) or { return []Finding{} })
	stats.checked++
	src := c.file_text()
	lines := slay_lines(src)
	last := lines.last()
	mut x := SnmeCtx{
		c:     c
		src:   src
		lines: lines
		count: if last.start == last.end { lines.len - 1 } else { lines.len }
	}
	// The lines of the template literals, but the last one of each part.
	mut template_lines := map[int]bool{}
	if src.contains('`') {
		for step in t.steps() {
			if step.leave || t.typ(step.node) != .template_literal {
				continue
			}
			for quasi in t.list(step.node, .quasis) or { []int{} } {
				for line in slay_line(t, t.nodes[quasi].start) .. slay_line(t, t.nodes[quasi].end) {
					template_lines[line] = true
				}
			}
		}
	}
	mut last_line := 0
	for i in 0 .. x.count {
		number := i + 1
		if slay_is_white_spaces(src[lines[i].start..lines[i].end]) && number !in template_lines {
			continue
		}
		allowed := if last_line == 0 { options.bof } else { options.max }
		if number - last_line - 1 > allowed {
			x.report(last_line, number, allowed, if last_line == 0 {
				'blankBeginningOfFile'
			} else {
				'consecutiveBlank'
			})
		}
		last_line = number
	}
	allowed := if last_line == 0 { options.bof } else { options.eof }
	if x.count - last_line > allowed {
		x.report(last_line, x.count + 1, allowed, if last_line == 0 {
			'blankBeginningOfFile'
		} else {
			'blankEndOfFile'
		})
	}
	stats.eval_ms += ms(sw.elapsed())
	return x.findings
}

// report ports reportRange.
fn (mut x SnmeCtx) report(last_line int, line int, allowed int, message_id string) {
	start_line := last_line + allowed + 1
	start := x.lines[start_line - 1].start
	// Past the last line when it has white space.
	exists := line <= x.lines.len
	kept := line - allowed
	x.findings << Finding{
		stmt:             x.c.position_range(start, if exists {
			x.lines[line - 1].start
		} else {
			x.src.len
		})
		message_id:       message_id
		data:             {
			'max':             allowed.str()
			'pluralizedLines': if allowed == 1 { 'line' } else { 'lines' }
		}
		text_loc:         true
		line_loc:         !exists
		fixed_line:       if exists { 0 } else { start_line }
		fixed_column:     if exists { 0 } else { 1 }
		fixed_end_line:   if exists { 0 } else { line }
		fixed_end_column: if exists { 0 } else { 1 }
		has_fix:          true
		fix:              fix_remove_range(x.lines[last_line].start, if kept <= x.count {
			x.lines[kept - 1].start
		} else {
			x.src.len
		})
	}
}
