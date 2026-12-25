module rules

import offsets
import time

// Port of the `unicorn/no-abusive-eslint-disable` rule of eslint-plugin-unicorn 81.0.2.

const unnaed_messages = {
	'no-abusive-eslint-disable': 'Specify the rules you want to disable.'
}

fn (mut c Checker) lint_unicorn_no_abusive_eslint_disable(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	comments := c.file_comments(root)
	lines := offsets.line_starts(c.src)
	for directive in c.unc_disable_directives(&SourceTokens{ comments: comments }) {
		stats.checked++
		comment := directive.comment
		_, value, _ := parse_directive(c.unb_comment_value(comment)) or { continue }
		// ESLint ignores empty entries and empty quoted strings in a comma-separated rule list.
		if value.split(',').any(js_trim(it) !in ['', "''", '""']) {
			continue
		}
		line, _ := c.line_column(lines, comment.start)
		end_line, end_column := c.line_column(lines, comment.end)
		// A location inside the comment would be disabled by the comment itself.
		findings << ec_finding(EcLoc{
			line:       line
			column:     -1
			end_line:   end_line
			end_column: end_column - 1
			start_byte: comment.start
			end_byte:   comment.end
		}, 'no-abusive-eslint-disable', map[string]string{})
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
