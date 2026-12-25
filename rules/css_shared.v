module rules

import css { Place }

// The rules of other plugins that ESLint runs on a .css file too: the ones of eslint-plugin-unicorn
// for CSS, and the ones of ESLint, @stylistic, eslint-comments and import-x that report something there. Two
// of unicorn's are for CSS alone; the others share here what they do with their port for TypeScript.

// uncss_only_rules are the rules of other plugins that veslint has for .css files alone.
const uncss_only_rules = [unicorn_indent, unicorn_no_loss_of_precision]

// uncss_other_rules are the ones that are not of eslint-plugin-unicorn. Any other rule veslint has does
// nothing on a .css file: ESLint says nothing with it, or stops.
const uncss_other_rules = [stylistic_eol_last, stylistic_linebreak_style, stylistic_no_trailing_spaces,
	eslint_comments_disable_enable_pair, eslint_comments_no_aggregating_enable,
	eslint_comments_no_duplicate_disable, eslint_comments_no_restricted_disable,
	eslint_comments_no_unlimited_disable, eslint_comments_no_unused_disable,
	eslint_comments_no_unused_enable, eslint_comments_no_use, eslint_comments_require_description,
	no_restricted_syntax, import_x_no_extraneous_dependencies]

const uncss_directive_labels = ['eslint-disable', 'eslint-enable', 'eslint-disable-line',
	'eslint-disable-next-line']

// uncss_is_only_rule: the rule is for .css files alone.
pub fn uncss_is_only_rule(name string) bool {
	return is_css_rule(name) || name in uncss_only_rules
}

// uncss_is_rule: veslint runs the rule on .css files.
pub fn uncss_is_rule(name string) bool {
	return is_css_rule(name) || name in unicorn_css_rules || name in uncss_other_rules
}

// uncss_lint_rule runs a rule that is not of @eslint/css.
fn (mut f CssFile) uncss_lint_rule() ! {
	match f.rule {
		stylistic_eol_last { f.uncss_eol_last()! }
		stylistic_linebreak_style { f.uncss_linebreak_style()! }
		stylistic_no_trailing_spaces { f.uncss_no_trailing_spaces()! }
		eslint_comments_disable_enable_pair { f.uncss_disable_enable_pair()! }
		eslint_comments_no_aggregating_enable { f.uncss_no_aggregating_enable() }
		eslint_comments_no_duplicate_disable { f.uncss_no_duplicate_disable() }
		eslint_comments_no_restricted_disable { f.uncss_no_restricted_disable()! }
		eslint_comments_no_unlimited_disable { f.uncss_no_unlimited_disable() }
		eslint_comments_no_unused_disable { f.uncss_created() }
		eslint_comments_no_unused_enable { f.uncss_no_unused_enable() }
		eslint_comments_no_use { f.uncss_no_use()! }
		eslint_comments_require_description { f.uncss_require_description()! }
		unicorn_comment_content { f.uncss_comment_content()! }
		unicorn_expiring_todo_comments { f.uncss_expiring_todo_comments()! }
		unicorn_no_adjacent_block_comments { f.uncss_no_adjacent_block_comments()! }
		unicorn_no_asterisk_prefix_in_documentation_comments { f.uncss_no_asterisk_prefix() }
		unicorn_no_manually_wrapped_comments { f.uncss_no_manually_wrapped_comments()! }
		unicorn_no_zero_fractions { f.uncss_no_zero_fractions() }
		unicorn_number_literal_case { f.uncss_number_literal_case()! }
		unicorn_no_transition_all { f.uncss_no_transition_all() }
		unicorn_no_shorthand_property_overrides { f.uncss_no_shorthand_property_overrides() }
		unicorn_no_conflicting_constraints { f.uncss_no_conflicting_constraints()! }
		unicorn_text_encoding_identifier_case { f.uncss_text_encoding_identifier_case()! }
		unicorn_id_match { f.uncss_id_match()! }
		unicorn_consistent_compound_words { f.uncss_consistent_compound_words()! }
		unicorn_name_replacements { f.uncss_name_replacements()! }
		unicorn_filename_case { f.uncss_filename_case()! }
		unicorn_prefer_https { f.uncss_prefer_https()! }
		unicorn_prefer_literal_ascii { f.uncss_prefer_literal_ascii() }
		unicorn_prefer_named_character_references { f.uncss_prefer_named_character_references()! }
		unicorn_string_content { f.uncss_string_content()! }
		unicorn_relative_url_style { f.uncss_relative_url_style()! }
		unicorn_no_missing_local_resource { f.uncss_no_missing_local_resource()! }
		no_restricted_syntax { f.uncss_no_restricted_syntax()! }
		import_x_no_extraneous_dependencies { f.uncss_no_extraneous_dependencies()! }
		unicorn_empty_brace_spaces { f.uncss_empty_brace_spaces() }
		unicorn_escape_case { f.uncss_escape_case()! }
		unicorn_no_abusive_eslint_disable { f.uncss_no_abusive_eslint_disable() }
		unicorn_no_empty_file { f.uncss_no_empty_file()! }
		unicorn_no_leading_empty_lines { f.uncss_no_leading_empty_lines() }
		unicorn_indent { f.uncss_indent()! }
		unicorn_no_loss_of_precision { f.uncss_no_loss_of_precision() }
		unicorn_single_line_block_comment_style { f.uncss_single_line_block_comment_style()! }
		else { return error('unknown rule: ${f.rule}') }
	}
}

// uncss_created puts what the rule reports while ESLint makes it (its `create`) before the traversal.
fn (mut f CssFile) uncss_created() {
	f.at(-1, '')
}

// uncss_on_root puts it where the listener of the root runs (onRoot, or `StyleSheet`).
fn (mut f CssFile) uncss_on_root() {
	f.at(0, '01StyleSheet')
}

// uncss_index_place is `sourceCode.getLocFromIndex(offset)`: at the end of the text it is where the root
// ends, which css-tree puts before the end when it recovers from some errors there (`@media (a`).
fn (f &CssFile) uncss_index_place(offset int) Place {
	return f.locator.place(if offset > 0 && offset == f.src.len { f.root.end } else { offset })
}

// uncss_report_indexes reports a range of the text whose places the rule asks for by their indexes
// (toLocation).
fn (mut f CssFile) uncss_report_indexes(from int, to int, finding Finding) {
	f.report(finding, from, f.uncss_index_place(from), f.uncss_index_place(to))
}

// uncss_add reports what code shared with the other languages found, whose place is a range of the
// text.
fn (mut f CssFile) uncss_add(finding Finding) {
	f.uncss_report_indexes(finding.stmt.start_byte, finding.stmt.end_byte, finding)
}

// uncss_add_comment is uncss_add for a finding that is reported on a comment (`node`), which has its own
// place.
fn (mut f CssFile) uncss_add_comment(finding Finding) {
	f.report_range(finding.stmt.start_byte, finding.stmt.end_byte, finding)
}

// uncss_add_loc reports a finding with the line and the columns of a `loc` that the rule makes itself
// (Finding.line_loc): ESLint adds one to them in a file of JavaScript, and nothing in a .css file, whose
// language counts the columns from 1.
fn (mut f CssFile) uncss_add_loc(finding Finding) {
	f.report(finding, finding.stmt.start_byte, Place{finding.fixed_line, finding.fixed_column - 1},
		Place{finding.fixed_end_line, finding.fixed_end_column - 1})
}

// uncss_tokens are the tokens of the text.
fn (mut f CssFile) uncss_tokens() []css.TextToken {
	if !f.has_tokens {
		f.tokens = css.tokenize(f.src)
		f.has_tokens = true
	}
	return f.tokens
}

// uncss_comments are the comments of the file (sourceCode.comments), which unicorn's rules take for
// block comments (normalizeComment).
fn (mut f CssFile) uncss_comments() []SourceToken {
	if f.comment_tokens.len != f.comments.len {
		f.comment_tokens = f.comments.map(SourceToken{
			start: it.start
			end:   it.end
			kind:  .block_comment
		})
	}
	return f.comment_tokens
}

// uncss_is_directive ports isEslintDisableOrEnableDirective for a comment of the file.
fn (f &CssFile) uncss_is_directive(comment SourceToken) bool {
	return f.directives.any(it.start == comment.start)
}

// uncss_byte_offset is the byte of a text where a UTF-16 unit is; the end of the text past it.
fn uncss_byte_offset(text string, unit int) int {
	mut left := unit
	mut at := 0
	for left > 0 && at < text.len {
		lead := text[at]
		size := if lead < 0x80 {
			1
		} else if lead >= 0xf0 {
			4
		} else if lead >= 0xe0 {
			3
		} else {
			2
		}
		left -= if size == 4 { 2 } else { 1 }
		at += size
	}
	return if at > text.len { text.len } else { at }
}

// uncss_slice_units is `text.slice(from, to)`, with places in UTF-16 units that count from the end when
// they are negative.
fn uncss_slice_units(text string, from int, to int) string {
	length := css_units(text)
	start := if from < 0 { int_max(0, length + from) } else { from }
	end := if to < 0 { int_max(0, length + to) } else { to }
	if start >= end {
		return ''
	}
	return text[uncss_byte_offset(text, start)..uncss_byte_offset(text, end)]
}

// uncss_source_lines are the lines of a text as CSS splits them: at \r\n, \n, \r and \f.
fn uncss_source_lines(text string) []string {
	mut lines := []string{}
	mut start := 0
	mut i := 0
	for i < text.len {
		if text[i] !in [`\n`, `\r`, `\f`] {
			i++
			continue
		}
		lines << text[start..i]
		i += if text[i] == `\r` && i + 1 < text.len && text[i + 1] == `\n` { 2 } else { 1 }
		start = i
	}
	lines << text[start..]
	return lines
}

// uncss_normalized_ident ports normalizeCssIdentifier: a name without escapes, in lower case.
fn uncss_normalized_ident(name string) string {
	return unweb_js_lower(css.decode_ident(name))
}
