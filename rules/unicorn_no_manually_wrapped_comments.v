module rules

import offsets
import time

// Port of the `unicorn/no-manually-wrapped-comments` rule of eslint-plugin-unicorn 81.0.2, with its fix
// and its suggestion, for JavaScript and for CSS.

const unnmwc_messages = {
	'no-manually-wrapped-comments': 'Avoid manually wrapping comments.'
	'join-comment-lines':           'Join the comment lines.'
}

// The flags of \p{RGI_Emoji} (Unicode 17), as the letters of their regional indicators.
const unnmwc_flags = 'AC AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO CP CQ CR CU CV CW CX CY CZ DE DG DJ DK DM DO DZ EA EC EE EG EH ER ES ET EU FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY HK HM HN HR HT HU IC ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TA TC TD TF TG TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM UN US UY UZ VA VC VE VG VI VN VU WF WS XK YE YT ZA ZM ZW'.split(' ')

// The flags of England, Scotland and Wales: a black flag, the tags of these letters and the end tag.
const unnmwc_subdivision_flags = ['gbeng', 'gbsct', 'gbwls']

// directivePrefixPattern, but what unnmwc_is_ignored_text tests by itself.
const unnmwc_directive_prefix_pattern = UncommentsPattern{r'^(?:eslint(?:$|\s|-)|globals?\b|exported\b|noinspection\b|yamllint(?:$|\s)|(?:c8|istanbul|v8)\s+ignore\b|(?:biome|deno|dprint|oxlint|prettier)-)', 'v', [
	'eslint',
	'global',
	'exported',
	'noinspection',
	'yamllint',
	'ignore',
	'biome-',
	'deno-',
	'dprint-',
	'oxlint-',
	'prettier-',
]}
const unnmwc_copyright_pattern = UncommentsPattern{r'^(?:©|copyright\b)', 'iv', [
	'©',
	'copyright',
]}

// annotationCommentPattern, copyrightCommentPattern, structuredCommentPattern and urlPattern.
const unnmwc_ignored_patterns = [
	unnmwc_directive_prefix_pattern,
	UncommentsPattern{r'^[A-Z]{2,}(?:\([^\)]+\))?:', 'v', [':']},
	unnmwc_copyright_pattern,
	UncommentsPattern{r'^(?:language=\S+|(?:end)?region(?:$|\s)|<\/?editor-fold\b)', 'v', [
		'language=',
		'region',
		'editor-fold',
	]},
	UncommentsPattern{r'\bhttps?:\/\/|www\.', 'v', ['http', 'www.']},
]

const unnmwc_code_markers = ['`', '{', '}', '(', ')', '[', ']', '/*', '*/']

const unnmwc_prose_parenthetical = r'(?<!\p{Letter})(\p{Letter}+[\t ]+\p{Letter}+[\t ]+)\(\p{Letter}+(?:[\t ]+\p{Letter}+)+\)(?=,?[\t ]+\p{Letter})'
const unnmwc_prose_opening = r'^\p{Uppercase_Letter}\p{Letter}+[\t ]+\p{Lowercase_Letter}'
const unnmwc_code_operator = r'^[\p{ID_Continue}$]+[\t ]+(?:as|in|instanceof|satisfies)\b'
const unnmwc_continuation = "^\\p{Lowercase_Letter}[\\p{Decimal_Number}\\p{Lowercase_Letter}\\p{Mark}'\\-’]*,?[\\t ]+\\p{Letter}"

// The words of reserved-identifiers 1.2.0, and those the rule adds.
const unnmwc_code_keywords = ['await', 'break', 'case', 'catch', 'class', 'const', 'continue',
	'debugger', 'default', 'delete', 'do', 'else', 'enum', 'export', 'extends', 'false', 'finally',
	'for', 'function', 'if', 'import', 'in', 'instanceof', 'new', 'null', 'return', 'super', 'switch',
	'this', 'throw', 'true', 'try', 'typeof', 'var', 'void', 'while', 'with', 'yield', 'implements',
	'interface', 'let', 'package', 'private', 'protected', 'public', 'static', 'arguments', 'eval',
	'asserts', 'infer', 'keyof', 'readonly', 'unique']

// UnnmwcFile is what the rule reads of a file.
struct UnnmwcFile {
	source                string
	lines                 []string
	starts                offsets.LineStarts // the lines of the parser, not always `lines`
	comments              []SourceToken
	has_line_sensitive    bool // a directive that depends on the lines of the file
	eslint_disabled_lines map[int]bool
	is_css                bool
}

// line is the line (from 1) of a byte offset.
fn (f &UnnmwcFile) line(offset int) int {
	return f.starts.line_index(offset) + 1
}

// column is the column (from 0) of a byte offset in its line.
fn (f &UnnmwcFile) column(offset int) int {
	return utf16_length_of(f.source[f.starts.line_start(offset)..offset])
}

// text is a comment with its delimiters.
fn (f &UnnmwcFile) text(comment SourceToken) string {
	return f.source[comment.start..comment.end]
}

// value ports getCommentText: the trimmed text of a comment.
fn (f &UnnmwcFile) value(comment SourceToken) string {
	text := f.text(comment)
	if comment.kind == .block_comment {
		return uncomments_trim(text[2..text.len - 2])
	}
	return uncomments_trim(text[2..])
}

// is_at_start_of_line ports isAtStartOfLine.
fn (f &UnnmwcFile) is_at_start_of_line(comment SourceToken) bool {
	return uncomments_skip_space_back(f.source, comment.start) <= f.starts.line_start(comment.start)
}

// is_blank_line ports isBlankLine.
fn (f &UnnmwcFile) is_blank_line(line int) bool {
	return line < 1 || line > f.lines.len || uncomments_trim(f.lines[line - 1]) == ''
}

// can_autofix_between_lines ports canAutofixBetweenLines.
fn (f &UnnmwcFile) can_autofix_between_lines(start int, end int) bool {
	return !f.has_line_sensitive && start !in f.eslint_disabled_lines
		&& end !in f.eslint_disabled_lines
}

// has_standalone_comment_on_line ports hasStandaloneCommentOnLine.
fn (f &UnnmwcFile) has_standalone_comment_on_line(last_index int, line int) bool {
	mut first := -1
	for index := last_index; index >= 0 && index < f.comments.len; index-- {
		start := f.line(f.comments[index].start)
		if start > line || f.line(f.comments[index].end) < line {
			break
		}
		if start < line {
			return true
		}
		first = index
	}
	return first >= 0 && f.is_at_start_of_line(f.comments[first])
}

// is_consecutive ports isConsecutiveComment.
fn (f &UnnmwcFile) is_consecutive(first SourceToken, second SourceToken) bool {
	return f.line(first.end) + 1 == f.line(second.start)
		&& f.column(first.start) == f.column(second.start)
		&& uncomments_trim(f.source[first.end..second.start]) == ''
}

// unnmwc_line_comment_text ports getLineCommentText: the text of a line that is a line comment.
fn unnmwc_line_comment_text(line string) ?string {
	trimmed := uncomments_trim(line)
	return if trimmed.starts_with('//') { uncomments_trim(trimmed[2..]) } else { none }
}

// unnmwc_has_coverage_directive ports `coverageDirectivePattern.test(text)`:
// /(?:node:coverage\s+(?:disable|enable)|(?:node:coverage|istanbul|[cv]8)\s+ignore\s+(?:next|start|stop))\b/v.
fn unnmwc_has_coverage_directive(text string) bool {
	starts_with_word := fn [text] (at int, words []string) bool {
		for word in words {
			end := at + word.len
			if end <= text.len && text[at..end] == word
				&& (end == text.len || !uncomments_is_word(text[end])) {
				return true
			}
		}
		return false
	}
	for tool in ['node:coverage', 'istanbul', 'c8', 'v8'] {
		mut from := 0
		for {
			end := (text.index_after(tool, from) or { break }) + tool.len
			from = end
			at := uncomments_skip_space(text, end)
			if at == end {
				continue
			}
			if tool == 'node:coverage' && starts_with_word(at, ['disable', 'enable']) {
				return true
			}
			if !text[at..].starts_with('ignore') {
				continue
			}
			after := uncomments_skip_space(text, at + 'ignore'.len)
			if after > at + 'ignore'.len && starts_with_word(after, ['next', 'start', 'stop']) {
				return true
			}
		}
	}
	return false
}

// unnmwc_ends_sentence ports `sentenceEndPattern.test(text)`:
// /(?:[\p{Extended_Pictographic}!.:?]\p{Variation_Selector}?|\p{RGI_Emoji})$/v. A sequence of
// \p{RGI_Emoji} ends with a character of the first class, with a skin tone, with the combining keycap,
// or is a flag.
fn (mut c Checker) unnmwc_ends_sentence(text string) !bool {
	last, len := uncomments_char_before(text, text.len)
	if len == 0 {
		return false
	}
	if last in [`!`, `.`, `:`, `?`] || (last >= 0x1f3fb && last <= 0x1f3ff) {
		return true
	}
	if last < 0x80 {
		return false
	}
	before := text[..text.len - len]
	if last == 0x20e3 {
		keycap := before.trim_string_right('\ufe0f')
		return keycap.len < before.len && keycap.len > 0
			&& (keycap[keycap.len - 1].is_digit() || keycap[keycap.len - 1] in [`#`, `*`])
	}
	if last >= 0x1f1e6 && last <= 0x1f1ff {
		first, _ := uncomments_char_before(before, before.len)
		return first >= 0x1f1e6 && first <= 0x1f1ff
			&& [u8(`A` + (first - 0x1f1e6)), u8(`A` + (last - 0x1f1e6))].bytestr() in unnmwc_flags
	}
	if last == 0xe007f {
		return unnmwc_subdivision_flags.any(before.ends_with('\U0001f3f4' +
			it.runes().map(rune(0xe0000 + int(it)).str()).join('')))
	}
	_, before_len := uncomments_char_before(before, before.len)
	return c.uncomments_test(r'[\p{Extended_Pictographic}!.:?]\p{Variation_Selector}?$', 'v', text[text.len - len - before_len..])!
}

// unnmwc_is_ignored_text ports isIgnoredCommentText.
fn (mut c Checker) unnmwc_is_ignored_text(text string) !bool {
	if text.len > 0 {
		// /^[#\/@]/, separatorCommentPattern (/^[#*\-=_~]{3,}$/) and listCommentPattern
		// (/^(?:[*+\-]\s|\d+(?:\.|\))\s)/).
		if text[0] in [`#`, `/`, `@`]
			|| (text.len >= 3 && text.bytes().all(it in [`#`, `*`, `-`, `=`, `_`, `~`])) {
			return true
		}
		mut digits := 0
		for digits < text.len && text[digits].is_digit() {
			digits++
		}
		if text[0] in [`*`, `+`, `-`]
			|| (digits > 0 && digits < text.len && text[digits] in [`.`, `)`]) {
			if uncomments_skip_space(text, digits + 1) > digits + 1 {
				return true
			}
		}
	}
	return text.starts_with('-*-') || text.starts_with('SPDX-')
		|| unnmwc_code_markers.any(text.contains(it))
		|| c.uncomments_test_any(unnmwc_ignored_patterns, text)!
		|| c.uncomments_is_tooling_directive(text)!
}

// unnmwc_is_prose ports isProseText.
fn (mut c Checker) unnmwc_is_prose(text string) !bool {
	return text != '' && !c.unnmwc_is_ignored_text(text)!
}

// unnmwc_is_line_prose ports isLineCommentProseText: a parenthetical of words between words is prose.
fn (mut c Checker) unnmwc_is_line_prose(text string) !bool {
	if text.contains('(') && c.uncomments_test(r'^\p{Uppercase_Letter}', 'v', text)! {
		regex := c.cached_js_regex(unnmwc_prose_parenthetical, 'v')!
		found, start, end, slots := regex.exec(utf16_units(text), 0)!
		if found {
			runes := text.runes()
			return c.unnmwc_is_prose(runes[..start].string() +
				runes[slots[2]..slots[3]].string() + runes[end..].string())!
		}
	}
	return c.unnmwc_is_prose(text)!
}

// unnmwc_is_standalone_prose ports isStandaloneProseLineComment.
fn (mut c Checker) unnmwc_is_standalone_prose(f &UnnmwcFile, comment SourceToken) !bool {
	return comment.kind == .line_comment && !f.text(comment).starts_with('//!')
		&& f.is_at_start_of_line(comment) && c.unnmwc_is_line_prose(f.value(comment))!
}

// unnmwc_is_boundary ports isWrappedCommentBoundary.
fn (mut c Checker) unnmwc_is_boundary(f &UnnmwcFile, first SourceToken, second SourceToken) !bool {
	if first.kind != .line_comment || second.kind != .line_comment
		|| !f.is_consecutive(first, second) {
		return false
	}
	return !c.unnmwc_ends_sentence(f.value(first))! && c.unnmwc_is_standalone_prose(f, first)!
		&& c.unnmwc_is_standalone_prose(f, second)!
		&& !c.unb_is_disable_or_enable_directive(first)
		&& !c.unb_is_disable_or_enable_directive(second)
}

// unnmwc_is_separated ports isSeparatedCommentGroup.
fn (mut c Checker) unnmwc_is_separated(f &UnnmwcFile, group []SourceToken) !bool {
	line := f.line(group[0].start)
	if !f.is_blank_line(line - 1) {
		previous := unnmwc_line_comment_text(f.lines[line - 2]) or { return false }
		if !c.unnmwc_ends_sentence(previous)! {
			return false
		}
	}
	last := group[group.len - 1]
	end_line := f.line(last.end)
	if f.is_blank_line(end_line + 1) {
		return true
	}
	unnmwc_line_comment_text(f.lines[end_line]) or { return false }
	return c.unnmwc_ends_sentence(f.value(last))!
}

// unnmwc_can_join ports canJoinLineComments.
fn unnmwc_can_join(f &UnnmwcFile, first_index int, length int) bool {
	group := f.comments[first_index..first_index + length]
	// A single token can be a tooling marker such as `highlight-end` or `---cut---`.
	if !f.value(group[0]).runes().any(is_js_space(it))
		|| f.has_standalone_comment_on_line(first_index - 1, f.line(group[0].start) - 1)
		|| f.has_standalone_comment_on_line(first_index + length, f.line(group[length - 1].end) + 1) {
		return false
	}
	for comment in group {
		// Preserve explicit indentation and Markdown hard line breaks.
		raw := f.text(comment)[2..]
		value := f.value(comment)
		if raw.starts_with('\t') || raw.starts_with(' \t') || raw.starts_with('  ')
			|| raw.ends_with('  ') || raw.ends_with('\\') || value.contains('=')
			|| value.ends_with(';') {
			return false
		}
	}
	return true
}

// unnmwc_starts_like_code ports startsLikeCode.
fn (mut c Checker) unnmwc_starts_like_code(text string) !bool {
	return text.all_before('\t').all_before(' ') in unnmwc_code_keywords
		|| c.uncomments_test(unnmwc_code_operator, 'v', text)!
}

// unnmwc_with_edit ports getJoinEdit: the edit is a fix, or a suggestion.
fn unnmwc_with_edit(finding Finding, fix Fix, can_autofix bool) Finding {
	if can_autofix {
		return Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	}
	return Finding{
		...finding
		suggestions: [Suggestion{
			message_id: 'join-comment-lines'
			fix:        fix
		}]
	}
}

// UnnmwcLine is a line of a block comment without the white space around it and its `*`.
struct UnnmwcLine {
	text  string
	start int
	end   int
}

// unnmwc_block_lines ports getBlockCommentLines.
fn unnmwc_block_lines(f &UnnmwcFile, comment SourceToken) []UnnmwcLine {
	mut lines := []UnnmwcLine{}
	mut at := comment.start + 2
	mut end := comment.end - 2
	if f.is_css {
		// The comment at the end of a .css file may not have its end.
		end = at + if comment.end - at > 1 && f.source[..comment.end].ends_with('*/') {
			comment.end - at - 2
		} else {
			uncss_slice_units(f.source[comment.start..comment.end], 2, -2).len
		}
	}
	text_lines := if f.is_css {
		uncss_source_lines(f.source[at..end])
	} else {
		un_source_lines(f.source[at..end])
	}
	for line in text_lines {
		mut content := uncomments_trim_start(line)
		if content.starts_with('*') {
			content = uncomments_trim_start(content[1..])
		}
		text := uncomments_trim_end(content)
		start := at + line.len - content.len
		lines << UnnmwcLine{text, start, start + text.len}
		at += line.len
		if at < end {
			at += if f.is_css && f.source[at] == `\f` { 1 } else { un_line_break_len(f.source, at) }
		}
	}
	return lines
}

// unnmwc_block_problems ports getBlockCommentProblems.
fn (mut c Checker) unnmwc_block_problems(f &UnnmwcFile, comment SourceToken) ![]Finding {
	mut findings := []Finding{}
	lines := unnmwc_block_lines(f, comment)
	for line in lines {
		// isLicenseLine
		if line.text.starts_with('SPDX-') || line.text.starts_with('@license')
			|| c.uncomments_test_any([unnmwc_copyright_pattern], line.text)! {
			return findings
		}
	}
	mut next := 0
	for next < lines.len {
		index := next
		next++
		if !c.unnmwc_is_prose(lines[index].text)! {
			continue
		}
		mut length := 1
		for index + length < lines.len
			&& !c.unnmwc_ends_sentence(lines[index + length - 1].text)!
			&& c.unnmwc_is_prose(lines[index + length].text)! {
			length++
		}
		if length == 1 {
			continue
		}
		next = index + length
		group := lines[index..next]
		last := group[length - 1]
		// The start and end of a block comment separate its content from the surrounding code, like a
		// blank line does.
		if index > 0 && lines[index - 1].text != ''
			&& !c.unnmwc_ends_sentence(lines[index - 1].text)! {
			continue
		}
		if next < lines.len && lines[next].text != '' && !c.unnmwc_ends_sentence(last.text)! {
			continue
		}
		text := group.map(it.text).join(' ')
		if c.unnmwc_is_joined_directive(text)! {
			continue
		}
		findings << unnmwc_with_edit(Finding{
			stmt:       c.position_range(group[0].start, last.end)
			message_id: 'no-manually-wrapped-comments'
			text_loc:   true
		}, fix_replace_range(group[0].start, last.end, text), f.can_autofix_between_lines(f.line(group[0].start),
			f.line(last.end)))
	}
	return findings
}

// unnmwc_is_joined_directive ports isJoinedToolingDirective: some coverage tools recognize directives
// even without comment delimiters.
fn (mut c Checker) unnmwc_is_joined_directive(text string) !bool {
	return unnmwc_has_coverage_directive(text) || c.uncomments_is_tooling_directive(text)!
}

// unnmwc_group_problem is the part of `create` for a group of line comments: at most one report.
fn (mut c Checker) unnmwc_group_problem(f &UnnmwcFile, first_index int, length int) ![]Finding {
	group := f.comments[first_index..first_index + length]
	values := group.map(f.value(it))
	is_separated := c.unnmwc_is_separated(f, group)!
	if !is_separated {
		for value in values[1..] {
			if !c.uncomments_test(unnmwc_continuation, 'v', value)! {
				return []Finding{}
			}
		}
	}
	text := values.join(' ')
	has_parenthetical := text.contains('(')
	if (!is_separated || has_parenthetical) && !unnmwc_can_join(f, first_index, length) {
		return []Finding{}
	}
	if c.unnmwc_is_joined_directive(text)! {
		return []Finding{}
	}
	first := group[0]
	last := group[length - 1]
	// Parenthetical prose is only eligible for suggestions.
	mut can_autofix := !has_parenthetical
		&& f.can_autofix_between_lines(f.line(first.start), f.line(last.end))
	if can_autofix && !is_separated {
		can_autofix = c.uncomments_test(unnmwc_prose_opening, 'v', values[0])!
		for value in values {
			can_autofix = can_autofix && !c.unnmwc_starts_like_code(value)!
		}
	}
	return [
		unnmwc_with_edit(c.uncomments_finding(first, 'no-manually-wrapped-comments', map[string]string{}),
			fix_replace_range(first.start, last.end, '// ' + text), can_autofix),
	]
}

// uncss_has_line_sensitive: the text has a directive that depends on the lines of the file.
fn (mut c Checker) uncss_has_line_sensitive(source string) !bool {
	return unnmwc_has_coverage_directive(source) || uncomments_has_vim_modeline(source)
		|| c.uncomments_has_cspell_directive(source, true)!
}

// uncss_no_manually_wrapped_comments is the rule on a .css file, whose comments are all of the kind that
// can span lines.
fn (mut f CssFile) uncss_no_manually_wrapped_comments() ! {
	mut c := f.checker
	mut disabled := map[int]bool{}
	for directive in f.directives {
		if directive.label == 'eslint-disable-line' {
			disabled[directive.line] = true
		} else if directive.label == 'eslint-disable-next-line' {
			disabled[directive.end_line + 1] = true
		}
	}
	comments := f.uncss_comments()
	file := &UnnmwcFile{
		source:                f.src
		starts:                offsets.uncss_line_starts(f.locator.starts)
		comments:              comments
		has_line_sensitive:    c.uncss_has_line_sensitive(f.src)!
		eslint_disabled_lines: disabled
		is_css:                true
	}
	f.uncss_on_root()
	for comment in comments {
		if file.line(comment.start) == file.line(comment.end) || !file.is_at_start_of_line(comment) {
			continue
		}
		for finding in c.unnmwc_block_problems(file, comment)! {
			f.uncss_add(finding)
		}
	}
}

fn (mut c Checker) lint_unicorn_no_manually_wrapped_comments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	source := c.file_text()
	comments := c.file_comments(root)
	starts := c.parser_line_starts(source)
	mut disabled := map[int]bool{}
	for directive in c.unc_disable_directives(&SourceTokens{ comments: comments }) {
		if directive.kind == 'disable-line' {
			disabled[starts.line_index(directive.comment.start) + 1] = true
		} else if directive.kind == 'disable-next-line' {
			disabled[starts.line_index(directive.comment.end) + 2] = true
		}
	}
	f := &UnnmwcFile{
		source:                source
		lines:                 un_source_lines(source)
		starts:                starts
		comments:              comments
		has_line_sensitive:    c.uncss_has_line_sensitive(source)!
		eslint_disabled_lines: disabled
	}
	mut next := 0
	for next < comments.len {
		index := next
		next++
		stats.checked++
		comment := comments[index]
		// isStandaloneMultilineBlockComment
		if comment.kind == .block_comment && f.line(comment.start) != f.line(comment.end)
			&& f.is_at_start_of_line(comment) {
			findings << c.unnmwc_block_problems(f, comment)!
			continue
		}
		for next < comments.len && c.unnmwc_is_boundary(f, comments[next - 1], comments[next])! {
			next++
		}
		if next - index > 1 {
			findings << c.unnmwc_group_problem(f, index, next - index)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
