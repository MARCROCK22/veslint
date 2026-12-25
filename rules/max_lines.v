module rules

import json2
import time

// Port of the `max-lines` rule of ESLint 10.17.0. In a .vue or .svelte file, the lines are those of
// the whole file.

const mxl_messages = {
	'exceed': 'File has too many lines ({{actual}}). Maximum allowed is {{max}}.'
}

struct MxlOptions {
	max              int
	skip_comments    bool
	skip_blank_lines bool
}

fn mxl_options(options []json2.Any) !MxlOptions {
	if options.len > 0 && options[0] !is map[string]json2.Any {
		cli_number(max_lines, options[0])!
		return MxlOptions{
			max: sty_option_count(options[0])
		}
	}
	o := option_object(max_lines, options, ['max', 'skipComments', 'skipBlankLines'])!
	mut max := 300
	if value := o.values['max'] {
		cli_number(max_lines, value)!
		max = sty_option_count(value)
	}
	return MxlOptions{
		max:              max
		skip_comments:    o.bool_value('skipComments')!
		skip_blank_lines: o.bool_value('skipBlankLines')!
	}
}

fn (mut c Checker) lint_max_lines(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := mxl_options(c.rule_options(max_lines))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	stats.checked++
	src := c.file_text()
	lines := slay_lines(src)
	// A line break at the end of the file does not start a line.
	mut total := lines.len
	if total > 1 && lines[total - 1].start == lines[total - 1].end {
		total--
	}
	if total <= opts.max {
		stats.eval_ms += ms(sw.elapsed())
		return findings
	}
	mut comment_lines := map[int]bool{}
	if opts.skip_comments {
		f, tokens := c.file_view(t)
		comment_lines = cli_comment_only_lines(f, tokens)
	}
	mut actual := 0
	mut first_over := -1
	for i in 0 .. total {
		if opts.skip_blank_lines && slay_is_white_spaces(src[lines[i].start..lines[i].end]) {
			continue
		}
		if opts.skip_comments && comment_lines[i + 1] {
			continue
		}
		if actual == opts.max {
			first_over = i
		}
		actual++
	}
	if first_over >= 0 {
		findings << Finding{
			stmt:       c.position_range(lines[first_over].start, src.len)
			message_id: 'exceed'
			data:       {
				'actual': actual.str()
				'max':    opts.max.str()
			}
			text_loc:   true
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
