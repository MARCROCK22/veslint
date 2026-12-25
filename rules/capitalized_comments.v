module rules

import jsregexp
import json2
import time

// Port of the `capitalized-comments` rule of ESLint 10.17.0.

const capc_messages = {
	'unexpectedLowercaseComment': 'Comments should not begin with a lowercase character.'
	'unexpectedUppercaseComment': 'Comments should not begin with an uppercase character.'
}

// COMMENTS_IGNORE_PATTERN of ast-utils, MAYBE_URL and LETTER_PATTERN.
const capc_default_ignore = r'^\s*(?:eslint|jshint\s+|jslint\s+|istanbul\s+|globals?\s+|exported\s+|jscs)'
const capc_maybe_url = r'^\s*[^:/?#\s]+:\/\/[^?#]'
const capc_letter = r'\p{L}'

// CapcOptions are the options for the comments of a type.
struct CapcOptions {
	ignore_pattern     string
	ignore_inline      bool
	ignore_consecutive bool
}

// CapcRule is `always` or `never`, with the options for the line comments and for the block ones.
struct CapcRule {
	always bool
	line   CapcOptions
	block  CapcOptions
}

fn capc_options(options []json2.Any) !CapcRule {
	capitalize := if options.len > 0 { options[0] } else { json2.Any('always') }
	if capitalize !is string || capitalize.str() !in ['always', 'never'] {
		return error('the first option of `${capitalized_comments}` must be "always" or "never"')
	}
	o := option_object(capitalized_comments, cna_after_first(options), ['ignorePattern',
		'ignoreInlineComments', 'ignoreConsecutiveComments', 'line', 'block'])!
	return CapcRule{
		always: capitalize.str() == 'always'
		line:   capc_options_of(o, 'line')!
		block:  capc_options_of(o, 'block')!
	}
}

// capc_options_of ports getNormalizedOptions.
fn capc_options_of(o OptionObject, which string) !CapcOptions {
	own := if which in o.values {
		OptionObject{
			rule:   o.rule
			values: unnames_object(o, which)!
		}
	} else {
		o
	}
	return CapcOptions{
		ignore_pattern:     unnames_text(own, 'ignorePattern', '')!
		ignore_inline:      own.bool_value('ignoreInlineComments')!
		ignore_consecutive: own.bool_value('ignoreConsecutiveComments')!
	}
}

fn (mut c Checker) lint_capitalized_comments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := capc_options(c.rule_options(capitalized_comments))!
	file := c.cna_file(root, abs_path) or { return findings }
	default_ignore := c.cna_regexps([capc_default_ignore])!
	maybe_url := c.cna_regexps([capc_maybe_url])!
	letter := c.cna_regexps([capc_letter])!
	line_ignore := c.capc_ignore(o.line)!
	block_ignore := c.capc_ignore(o.block)!
	for comment in file.tokens.comments {
		if comment.kind == .shebang_comment {
			continue
		}
		stats.checked++
		is_block := comment.kind == .block_comment
		options := if is_block { o.block } else { o.line }
		ignore := if is_block { block_ignore } else { line_ignore }
		value := file.comment_value(comment)
		// isCommentValid: the default pattern first, and the others without the asterisks.
		if unc_matches_any_regexp(value, default_ignore) {
			continue
		}
		text := value.replace('*', '')
		if ignore.len > 0 && unc_matches_any_regexp(text, ignore) {
			continue
		}
		previous := file.tokens.before(comment.start, true)
		if options.ignore_inline {
			if before := previous {
				if after := file.tokens.after(comment.end, true) {
					if c.cna_line(file.t, before.end) == c.cna_line(file.t, comment.start) && c.cna_line(file.t, comment.end) == c.cna_line(file.t, after.start) {
						continue
					}
				}
			}
		}
		if options.ignore_consecutive {
			if before := previous {
				if before.kind in [.line_comment, .block_comment] {
					continue
				}
			}
		}
		if unc_matches_any_regexp(text, maybe_url) {
			continue
		}
		// The first character that is not white space.
		start := slay_space_prefix(text)
		if start >= text.len {
			continue
		}
		first := text[start..start + utf8_char_len(text[start])]
		if !unc_matches_any_regexp(first, letter) {
			continue
		}
		units := utf16_units(first)
		changed := if o.always { jsregexp.js_to_upper(units) } else { jsregexp.js_to_lower(units) }
		if changed == units {
			continue
		}
		// What is before it in the comment is asterisks and white space.
		at := comment.start + 2 + value.index(first) or { 0 }
		findings << Finding{
			stmt:       c.position_range(comment.start, comment.end)
			message_id: if o.always {
				'unexpectedLowercaseComment'
			} else {
				'unexpectedUppercaseComment'
			}
			has_fix:    true
			fix:        fix_replace_range(at, at + first.len, stv_units_string(changed))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// capc_ignore ports createRegExpForIgnorePatterns.
fn (mut c Checker) capc_ignore(options CapcOptions) ![]UncRegexp {
	if options.ignore_pattern == '' {
		return []UncRegexp{}
	}
	return c.cna_regexps(['^\\s*(?:${options.ignore_pattern})'])
}
