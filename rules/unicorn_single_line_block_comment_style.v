module rules

import json2
import time

// Port of the `unicorn/single-line-block-comment-style` rule of eslint-plugin-unicorn 81.0.2, with its
// fix and its options (`multiline` or `single-line`, and `ignore`).

const unslbcs_messages = {
	'single-line-block-comment-style': 'Use a {{style}} block comment.'
}

const unslbcs_multiline = 'multiline'
const unslbcs_single_line = 'single-line'

fn unslbcs_options(options []json2.Any) !(string, OptionObject) {
	if options.len == 0 {
		return unslbcs_multiline, option_object(unicorn_single_line_block_comment_style, options, [
			'ignore',
		])!
	}
	style := options[0]
	if style is string {
		if style in [unslbcs_multiline, unslbcs_single_line] {
			return style, option_object(unicorn_single_line_block_comment_style, options[1..], [
				'ignore',
			])!
		}
	}
	return error('the first option of `${unicorn_single_line_block_comment_style}` must be one of: ${unslbcs_multiline}, ${unslbcs_single_line}')
}

// unslbcs_check_options is unslbcs_options for check_options.
fn unslbcs_check_options(options []json2.Any) !bool {
	unslbcs_options(options)!
	return true
}

fn (mut c Checker) lint_unicorn_single_line_block_comment_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	style, o := unslbcs_options(c.rule_options(unicorn_single_line_block_comment_style))!
	ignore := c.unc_option_regexps(o, 'ignore')!
	source := c.file_text()
	for comment in c.file_comments(root) {
		stats.checked++
		found, block := c.uncomments_single_content_line_block(source, comment)!
		if !found || unc_matches_any_regexp(block.normalized, ignore) {
			continue
		}
		mut fixed := ''
		if style == unslbcs_multiline {
			// isCanonicalMultiline
			if block.lines.len == 3 && block.lines[0] == '' && block.lines[2] == '' {
				continue
			}
			separator := uncomments_line_ending(source, block) + block.indentation
			fixed = block.opening + separator + block.content_line + separator + '*/'
		} else {
			if block.lines.len == 1 {
				continue
			}
			fixed = '${block.opening} ${block.content_line} */'
		}
		findings << Finding{
			...c.uncomments_finding(comment, 'single-line-block-comment-style', {
				'style': style
			})
			has_fix: true
			fix:     fix_replace_range(comment.start, comment.end, fixed)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
