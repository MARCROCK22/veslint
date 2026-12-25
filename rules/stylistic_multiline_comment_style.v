module rules

import estree
import time
import x.json2

// Port of the `@stylistic/multiline-comment-style` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`"starred-block"`, the default, `"bare-block"`, or `"separate-lines"` with `checkJSDoc`
// and `checkExclamation`) and its fixes.

const smcs_messages = {
	'expectedBlock':     'Expected a block comment instead of consecutive line comments.'
	'expectedBareBlock': 'Expected a block comment without padding stars.'
	'startNewline':      "Expected a linebreak after '/*'."
	'endNewline':        "Expected a linebreak before '*/'."
	'missingStar':       "Expected a '*' at the start of this line."
	'alignment':         'Expected this line to be aligned with the start of the comment.'
	'expectedLines':     'Expected multiple line comments instead of a block comment.'
}

struct SmcsOptions {
	style             string
	check_jsdoc       bool
	check_exclamation bool
}

fn smcs_options(given []json2.Any) !SmcsOptions {
	options := sty_options(given, decoded_default_options(stylistic_multiline_comment_style))
	object := sty_option_object(options, 1)
	return SmcsOptions{
		style:             sty_option_string(options, 0, 'starred-block')
		check_jsdoc:       sty_option_bool(object, 'checkJSDoc') or { false }
		check_exclamation: sty_option_bool(object, 'checkExclamation') or { false }
	}
}

struct SmcsCtx {
	c       &Checker
	t       &estree.EsTree
	tokens  &SourceTokens
	options SmcsOptions
	src     string
	lines   []SlayLine
mut:
	findings []Finding
}

fn (mut c Checker) lint_stylistic_multiline_comment_style(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	options := smcs_options(c.rule_options(stylistic_multiline_comment_style))!
	t, tokens := c.file_view(c.es_tree(root, abs_path) or { return []Finding{} })
	if tokens.comments.len == 0 {
		return []Finding{}
	}
	src := c.file_text()
	mut x := SmcsCtx{
		c:       c
		t:       t
		tokens:  tokens
		options: options
		src:     src
		lines:   slay_lines(src)
	}
	for group in x.groups() {
		if group.len == 1 && x.start_line(group[0]) == x.end_line(group[0]) {
			continue
		}
		stats.checked++
		match options.style {
			'separate-lines' { x.check_separate_lines(group) }
			'bare-block' { x.check_bare_block(group) }
			else { x.check_starred_block(group) }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return x.findings
}

fn (x &SmcsCtx) start_line(comment SourceToken) int {
	return slay_line(x.t, comment.start)
}

fn (x &SmcsCtx) end_line(comment SourceToken) int {
	return slay_line(x.t, comment.end)
}

// groups are the comments on lines of their own, the line comments of consecutive lines together.
fn (x &SmcsCtx) groups() [][]SourceToken {
	mut groups := [][]SourceToken{}
	mut previous := ?SourceToken(none)
	for comment in x.tokens.comments {
		if comment.kind == .shebang_comment
			|| slay_is_directive_comment(x.c.slay_token_value(comment)) {
			continue
		}
		before := x.tokens.before(comment.start, true)
		mut follows := false
		if token := before {
			if x.end_line(token) >= x.start_line(comment) {
				continue
			}
			if standalone := previous {
				follows = comment.kind == .line_comment && standalone.kind == .line_comment
					&& token.start == standalone.start
					&& x.end_line(token) == x.start_line(comment) - 1
			}
		}
		if follows {
			groups[groups.len - 1] << comment
		} else {
			groups << [comment]
		}
		previous = comment
	}
	return groups
}

// smcs_is_starred_line ports isStarredCommentLine: `/^\s*\*/u`.
fn smcs_is_starred_line(line string) bool {
	return line[slay_space_prefix(line)..].starts_with('*')
}

// smcs_is_starred_block ports isStarredBlockComment on the lines of a block comment.
fn smcs_is_starred_block(lines []string) bool {
	for i, line in lines {
		if i == 0 || i == lines.len - 1 {
			// The first and last lines can only contain whitespace.
			if !slay_is_white_spaces(line) {
				return false
			}
		} else if !smcs_is_starred_line(line) {
			return false
		}
	}
	return true
}

// smcs_is_jsdoc ports isJSDocComment on the lines of a block comment.
fn smcs_is_jsdoc(lines []string) bool {
	return lines[0].starts_with('*') && slay_is_white_spaces(lines[0][1..])
		&& slay_is_white_spaces(lines.last())
}

// smcs_is_exclamation ports isExclamationComment on the lines of a block comment.
fn smcs_is_exclamation(lines []string) bool {
	if !lines[0].starts_with('!') || !slay_is_white_spaces(lines[0][1..])
		|| !slay_is_white_spaces(lines.last()) {
		return false
	}
	for i in 1 .. lines.len - 1 {
		// `/^\s* /u`
		if !lines[i][..slay_space_prefix(lines[i])].contains(' ') {
			return false
		}
	}
	return true
}

// block_lines is `comment.value.split(LINEBREAK_MATCHER)`.
fn (x &SmcsCtx) block_lines(comment SourceToken) []string {
	return slay_split_lines(x.c.slay_token_value(comment))
}

// initial_offset ports getInitialOffset: the text from the start of the line of the comment, which in a
// .vue file only a line feed ends (`loc` of vue-eslint-parser).
fn (x &SmcsCtx) initial_offset(comment SourceToken) string {
	if x.c.is_vue() {
		before := x.src[..comment.start]
		return before[(before.last_index('\n') or { -1 }) + 1..]
	}
	return x.src[x.lines[x.start_line(comment) - 1].start..comment.start]
}

// comment_lines ports getCommentLines.
fn (x &SmcsCtx) comment_lines(group []SourceToken) []string {
	if group[0].kind != .block_comment {
		// processSeparateLineComments
		values := group.map(x.c.slay_token_value(it))
		if values.all(slay_is_white_spaces(it) || it.starts_with(' ')) {
			return values.map(it.trim_string_left(' '))
		}
		return values
	}
	lines := x.block_lines(group[0])
	if smcs_is_starred_block(lines) {
		// processStarredBlockComment: the lines without their `*`, and the space after it if they
		// all have one.
		mut out := []string{}
		for i in 1 .. lines.len - 1 {
			out << lines[i][slay_space_prefix(lines[i]) + 1..]
		}
		if out.all(slay_is_white_spaces(it) || it.starts_with(' ')) {
			return out.map(it.trim_string_left(' '))
		}
		return out
	}
	return smcs_bare_block_lines(lines, x.initial_offset(group[0]).runes().len + 3)
}

// smcs_bare_block_lines ports processBareBlockComment; `leading` is the length of the white space
// the lines are expected to have.
fn smcs_bare_block_lines(lines []string, leading int) []string {
	mut offsets := [][]rune{}
	mut contents := []string{}
	// The indentation of the least indented line is the base of all of them, but for the first
	// one, which is on the line of the opening delimiter.
	mut offset := 0
	for i, given in lines {
		line := if slay_is_white_spaces(given) { '' } else { given }
		// `/^(\s*\*?\s*)(.*)/u`
		mut length := slay_space_prefix(line)
		if line[length..].starts_with('*') {
			length++
			length += slay_space_prefix(line[length..])
		}
		line_offset := line[..length].runes()
		offsets << line_offset
		contents << line[length..]
		if line == '' || i == 0 {
			continue
		}
		if leading - line_offset.len > offset {
			offset = leading - line_offset.len
		}
	}
	mut out := []string{}
	for i, line_offset in offsets {
		mut text := contents[i]
		if line_offset.len > leading {
			kept := offset + line_offset.len - leading
			from := if kept < line_offset.len { line_offset.len - kept } else { 0 }
			text = line_offset[from..].string() + text
		}
		// The space before a closing `*/` that follows text is padding.
		if i == offsets.len - 1 && !slay_is_white_spaces(text) {
			text = text[..vu4_trim_end_offset(text, text.len)]
		}
		out << text
	}
	return out
}

// smcs_padded is the line after a space, '' for a blank one.
fn smcs_padded(line string) string {
	return if slay_is_white_spaces(line) { '' } else { ' ' + line }
}

// to_starred_block ports convertToStarredBlock.
fn (x &SmcsCtx) to_starred_block(first SourceToken, lines []string) string {
	offset := x.initial_offset(first)
	body := lines.map(offset + ' *' + smcs_padded(it)).join('\n')
	return '/*\n${body}\n${offset} */'
}

// to_separate_lines ports convertToSeparateLines.
fn (x &SmcsCtx) to_separate_lines(first SourceToken, lines []string) string {
	return lines.map('//' + smcs_padded(it)).join('\n' + x.initial_offset(first))
}

// to_block ports convertToBlock.
fn (x &SmcsCtx) to_block(first SourceToken, lines []string) string {
	continuation := x.initial_offset(first) + '   '
	mut body := []string{}
	for i, line in lines {
		// A blank line has no padding, but the last one, which the closing `*/` follows.
		body << if i == 0 {
			smcs_padded(line)
		} else if !slay_is_white_spaces(line) {
			continuation + line
		} else if i == lines.len - 1 {
			continuation
		} else {
			''
		}
	}
	return '/*' + body.join('\n') + ' */'
}

// check_starred_block ports commentGroupCheckers['starred-block'].
fn (mut x SmcsCtx) check_starred_block(group []SourceToken) {
	first := group[0]
	comment_lines := x.comment_lines(group)
	if comment_lines.any(it.contains('*/')) {
		return
	}
	if group.len > 1 {
		mut fix := ?Fix(none)
		if !comment_lines.any(it.starts_with('/')) {
			fix = fix_replace_range(first.start, group.last().end, x.to_starred_block(first,
				comment_lines))
		}
		x.findings << x.c.slay_finding(first.start, group.last().end, 'expectedBlock', fix)
		return
	}
	value := x.c.slay_token_value(first)
	lines := x.block_lines(first)
	prefix := x.initial_offset(first) + ' *'
	marked := value.starts_with('*') || value.starts_with('!')
	first_rest := if marked { lines[0][1..] } else { lines[0] }
	if !slay_is_white_spaces(first_rest) {
		at := first.start + if marked { 3 } else { 2 }
		padding := if slay_space_prefix(first_rest) == 0 { ' ' } else { '' }
		x.findings << x.c.slay_finding(first.start, first.start + 2, 'startNewline', fix_insert_at(at,
			'\n${prefix}${padding}'))
	}
	if !slay_is_white_spaces(lines.last()) {
		// The space between the last text and `*/` is padding.
		padding_start := vu4_trim_end_offset(x.src, first.end - 2)
		x.findings << x.c.slay_finding(first.end - 2, first.end, 'endNewline', fix_replace_range(padding_start,
			first.end, '\n${prefix}/'))
	}
	for number in x.start_line(first) + 1 .. x.end_line(first) + 1 {
		line := x.lines[number - 1]
		text := x.src[line.start..line.end]
		if text.starts_with(prefix) {
			continue
		}
		space := slay_space_prefix(text)
		mut message_id := 'missingStar'
		mut fix := Fix{}
		if smcs_is_starred_line(text) {
			message_id = 'alignment'
			fix = fix_replace_range(line.start, line.start + space + 1, prefix)
		} else {
			fix = fix_replace_range(line.start, line.start + space, if space == text.len {
				prefix
			} else {
				prefix + x.missing_star_offset(first, lines, text[..space])
			})
		}
		x.findings << Finding{
			stmt:       x.c.position_range(line.start, line.end)
			message_id: message_id
			text_loc:   true
			has_fix:    true
			fix:        fix
		}
	}
}

// missing_star_offset is what follows the `*` the fix adds to a line with text: the white space that
// aligns it with the first line of the comment that has text.
fn (x &SmcsCtx) missing_star_offset(first SourceToken, lines []string, space string) string {
	for i, line in lines {
		if slay_is_white_spaces(line) {
			continue
		}
		place := x.lines[x.start_line(first) - 1 + i]
		aligned := x.src[place.start..place.end]
		// `/^(\s*(?:\/?\*)?(\s*))/u`
		mut length := slay_space_prefix(aligned)
		mut initial := ''
		mut starred := false
		for mark in ['/*', '*'] {
			if aligned[length..].starts_with(mark) {
				length += mark.len
				after := slay_space_prefix(aligned[length..])
				initial = aligned[length..length + after]
				length += after
				starred = after > 0
				break
			}
		}
		runes := space.runes()
		used := aligned[..length].runes().len
		rest := if used < runes.len { runes[used..].string() } else { '' }
		// `/^\s*\/?\*\s/u`
		return if starred { rest + initial } else { ' ' + rest + initial }
	}
	return 'undefined'
}

// check_separate_lines ports commentGroupCheckers['separate-lines'].
fn (mut x SmcsCtx) check_separate_lines(group []SourceToken) {
	first := group[0]
	if first.kind != .block_comment {
		return
	}
	lines := x.block_lines(first)
	is_jsdoc := smcs_is_jsdoc(lines)
	is_exclamation := smcs_is_exclamation(lines)
	if (is_jsdoc && !x.options.check_jsdoc) || (is_exclamation && !x.options.check_exclamation) {
		return
	}
	mut comment_lines := x.comment_lines(group)
	if is_jsdoc || is_exclamation {
		comment_lines = comment_lines[1..comment_lines.len - 1].clone()
	}
	if after := x.tokens.after(first.end, true) {
		if sty_same_line(x.t, first, after) {
			return
		}
	}
	x.findings << x.c.slay_finding(first.start, first.start + 2, 'expectedLines', fix_replace_range(first.start,
		first.end, x.to_separate_lines(first, comment_lines)))
}

// check_bare_block ports commentGroupCheckers['bare-block'].
fn (mut x SmcsCtx) check_bare_block(group []SourceToken) {
	first := group[0]
	if first.kind == .block_comment {
		lines := x.block_lines(first)
		// Prohibits block comments from having a * at the beginning of each line.
		if !smcs_is_jsdoc(lines) && !smcs_is_exclamation(lines) && smcs_is_starred_block(lines) {
			x.findings << x.c.slay_finding(first.start, first.start + 2, 'expectedBareBlock',
				fix_replace_range(first.start, first.end, x.to_block(first, x.comment_lines(group))))
		}
		return
	}
	// Disallows consecutive line comments in favor of using a block comment.
	comment_lines := x.comment_lines(group)
	if comment_lines.len > 1 && !comment_lines.any(it.contains('*/')) {
		x.findings << x.c.slay_finding(first.start, group.last().end, 'expectedBlock', fix_replace_range(first.start,
			group.last().end, x.to_block(first, comment_lines)))
	}
}
