module rules

import time

// Port of the `unicorn/no-asterisk-prefix-in-documentation-comments` rule of eslint-plugin-unicorn
// 81.0.2, with its fix, for JavaScript and for CSS.

const unnapdc_messages = {
	'no-asterisk-prefix-in-documentation-comments': 'Remove asterisk prefixes and shared indentation from this comment.'
}

// unnapdc_indentation is the tabs and spaces a line starts with.
fn unnapdc_indentation(line string) string {
	return line[..line.len - line.trim_left('\t ').len]
}

// unnapdc_is_blank_line ports isBlankLine: a line with only white space or the closing delimiter.
fn unnapdc_is_blank_line(line string) bool {
	return line.trim_left('\t ') in ['', '*/']
}

// unnapdc_remove_prefixes is the part of getFixedCommentText for a comment whose lines have asterisk
// prefixes.
fn unnapdc_remove_prefixes(text string, line_prefix string) string {
	linebreak := uncomments_first_linebreak(text)
	// .replaceAll(/^[\t ]+\*(?!\/)[\t ]?/gmv, () => linePrefix)
	mut out := ''
	mut at := 0
	for line in un_source_lines(text) {
		indentation := unnapdc_indentation(line)
		rest := line[indentation.len..]
		if indentation != '' && rest.starts_with('*') && !rest.starts_with('*/') {
			out += line_prefix
			after := rest[1..]
			out += if after.starts_with('\t') || after.starts_with(' ') {
				after[1..]
			} else {
				after
			}
		} else {
			out += line
		}
		at += line.len
		if at < text.len {
			len := un_line_break_len(text, at)
			out += text[at..at + len]
			at += len
		}
	}
	// .replace(/^(\/\*\*?!?)[\t ]+(?=[^\s*])/v, …)
	mut opening := if out.starts_with('/**') { '/**' } else { '/*' }
	if out[opening.len..].starts_with('!') {
		opening += '!'
	}
	first_text := out[opening.len..].trim_left('\t ')
	first, first_len := uncomments_char_at(first_text, 0)
	if first_text.len < out.len - opening.len && first_len > 0 && first != `*`
		&& !is_js_space(first) {
		out = opening + linebreak + line_prefix + first_text
	}
	// .replace(/(?<=\S)[\t ]+\*\/$/v, …)
	if out.ends_with('*/') {
		before := out[..out.len - 2]
		trimmed := before.trim_right('\t ')
		last, last_len := uncomments_char_before(trimmed, trimmed.len)
		if trimmed.len < before.len && last_len > 0 && !is_js_space(last) {
			out = trimmed + linebreak + line_prefix + '*/'
		}
	}
	return out
}

// unnapdc_fixed_text ports getFixedCommentText.
fn unnapdc_fixed_text(text string, line_prefix string) string {
	lines := un_source_lines(text)
	// The set of the indentations before an asterisk that are longer than the prefix of the first line;
	// '' is for a line without one (undefined).
	mut prefixes := []string{}
	for line in lines[1..] {
		if unnapdc_is_blank_line(line) {
			continue
		}
		indentation := unnapdc_indentation(line)
		valid := indentation != '' && line[indentation.len..].starts_with('*')
			&& indentation.starts_with(line_prefix) && indentation.len > line_prefix.len
		prefix := if valid { indentation } else { '' }
		if prefix !in prefixes {
			prefixes << prefix
		}
	}
	// When asterisk prefixes are inconsistent, the asterisks may be content, like the indented Markdown
	// list markers left by a previous fix.
	if prefixes.len > 1 {
		return text
	}
	has_prefix := prefixes.len == 1 && prefixes[0] != ''
	mut fixed := if has_prefix { unnapdc_remove_prefixes(text, line_prefix) } else { text }
	// .replace(/^([\t ]*)\*\/$/mv, …): the closing delimiter alone on its line.
	mut fixed_lines := un_source_lines(fixed)
	closing := fixed_lines[fixed_lines.len - 1]
	indentation := unnapdc_indentation(closing)
	if closing[indentation.len..] == '*/' && (has_prefix
		|| (indentation.len > line_prefix.len && indentation.starts_with(line_prefix))) {
		fixed = fixed[..fixed.len - closing.len] + line_prefix + '*/'
		fixed_lines = un_source_lines(fixed)
	}
	mut shared := ''
	mut has_shared := false
	for line in fixed_lines[1..] {
		if unnapdc_is_blank_line(line) {
			continue
		}
		own := unnapdc_indentation(line)
		if !has_shared {
			shared = own
			has_shared = true
		}
		mut length := 0
		for length < own.len && length < shared.len && own[length] == shared[length] {
			length++
		}
		shared = shared[..length]
	}
	if has_shared && shared.starts_with(line_prefix) && shared.len > line_prefix.len {
		return un_reindent_text(fixed, shared, line_prefix)
	}
	return fixed
}

// uncss_asterisk_finding is the report on a comment whose text the rule looks at, when it has something
// to fix.
fn (c &Checker) uncss_asterisk_finding(source string, comment SourceToken) ?Finding {
	text := source[comment.start..comment.end]
	line_prefix := source[un_line_start(source, comment.start)..comment.start]
	if line_prefix.trim_left('\t ') != '' {
		return none
	}
	fixed := unnapdc_fixed_text(text, line_prefix)
	if fixed == text {
		return none
	}
	return Finding{
		...c.uncomments_finding(comment, 'no-asterisk-prefix-in-documentation-comments', map[string]string{})
		has_fix: true
		fix:     fix_replace_range(comment.start, comment.end, fixed)
	}
}

// uncss_no_asterisk_prefix is the rule on a .css file, where it is for every comment.
fn (mut f CssFile) uncss_no_asterisk_prefix() {
	f.uncss_on_root()
	for comment in f.uncss_comments() {
		if es_has_line_break(f.src[comment.start..comment.end]) {
			f.uncss_add_comment(f.checker.uncss_asterisk_finding(f.src, comment) or { continue })
		}
	}
}

fn (mut c Checker) lint_unicorn_no_asterisk_prefix_in_documentation_comments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	source := c.file_text()
	for comment in c.file_comments(root) {
		stats.checked++
		if comment.kind != .block_comment {
			continue
		}
		text := source[comment.start..comment.end]
		if uncomments_opening_delimiter(text) != '/**' || !es_has_line_break(text) {
			continue
		}
		// Changes to the last line can activate or deactivate a TypeScript suppression directive.
		last := text[un_line_start(text, text.len)..]
		if last.contains('@ts-expect-error') || last.contains('@ts-ignore') {
			continue
		}
		findings << c.uncss_asterisk_finding(source, comment) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
