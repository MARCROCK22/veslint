module rules

import time
import x.json2

// Port of the `@stylistic/no-tabs` rule of @stylistic/eslint-plugin 6.1.1, with its option
// (`allowIndentationTabs`).

const sntab_messages = {
	'unexpectedTab': 'Unexpected tab character.'
}

fn sntab_options(given []json2.Any) !bool {
	options := sty_options(given, decoded_default_options(stylistic_no_tabs))
	return sty_option_bool(sty_option_object(options, 0), 'allowIndentationTabs') or { false }
}

fn (mut c Checker) lint_stylistic_no_tabs(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	allow_indentation := sntab_options(c.rule_options(stylistic_no_tabs))!
	stats.checked++
	src := c.file_text()
	if !src.contains('\t') {
		return findings
	}
	for line in slay_lines(src) {
		mut i := line.start
		for i < line.end {
			if src[i] != `\t` {
				i++
				continue
			}
			start := i
			for i < line.end && src[i] == `\t` {
				i++
			}
			if allow_indentation && slay_is_white_spaces(src[line.start..start]) {
				continue
			}
			findings << Finding{
				stmt:       c.position_range(start, i)
				message_id: 'unexpectedTab'
				text_loc:   true
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
