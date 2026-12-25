module rules

import json2
import time

// Port of the `unicorn/no-adjacent-block-comments` rule of eslint-plugin-unicorn 81.0.2, with its fix.

const unnabc_messages = {
	'no-adjacent-block-comments': 'Merge adjacent block comments.'
}

// MERGE_SENSITIVE_PATTERNS.
const unnabc_merge_sensitive_patterns = [
	UncommentsPattern{'\\b(?:webpack|rspack)[A-Z][A-Za-z]*["\']?\\s*:', 'v', ['webpack', 'rspack']},
	UncommentsPattern{r'^@', 'v', ['@']},
	UncommentsPattern{r'^(?:todo|fixme|xxx)\b', 'iv', ['todo', 'fixme', 'xxx']},
	UncommentsPattern{r'\bautoprefixer(?:\s+grid)?\s*:', 'iv', ['autoprefixer']},
	UncommentsPattern{r'^!?\s*rtl\s*:', 'v', ['rtl']},
	UncommentsPattern{r'purgecss\s+(?:(?:start|end)\s+)?ignore', 'v', ['purgecss']},
	UncommentsPattern{r'^(?:©|copyright\b)', 'iv', ['©', 'copyright']},
	UncommentsPattern{r'@(?:license|copyright|preserve|cc_on)\b', 'iv', [
		'@license',
		'@copyright',
		'@preserve',
		'@cc_on',
	]},
	UncommentsPattern{r'\bSPDX-(?:License-Identifier|FileCopyrightText):', 'v', ['SPDX-']},
	UncommentsPattern{r'[#@]__[A-Z_]+__', 'v', ['__']},
]

fn unnabc_options(options []json2.Any) !OptionObject {
	return option_object(unicorn_no_adjacent_block_comments, options, ['ignore'])!
}

// unnabc_is_merge_line_boundary ports isMergeLineBoundary for the character `r` (of `len` bytes).
fn unnabc_is_merge_line_boundary(r rune, len int) bool {
	return len == 0 || r == `\n` || r == `\r`
}

// unnabc_candidate ports getMergeCandidate.
fn (mut c Checker) unnabc_candidate(source string, comment SourceToken, ignore []UncRegexp) !(bool, UncommentsBlock) {
	found, block := c.uncomments_single_content_line_block(source, comment)!
	if !found {
		return false, block
	}
	before, before_len := uncomments_char_before(source, block.line_start)
	after, after_len := uncomments_char_at(source, block.line_end)
	if block.text.starts_with('/**') || block.content_line.starts_with('*')
		|| block.content_line.ends_with('*') || block.text.contains('\f')
		|| block.text.contains('\u2028') || block.text.contains('\u2029')
		|| !unnabc_is_merge_line_boundary(before, before_len)
		|| !unnabc_is_merge_line_boundary(after, after_len)
		|| c.uncomments_test_any(unnabc_merge_sensitive_patterns, block.content_line)!
		|| unc_matches_any_regexp(block.content_line, ignore) {
		return false, block
	}
	return true, block
}

// unnabc_is_gap ports ADJACENT_COMMENT_GAP: /^[\t ]*(?:\r\n|[\n\r])[\t ]*$/v.
fn unnabc_is_gap(text string) bool {
	return text.trim_left('\t ').trim_right('\t ') in ['\r\n', '\n', '\r']
}

// unnabc_problem ports getProblem: at most one report.
fn (mut c Checker) unnabc_problem(group []UncommentsBlock, source string, ignore []UncRegexp) ![]Finding {
	if group.len < 2 {
		return []Finding{}
	}
	lines := group.map(it.content_line)
	joined := lines.join('\n')
	if c.uncomments_is_tooling_directive(joined)!
		|| c.uncomments_test_any(unnabc_merge_sensitive_patterns, joined)!
		|| unc_matches_any_regexp(joined, ignore) {
		return []Finding{}
	}
	first := group[0]
	separator := uncomments_line_ending(source, first) + first.indentation
	replacement := '/*' + separator + lines.join(separator) + separator + '*/'
	return [
		Finding{
			...c.uncomments_finding(first.comment, 'no-adjacent-block-comments', map[string]string{})
			has_fix: true
			fix:     fix_replace_range(first.comment.start, group[group.len - 1].comment.end,
				replacement)
		},
	]
}

fn (mut c Checker) lint_unicorn_no_adjacent_block_comments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := unnabc_options(c.rule_options(unicorn_no_adjacent_block_comments))!
	ignore := c.unc_option_regexps(o, 'ignore')!
	comments := c.file_comments(root)
	stats.checked += comments.len
	findings := c.uncss_adjacent_findings(c.file_text(), comments, ignore)!
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncss_adjacent_findings are the reports on the comments of a text.
fn (mut c Checker) uncss_adjacent_findings(source string, comments []SourceToken, ignore []UncRegexp) ![]Finding {
	mut findings := []Finding{}
	mut group := []UncommentsBlock{}
	for comment in comments {
		found, candidate := c.unnabc_candidate(source, comment, ignore)!
		if group.len > 0 {
			previous := group[group.len - 1]
			if !found || previous.indentation != candidate.indentation
				|| !unnabc_is_gap(source[previous.comment.end..candidate.comment.start]) {
				findings << c.unnabc_problem(group, source, ignore)!
				group = []UncommentsBlock{}
			}
		}
		if found {
			group << candidate
		}
	}
	findings << c.unnabc_problem(group, source, ignore)!
	return findings
}

// uncss_no_adjacent_block_comments is the rule on a .css file.
fn (mut f CssFile) uncss_no_adjacent_block_comments() ! {
	mut c := f.checker
	ignore := c.unc_option_regexps(unnabc_options(f.options)!, 'ignore')!
	f.uncss_on_root()
	for finding in c.uncss_adjacent_findings(f.src, f.uncss_comments(), ignore)! {
		f.uncss_add_comment(finding)
	}
}
