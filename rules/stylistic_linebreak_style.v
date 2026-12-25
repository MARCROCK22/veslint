module rules

import time
import x.json2

// Port of the `@stylistic/linebreak-style` rule of @stylistic/eslint-plugin 6.1.1, with its option
// (`"unix"`, the default, or `"windows"`) and its fixes.

const slbs_messages = {
	'expectedLF':   "Expected linebreaks to be 'LF' but found 'CRLF'."
	'expectedCRLF': "Expected linebreaks to be 'CRLF' but found 'LF'."
}

// slbs_options tells whether the line breaks must be CRLF.
fn slbs_options(given []json2.Any) !bool {
	options := sty_options(given, decoded_default_options(stylistic_linebreak_style))
	return sty_option_string(options, 0, 'unix') != 'unix'
}

fn (mut c Checker) lint_stylistic_linebreak_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	windows := slbs_options(c.rule_options(stylistic_linebreak_style))!
	stats.checked++
	src := c.file_text()
	expected := if windows { '\r\n' } else { '\n' }
	mut start := 0
	for {
		// Any line break of SourceCode#lines that is not the expected one: a lone CR, U+2028 and
		// U+2029 too.
		end, next := sntr_line_end(src, start)
		if next < 0 {
			break
		}
		if src[end..next] != expected {
			findings << c.uncss_linebreak_finding(end, next, windows)
		}
		start = next
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) uncss_linebreak_finding(start int, end int, windows bool) Finding {
	return Finding{
		stmt:       c.position_range(start, end)
		message_id: if windows { 'expectedCRLF' } else { 'expectedLF' }
		text_loc:   true
		has_fix:    true
		fix:        fix_replace_range(start, end, if windows { '\r\n' } else { '\n' })
	}
}

// uncss_linebreak_style is the rule on a .css file, whose lines end at \r\n, \n, \r or \f. With `unix`, the
// rule looks at none in a text without \r, U+2028 or U+2029.
fn (mut f CssFile) uncss_linebreak_style() ! {
	windows := slbs_options(f.options)!
	if !windows && !f.src.contains('\r') && !f.src.contains('\u2028') && !f.src.contains('\u2029') {
		return
	}
	expected := if windows { '\r\n' } else { '\n' }
	f.uncss_created()
	for line in 1 .. f.locator.starts.len {
		start := f.locator.line_end(line - 1)
		end := f.locator.starts[line]
		if f.src[start..end] != expected {
			f.uncss_add(f.checker.uncss_linebreak_finding(start, end, windows))
		}
	}
}
