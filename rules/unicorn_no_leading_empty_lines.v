module rules

import time

// Port of the `unicorn/no-leading-empty-lines` rule of eslint-plugin-unicorn 81.0.2, with its fix.

const unnlel_messages = {
	'no-leading-empty-lines': 'Do not use empty lines at the beginning of a file.'
}

// unnlel_end is the length of the match of /^(?:[\t ]*[\n\r])+/v.
fn unnlel_end(text string) int {
	mut end := 0
	for i in 0 .. text.len {
		match text[i] {
			`\n`, `\r` { end = i + 1 }
			`\t`, ` ` {}
			else { break }
		}
	}
	return end
}

fn (mut c Checker) lint_unicorn_no_leading_empty_lines(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	stats.checked++
	end := unnlel_end(c.file_text())
	if end > 0 {
		findings << Finding{
			stmt:       c.position_range(0, end)
			message_id: 'no-leading-empty-lines'
			text_loc:   true
			has_fix:    true
			fix:        fix_remove_range(0, end)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
