module rules

import json2
import time

// Port of the `no-inline-comments` rule of ESLint 10.17.0.

const nilc_messages = {
	'unexpectedInlineComment': 'Unexpected comment inline with code.'
}

// nilc_options is `ignorePattern`, '' without it.
fn nilc_options(options []json2.Any) !string {
	return unnames_text(option_object(no_inline_comments, options, ['ignorePattern'])!, 'ignorePattern',
		'')
}

fn (mut c Checker) lint_no_inline_comments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	pattern := nilc_options(c.rule_options(no_inline_comments))!
	file := c.cna_file(root, abs_path) or { return findings }
	if file.tokens.comments.len == 0 {
		return findings
	}
	ignore := if pattern == '' { []UncRegexp{} } else { c.cna_regexps([pattern])! }
	lines := slay_lines(file.src)
	mut first := 0 // the line of the comment: they come in order
	for comment in file.tokens.comments {
		if comment.kind == .shebang_comment {
			continue
		}
		stats.checked++
		// The text of the lines of the comment before and after it.
		mut preamble := ''
		mut postamble := ''
		if c.is_vue() {
			// The lines of `loc` are vue-eslint-parser's, which only end at a line feed.
			start := c.vue.doc.loc(comment.start)
			end := c.vue.doc.loc(comment.end)
			line := lines[start.line - 1]
			last := lines[end.line - 1]
			preamble = js_trim(file.src[line.start..slay_offset_at(file.src, line, start.column)])
			postamble = js_trim(file.src[slay_offset_at(file.src, last, end.column)..last.end])
		} else {
			for lines[first].end < comment.start {
				first++
			}
			mut last := first
			for lines[last].end < comment.end {
				last++
			}
			preamble = js_trim(file.src[lines[first].start..comment.start])
			postamble = js_trim(file.src[comment.end..lines[last].end])
		}
		if preamble == '' && postamble == '' {
			continue
		}
		value := file.comment_value(comment)
		if ignore.len > 0 && unc_matches_any_regexp(value, ignore) {
			continue
		}
		// A comment alone in the braces of a JSX element.
		if preamble in ['', '{'] && postamble in ['', '}'] && !file.svelte {
			enclosing := un_node_by_range_index(file.t, comment.start) or { -1 }
			if cna_is(file.t, enclosing, .jsx_empty_expression) {
				continue
			}
		}
		// isDirectiveComment
		trimmed := js_trim(value)
		if (comment.kind == .line_comment && trimmed.starts_with('eslint-'))
			|| (comment.kind == .block_comment && nwc_is_directive(trimmed)) {
			continue
		}
		findings << Finding{
			stmt:       c.position_range(comment.start, comment.end)
			message_id: 'unexpectedInlineComment'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
