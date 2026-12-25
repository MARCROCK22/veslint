module rules

import jsregexp

// What the rules of eslint-plugin-unicorn 81.0.2 about comments share: rules/shared/
// comment-directive.js (uncomments_is_tooling_directive), rules/shared/single-content-line-block-
// comment.js (uncomments_single_content_line_block) and the reading of characters next to a place.
// The comments of a file (utils/get-comments.js) are `c.file_comments(root)`, at the file's offsets.

// UncommentsPattern is a regular expression of the source of a rule. Any text it matches has one of
// `needles` (in lower case with the `i` flag): most comments have none and need no matching. Without
// needles it always runs.
struct UncommentsPattern {
	source  string
	flags   string
	needles []string
}

// The patterns of DIRECTIVE_PATTERNS, but /^\s*:/v, vimModelinePattern and cspellDirectivePattern, which
// uncomments_is_tooling_directive tests without a regular expression.
const uncomments_directive_patterns = [
	UncommentsPattern{r'^\s*[#@]\s*source(?:Mapping)?URL=', 'v', ['URL=']},
	UncommentsPattern{r'^\s*#(?:end)?region\b', 'v', ['region']},
	UncommentsPattern{r'-\*-.*-\*-', 'v', ['-*-']},
	UncommentsPattern{r'^\s*eslint(?:-env|-enable|-disable(?:-(?:next-)?line)?)?(?:\s|:|$)', 'v', [
		'eslint',
	]},
	UncommentsPattern{r'^\s*(?:jshint|[jt]slint|jscs|globals?|exported|no default|noinspection)(?:\s|:|$)', 'v', [
		'jshint',
		'slint',
		'jscs',
		'global',
		'exported',
		'no default',
		'noinspection',
	]},
	UncommentsPattern{r'^\s*(?:\*\s*)?flowlint(?:-(?:line|next-line))?(?:\s|:|$)', 'v', [
		'flowlint',
	]},
	UncommentsPattern{r'^\s*flow-include(?:\s|$)', 'v', ['flow-include']},
	UncommentsPattern{r'^\s*(?:c8|istanbul|node:coverage|nyc|v8)\s+ignore(?:\s|$)', 'v', ['ignore']},
	UncommentsPattern{r'^\s*node:coverage\s+(?:disable|enable)(?:\s|$)', 'v', ['node:coverage']},
	UncommentsPattern{r'^\s*(?:biome|deno|dprint|oxlint|prettier)-(?:ignore|lint-ignore|disable|enable)(?:-(?:line|next-line|start|end|file|all))?(?:\s|$)', 'v', [
		'biome-',
		'deno-',
		'dprint-',
		'oxlint-',
		'prettier-',
	]},
	UncommentsPattern{r'^\s*stylelint-(?:disable|enable)\b', 'v', ['stylelint-']},
	UncommentsPattern{r'\bLocalWords:', 'v', ['LocalWords:']},
	UncommentsPattern{r'^\s*(?:[*\/]+\s*)?@ts-(?:ignore|expect-error)', 'v', ['@ts-']},
	UncommentsPattern{r'@jsx(?:frag|importsource|runtime|factory)?(?:\s|:|$)', 'iv', ['@jsx']},
	UncommentsPattern{r'^\s*@(?:ts-(?:check|nocheck)|(?:no)?flow|(?:jest|vitest)-environment|noformat|noprettier)(?:\s|:|$)', 'v', [
		'@ts-',
		'flow',
		'-environment',
		'noformat',
		'noprettier',
	]},
	UncommentsPattern{r'^\s*\$Flow(?:FixMe|ExpectedError)\[[^\]]+\](?:\s|:|$)', 'v', [r'$Flow']},
	UncommentsPattern{r'^\s*[#@]__(?:INLINE|NOINLINE|PURE|KEY|MANGLE_PROP|NO_SIDE_EFFECTS)__\s*$', 'v', [
		'__',
	]},
]

const uncomments_cspell_directive = r'\bc?spell(?:-?checker)?:'
const uncomments_cspell_line_directive = r'\bc?spell(?:-?checker)?::?\s*(?:disable|enable)\b'

// uncomments_has_odd_case: the text has U+017F or U+212A, the only characters that the `i` flag of the
// `u` and `v` modes takes for an ASCII letter (`s` and `k`) and `to_lower_ascii` does not.
fn uncomments_has_odd_case(text string) bool {
	return text.contains('\u017f') || text.contains('\u212a')
}

// uncomments_test is `new RegExp(source, flags).test(text)`, for flags without `g` and `y`.
fn (mut c Checker) uncomments_test(source string, flags string, text string) !bool {
	regex := c.cached_js_regex(source, flags)!
	found, _, _ := regex.exec_points(uncomments_points(text, regex.unicode), 0)!
	return found
}

// uncomments_points is a text as jsregexp reads it: its code points, or its UTF-16 units.
fn uncomments_points(text string, unicode bool) []u32 {
	if unicode {
		return text.runes().map(u32(it))
	}
	return utf16_units(text).map(u32(it))
}

// uncomments_test_any: some of the patterns matches the text.
fn (mut c Checker) uncomments_test_any(patterns []UncommentsPattern, text string) !bool {
	odd := uncomments_has_odd_case(text)
	lower := text.to_lower_ascii()
	for pattern in patterns {
		icase := pattern.flags.contains('i')
		if pattern.needles.len > 0 && !(icase && odd) {
			subject := if icase { lower } else { text }
			if !pattern.needles.any(subject.contains(it)) {
				continue
			}
		}
		if c.uncomments_test(pattern.source, pattern.flags, text)! {
			return true
		}
	}
	return false
}

// uncomments_is_tooling_directive ports isToolingDirective of shared/comment-directive.js.
fn (mut c Checker) uncomments_is_tooling_directive(text string) !bool {
	// /^\s*:/v
	start := uncomments_skip_space(text, 0)
	if start < text.len && text[start] == `:` {
		return true
	}
	return uncomments_has_vim_modeline(text) || c.uncomments_has_cspell_directive(text, false)!
		|| c.uncomments_test_any(uncomments_directive_patterns, text)!
}

// uncomments_has_vim_modeline ports `vimModelinePattern.test(text)`:
// /(?:^|[\t ])(?:vi|ex|[Vv]im(?:[<=>]?\d+)?):/mv.
fn uncomments_has_vim_modeline(text string) bool {
	mut from := 0
	for {
		colon := text.index_after(':', from) or { return false }
		from = colon + 1
		mut start := -1
		if colon >= 2 && text[colon - 2..colon] in ['vi', 'ex'] {
			start = colon - 2
		} else {
			mut digits := colon
			for digits > 0 && text[digits - 1].is_digit() {
				digits--
			}
			mut end := digits
			if digits < colon && digits > 0 && text[digits - 1] in [`<`, `=`, `>`] {
				end--
			}
			if end >= 3 && text[end - 3..end] in ['vim', 'Vim'] {
				start = end - 3
			}
		}
		if start < 0 {
			continue
		}
		before, _ := uncomments_char_before(text, start)
		if start == 0 || before in [`\t`, ` `] || uncomments_is_line_ending(before) {
			return true
		}
	}
	return false
}

// uncomments_has_cspell_directive ports `cspellDirectivePattern.test(text)` or, with `line`,
// `cspellLineDirectivePattern.test(text)`, without a regular expression: the text can be a whole file.
fn (mut c Checker) uncomments_has_cspell_directive(text string, line bool) !bool {
	if uncomments_has_odd_case(text) {
		source := if line { uncomments_cspell_line_directive } else { uncomments_cspell_directive }
		return c.uncomments_test(source, 'iv', text)!
	}
	mut from := 0
	for {
		colon := text.index_after(':', from) or { return false }
		from = colon + 1
		// Back from the colon: `checker`, `-`, `spell` and `c`.
		mut start := uncomments_word_back(text, colon, 'checker')
		if start < 0 {
			start = colon
		} else if start > 0 && text[start - 1] == `-` {
			start--
		}
		start = uncomments_word_back(text, start, 'spell')
		if start < 0 {
			continue
		}
		at_boundary := start == 0 || !uncomments_is_word(text[start - 1])
			|| (text[start - 1] in [`c`, `C`] && (start == 1 || !uncomments_is_word(text[start - 2])))
		if !at_boundary {
			continue
		}
		if !line {
			return true
		}
		mut after := colon + 1
		if after < text.len && text[after] == `:` {
			after++
		}
		after = uncomments_skip_space(text, after)
		for word in ['disable', 'enable'] {
			end := after + word.len
			if end <= text.len && text[after..end].to_lower_ascii() == word
				&& (end == text.len || !uncomments_is_word(text[end])) {
				return true
			}
		}
	}
	return false
}

// uncomments_word_back is where a word (in lower case) that ends at `end` starts, whatever its case;
// -1 without it.
fn uncomments_word_back(text string, end int, word string) int {
	start := end - word.len
	return if start >= 0 && text[start..end].to_lower_ascii() == word { start } else { -1 }
}

// uncomments_is_word: the byte is a `\w`.
fn uncomments_is_word(b u8) bool {
	return b.is_letter() || b.is_digit() || b == `_`
}

// uncomments_is_line_ending: `\n`, `\r`, U+2028 or U+2029.
fn uncomments_is_line_ending(r rune) bool {
	return r == `\n` || r == `\r` || r == 0x2028 || r == 0x2029
}

// uncomments_char_at is the character at a byte offset and its length in bytes, 0 at the end.
fn uncomments_char_at(text string, offset int) (rune, int) {
	if offset >= text.len {
		return rune(0), 0
	}
	if text[offset] < 0x80 {
		return rune(text[offset]), 1
	}
	mut end := offset + 1
	for end < text.len && text[end] & 0xc0 == 0x80 {
		end++
	}
	return text[offset..end].runes()[0], end - offset
}

// uncomments_char_before is the character that ends at a byte offset and its length in bytes, 0 at the
// start.
fn uncomments_char_before(text string, offset int) (rune, int) {
	if offset <= 0 {
		return rune(0), 0
	}
	if text[offset - 1] < 0x80 {
		return rune(text[offset - 1]), 1
	}
	mut start := offset - 1
	for start > 0 && text[start] & 0xc0 == 0x80 {
		start--
	}
	return text[start..offset].runes()[0], offset - start
}

// uncomments_skip_space is where the white space (`\s*`) at a byte offset ends.
fn uncomments_skip_space(text string, from int) int {
	mut at := from
	for {
		r, len := uncomments_char_at(text, at)
		if len == 0 || !is_js_space(r) {
			return at
		}
		at += len
	}
	return at
}

// uncomments_skip_space_back is where the white space that ends at a byte offset starts.
fn uncomments_skip_space_back(text string, from int) int {
	mut at := from
	for {
		r, len := uncomments_char_before(text, at)
		if len == 0 || !is_js_space(r) {
			return at
		}
		at -= len
	}
	return at
}

// uncomments_trim_start is `text.trimStart()`; uncomments_trim_end, `text.trimEnd()`.
fn uncomments_trim_start(text string) string {
	return text[uncomments_skip_space(text, 0)..]
}

fn uncomments_trim_end(text string) string {
	return text[..uncomments_skip_space_back(text, text.len)]
}

// uncomments_trim is `text.trim()`.
fn uncomments_trim(text string) string {
	return uncomments_trim_end(uncomments_trim_start(text))
}

// uncomments_lower is `text.toLowerCase()`.
fn uncomments_lower(text string) string {
	return utf16_to_string(jsregexp.js_to_lower(utf16_units(text)))
}

// uncomments_first_linebreak is `text.match(linebreakPattern)?.[0]`, '' for none.
fn uncomments_first_linebreak(text string) string {
	for i := 0; i < text.len; i++ {
		len := un_line_break_len(text, i)
		if len > 0 {
			return text[i..i + len]
		}
	}
	return ''
}

// uncomments_opening_delimiter ports getOpeningDelimiter.
fn uncomments_opening_delimiter(text string) string {
	return if text.starts_with('/**') && (text.len < 4 || text[3] != `*`) { '/**' } else { '/*' }
}

// UncommentsBlock is a block comment alone on its lines with only one line of content.
struct UncommentsBlock {
	comment      SourceToken
	text         string
	opening      string
	content_line string
	lines        []string
	normalized   string
	indentation  string
	line_start   int
	line_end     int
}

// uncomments_standalone_line_bounds ports getStandaloneLineBounds: the start and the end of the lines of
// a range that has only white space around it.
fn uncomments_standalone_line_bounds(source string, start int, end int) (bool, int, int) {
	mut line_start := start
	for {
		r, len := uncomments_char_before(source, line_start)
		if len == 0 || uncomments_is_line_ending(r) {
			break
		}
		if !is_js_space(r) {
			return false, 0, 0
		}
		line_start -= len
	}
	mut line_end := end
	for {
		r, len := uncomments_char_at(source, line_end)
		if len == 0 || uncomments_is_line_ending(r) {
			break
		}
		if !is_js_space(r) {
			return false, 0, 0
		}
		line_end += len
	}
	return true, line_start, line_end
}

// uncomments_single_content_line_block ports getSingleContentLineBlockComment. `source` is the file's
// text (c.file_text()).
fn (mut c Checker) uncomments_single_content_line_block(source string, comment SourceToken) !(bool, UncommentsBlock) {
	none_ := UncommentsBlock{}
	if comment.kind != .block_comment {
		return false, none_
	}
	standalone, line_start, line_end := uncomments_standalone_line_bounds(source, comment.start,
		comment.end)
	if !standalone {
		return false, none_
	}
	text := source[comment.start..comment.end]
	if !text.starts_with('/*') || !text.ends_with('*/') || text.starts_with('/*!') {
		return false, none_
	}
	opening := uncomments_opening_delimiter(text)
	inner := if text.len - 2 > opening.len { text[opening.len..text.len - 2] } else { '' }
	lines := un_source_lines(inner).map(uncomments_trim_start(it))
	content := lines.filter(it != '')
	if content.len != 1 {
		return false, none_
	}
	content_line := uncomments_trim_end(content[0])
	if opening == '/**' && content_line.starts_with('*') {
		return false, none_
	}
	normalized := lines.join('\n')
	if c.uncomments_is_tooling_directive(normalized)! {
		return false, none_
	}
	return true, UncommentsBlock{
		comment:      comment
		text:         text
		opening:      opening
		content_line: content_line
		lines:        lines
		normalized:   normalized
		indentation:  source[line_start..comment.start]
		line_start:   line_start
		line_end:     line_end
	}
}

// uncomments_line_ending ports getBlockCommentLineEnding: the line ending of the comment, else the one
// after it, else the one before it.
fn uncomments_line_ending(source string, block UncommentsBlock) string {
	own := uncomments_first_linebreak(block.text)
	if own != '' {
		return own
	}
	if block.line_end < source.len {
		len := un_line_break_len(source, block.line_end)
		if len > 0 {
			return source[block.line_end..block.line_end + len]
		}
	}
	r, len := uncomments_char_before(source, block.line_start)
	if len == 0 || !uncomments_is_line_ending(r) {
		return '\n'
	}
	start := if r == `\n` && block.line_start >= 2 && source[block.line_start - 2] == `\r` {
		block.line_start - 2
	} else {
		block.line_start - len
	}
	return source[start..block.line_start]
}

// uncomments_finding is a report on a comment (`node: comment`).
fn (c &Checker) uncomments_finding(comment SourceToken, message_id string, data map[string]string) Finding {
	return Finding{
		stmt:       c.position_range(comment.start, comment.end)
		message_id: message_id
		data:       data
	}
}

// UncommentsInput is a text ready for many regular expressions, with or without the `u` and `v` flags.
struct UncommentsInput {
	units  []u32 // UTF-16 units
	points []u32 // code points
	starts []int // where each code point starts in units; empty when units and points are the same
}

fn uncomments_input(units []u32) UncommentsInput {
	if !units.any(it >= 0xd800 && it < 0xdc00) {
		return UncommentsInput{
			units:  units
			points: units
		}
	}
	mut points := []u32{cap: units.len}
	mut starts := []int{cap: units.len + 1}
	mut i := 0
	for i < units.len {
		starts << i
		if units[i] >= 0xd800 && units[i] < 0xdc00 && i + 1 < units.len && units[i + 1] >= 0xdc00
			&& units[i + 1] < 0xe000 {
			points << u32(0x10000 + ((units[i] - 0xd800) << 10) + (units[i + 1] - 0xdc00))
			i += 2
			continue
		}
		points << units[i]
		i++
	}
	starts << units.len
	return UncommentsInput{
		units:  units
		points: points
		starts: starts
	}
}

// exec is `regexp.exec(text)` from the unit `from`: whether it matches, and the units where the match
// starts and ends.
fn (input &UncommentsInput) exec(regex &jsregexp.JsRegex, from int) !(bool, int, int) {
	if !regex.unicode {
		return regex.exec_points(input.units, from)
	}
	if input.starts.len == 0 {
		return regex.exec_points(input.points, from)
	}
	mut first := 0
	for first < input.starts.len && input.starts[first] < from {
		first++
	}
	if first == input.starts.len {
		return false, 0, 0
	}
	found, start, end := regex.exec_points(input.points, first)!
	if !found {
		return false, 0, 0
	}
	return true, input.starts[start], input.starts[end]
}
