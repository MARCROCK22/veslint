module rules

import estree
import time
import x.json2

// Port of the `@stylistic/max-len` rule of @stylistic/eslint-plugin 6.1.1, with its options (the
// length and the tab width as numbers or as `code` and `tabWidth`, and `comments`, `ignorePattern`,
// `ignoreComments`, `ignoreTrailingComments`, `ignoreUrls`, `ignoreStrings`,
// `ignoreTemplateLiterals` and `ignoreRegExpLiterals`).

const smxl_messages = {
	'max':        'This line has a length of {{lineLength}}. Maximum allowed is {{maxLength}}.'
	'maxComment': 'This line has a comment length of {{lineLength}}. Maximum allowed is {{maxCommentLength}}.'
}

struct SmxlOptions {
	max             int
	tab_width       int
	comments        int // 0 without the option
	ignore_pattern  SlayPattern
	ignore_comments bool
	ignore_trailing bool
	ignore_urls     bool
	ignore_strings  bool
	ignore_template bool
	ignore_regexps  bool
}

fn smxl_options(given []json2.Any) !SmxlOptions {
	// The object is the last option; the length and the tab width may be the first two as numbers.
	options := if given.len > 0 { given } else { decoded_default_options(stylistic_max_len) }
	object := sty_option_object(options, options.len - 1)
	mut max := 80
	mut tab_width := 4
	if value := object['code'] {
		max = slay_number(value) or { max }
	}
	if value := object['tabWidth'] {
		tab_width = slay_number(value) or { tab_width }
	}
	max = slay_number(options[0]) or { max }
	if options.len > 1 {
		tab_width = slay_number(options[1]) or { tab_width }
	}
	ignore_comments := sty_option_bool(object, 'ignoreComments') or { false }
	return SmxlOptions{
		max:             max
		tab_width:       tab_width
		comments:        if value := object['comments'] { slay_number(value) or { 0 } } else { 0 }
		ignore_pattern:  slay_pattern(object, 'ignorePattern')!
		ignore_comments: ignore_comments
		ignore_trailing: ignore_comments
			|| (sty_option_bool(object, 'ignoreTrailingComments') or { false })
		ignore_urls:     sty_option_bool(object, 'ignoreUrls') or { false }
		ignore_strings:  sty_option_bool(object, 'ignoreStrings') or { false }
		ignore_template: sty_option_bool(object, 'ignoreTemplateLiterals') or { false }
		ignore_regexps:  sty_option_bool(object, 'ignoreRegExpLiterals') or { false }
	}
}

// SmxlComment is the range of a comment, or of the JSX container that only holds comments.
struct SmxlComment {
	start int
	end   int
}

struct SmxlCtx {
	c       &Checker
	t       &estree.EsTree
	tokens  &SourceTokens
	options SmxlOptions
	src     string
	lines   []SlayLine
	// shifted: the lines of a .vue file are not those the locations of its comments count
	// (VueView.shifted).
	shifted bool
}

fn (mut c Checker) lint_stylistic_max_len(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	o := smxl_options(c.rule_options(stylistic_max_len))!
	t, tokens := c.file_view(c.es_tree(root, abs_path) or { return findings })
	stats.checked++
	src := c.file_text()
	x := SmxlCtx{
		c:       c
		t:       t
		tokens:  tokens
		options: o
		src:     src
		lines:   slay_lines(src)
		shifted: c.vue.shifted
	}
	comments := if o.comments > 0 || o.ignore_trailing { x.comments() } else { []SmxlComment{} }
	mut index := 0
	for i, line in x.lines {
		// A line has no more characters than bytes.
		bytes := line.end - line.start
		if bytes <= o.max && (o.comments == 0 || bytes <= o.comments)
			&& !src_view(src, line.start, line.end).contains('\t') {
			continue
		}
		number := i + 1
		mut end := line.end
		mut is_comment := false
		// The last comment that starts on this line or before it.
		for index + 1 < comments.len && slay_line(t, comments[index + 1].start) <= number {
			index++
		}
		if index < comments.len {
			if x.is_full_line(line, number, comments[index]) {
				if o.ignore_comments {
					continue
				}
				is_comment = true
			} else if o.ignore_trailing && x.is_trailing(line, end, number, comments[index]) {
				end = x.strip(line, end, comments[index])
				// Several trailing comments on the line.
				for k := index - 1; k >= 0 && x.is_trailing(line, end, number, comments[k]); k-- {
					end = x.strip(line, end, comments[k])
				}
			}
		}
		text := src[line.start..end]
		if o.ignore_pattern.test(text)! || (o.ignore_urls && smxl_has_url(text))
			|| ((o.ignore_strings || o.ignore_template || o.ignore_regexps)
				&& x.has_ignored_literal(i)) {
			continue
		}
		length := vmaxlen_length(text, o.tab_width)
		by_comment := is_comment && o.comments > 0
		limit := if by_comment { o.comments } else { o.max }
		if length > limit {
			mut data := {
				'lineLength': length.str()
			}
			data[if by_comment { 'maxCommentLength' } else { 'maxLength' }] = limit.str()
			findings << Finding{
				stmt:       c.position_range(line.start, end)
				message_id: if by_comment { 'maxComment' } else { 'max' }
				data:       data
				text_loc:   true
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// comments ports getAllComments.
fn (x &SmxlCtx) comments() []SmxlComment {
	t := x.t
	mut out := []SmxlComment{}
	for comment in x.tokens.comments {
		if before := x.tokens.before(comment.start, false) {
			if x.c.token_is(before, '{') {
				node := sty_node_by_range_index(t, comment.start)
				if node >= 0 && t.typ(node) == .jsx_empty_expression {
					parent := t.nodes[node].parent
					if parent >= 0 && t.typ(parent) == .jsx_expression_container
						&& slay_is_single_line(t, parent) {
						container := SmxlComment{
							start: t.nodes[parent].start
							end:   t.nodes[parent].end
						}
						if out.len == 0 || out.last().start != container.start {
							out << container
						}
						continue
					}
				}
			}
		}
		out << SmxlComment{
			start: comment.start
			end:   comment.end
		}
	}
	return out
}

// starts_at is where `comment.loc.start.column` is in the text of a line cut at `end`.
fn (x &SmxlCtx) starts_at(line SlayLine, end int, comment SmxlComment) int {
	if !x.shifted {
		return comment.start
	}
	_, column := x.t.line_column(comment.start)
	mut left := column
	mut at := line.start
	for at < end && left > 0 {
		size := utf8_char_len(x.src[at])
		left -= if size == 4 { 2 } else { 1 }
		at += size
	}
	return at
}

// ends_at tells whether `comment.loc.end.column` is the length of a line cut at `end`.
fn (x &SmxlCtx) ends_at(line SlayLine, end int, comment SmxlComment) bool {
	if !x.shifted {
		return comment.end == end
	}
	_, column := x.t.line_column(comment.end)
	return column == utf16_length_of(x.src[line.start..end])
}

// is_trailing ports isTrailingComment for the line cut at `end`.
fn (x &SmxlCtx) is_trailing(line SlayLine, end int, number int, comment SmxlComment) bool {
	return slay_line(x.t, comment.start) == number
		&& (slay_line(x.t, comment.end) > number || x.ends_at(line, end, comment))
}

// is_full_line ports isFullLineComment.
fn (x &SmxlCtx) is_full_line(line SlayLine, number int, comment SmxlComment) bool {
	start_line := slay_line(x.t, comment.start)
	if start_line > number || (start_line == number
		&& !slay_is_white_spaces(x.src[line.start..x.starts_at(line, line.end, comment)])) {
		return false
	}
	end_line := slay_line(x.t, comment.end)
	return end_line > number || (end_line == number && x.ends_at(line, line.end, comment))
}

// strip ports stripTrailingComment: where the line ends without the comment and the white space
// before it.
fn (x &SmxlCtx) strip(line SlayLine, end int, comment SmxlComment) int {
	at := x.starts_at(line, end, comment)
	return line.start + vu4_trim_end_offset(x.src[line.start..at], at - line.start)
}

// smxl_has_url is `/[a-zA-Z0-9+.-]:\/\/[^?#]/u`.
fn smxl_has_url(text string) bool {
	mut from := 1
	for {
		at := text.index_after('://', from) or { return false }
		if at + 3 >= text.len {
			return false
		}
		before := text[at - 1]
		if (before.is_alnum() || before in [`+`, `.`, `-`]) && text[at + 3] !in [`?`, `#`] {
			return true
		}
		from = at + 1
	}
	return false
}

// has_ignored_literal ports hasIgnoredLiteral: a literal the options ignore is on the line, or on
// part of it.
fn (x &SmxlCtx) has_ignored_literal(i int) bool {
	tokens := x.tokens.tokens
	start := x.lines[i].start
	next := if i + 1 < x.lines.len { x.lines[i + 1].start } else { x.src.len + 1 }
	mut index := source_tokens_index(tokens, start)
	// The previous token may span this line.
	if index > 0 && tokens[index - 1].end >= start {
		index--
	}
	for index < tokens.len && tokens[index].start < next {
		token := tokens[index]
		match token.kind {
			.string_ {
				if x.options.ignore_strings {
					return true
				}
			}
			.jsx_text {
				// The value of an attribute.
				if x.options.ignore_strings {
					node := sty_node_by_range_index(x.t, token.start - 1)
					if node >= 0 && x.t.typ(node) == .jsx_attribute {
						return true
					}
				}
			}
			.template {
				if x.options.ignore_template {
					return true
				}
			}
			.regular_expression {
				if x.options.ignore_regexps {
					return true
				}
			}
			else {}
		}
		index++
	}
	return false
}
