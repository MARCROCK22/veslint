module rules

import json2
import offsets
import time
import treesitter { children, node_end, node_kind, node_start }

// Port of the `no-irregular-whitespace` rule of ESLint 10.17.0, with its options.

const niw_messages = {
	'noIrregularWhitespace': 'Irregular whitespace not allowed.'
}

// The irregular whitespace (IRREGULAR_WHITESPACE) and line terminators of the rule.
const niw_spaces = [rune(`\f`), `\v`, `\u0085`, `﻿`, ` `, ` `, `᠎`, ` `, ` `, ` `,
	` `, ` `, ` `, ` `, ` `, ` `, ` `, ` `, `​`, ` `, ` `, `　`]
const niw_terminators = [rune(` `), ` `]

struct NiwOptions {
	skip_comments  bool
	skip_jsx_text  bool
	skip_regexps   bool
	skip_strings   bool
	skip_templates bool
}

// niw_options reads skipComments, skipJSXText, skipRegExps, skipStrings and skipTemplates.
fn niw_options(options []json2.Any) !NiwOptions {
	o := option_object(no_irregular_whitespace, options, ['skipComments', 'skipJSXText', 'skipRegExps',
		'skipStrings', 'skipTemplates'])!
	return NiwOptions{
		skip_comments:  o.bool_value('skipComments')!
		skip_jsx_text:  o.bool_value('skipJSXText')!
		skip_regexps:   o.bool_value('skipRegExps')!
		skip_strings:   o.bool_value('skipStrings')!
		skip_templates: o.bool_value('skipTemplates')!
	}
}

// niw_has_irregular tells whether the text has irregular whitespace or line terminators. They are
// \f, \v and non-ASCII characters: only the runs of non-ASCII bytes are decoded (an ASCII byte
// never continues a UTF-8 sequence, so each run decodes as in the whole text).
fn niw_has_irregular(text string) bool {
	mut i := 0
	for i < text.len {
		b := text[i]
		if b < 0x80 {
			if b == 0x0b || b == 0x0c {
				return true
			}
			i++
			continue
		}
		mut j := i + 1
		for j < text.len && text[j] >= 0x80 {
			j++
		}
		for r in src_view(text, i, j).runes() {
			if r in niw_spaces || r in niw_terminators {
				return true
			}
		}
		i = j
	}
	return false
}

fn (mut c Checker) lint_no_irregular_whitespace(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := niw_options(c.rule_options(no_irregular_whitespace))!
	mut findings := []Finding{}
	stats.checked++
	src := c.file_text()
	if !niw_has_irregular(src) {
		stats.eval_ms += ms(sw.elapsed())
		return findings
	}
	// The runs of irregular whitespace, then the irregular line terminators, as [start, end) byte
	// ranges (ESLint's `loc` of each: the run, or the terminator to the start of the next line).
	mut errors := [][]int{}
	mut i := 0
	mut in_run := false
	for i < src.len {
		r, size := niw_rune_at(src, i)
		if r in niw_spaces {
			if !in_run {
				errors << [i, i + size]
				in_run = true
			} else {
				errors[errors.len - 1][1] = i + size
			}
		} else {
			in_run = false
		}
		i += size
	}
	i = 0
	for i < src.len {
		r, size := niw_rune_at(src, i)
		if r in niw_terminators {
			errors << [i, i + size]
		}
		i += size
	}
	// The ranges where irregular whitespace is allowed.
	mut allowed := [][]int{}
	mut kinds := ['string', 'regex']
	if o.skip_templates {
		kinds << 'template_string'
	}
	if o.skip_jsx_text {
		kinds << 'jsx_text'
	}
	for node in c.nodes_of_kinds(root, kinds, []) {
		match node_kind(node) {
			'string' {
				if o.skip_strings && niw_has_irregular(c.text(node)) {
					allowed << [node_start(node), node_end(node)]
				}
			}
			'regex' {
				if o.skip_regexps && niw_has_irregular(c.text(node)) {
					allowed << [node_start(node), node_end(node)]
				}
			}
			'template_string' {
				// Each TemplateElement, with its delimiters.
				mut from := node_start(node)
				for child in children(node) {
					if node_kind(child) == 'template_substitution' {
						to := node_start(child) + 2
						if niw_has_irregular(c.src[from..to]) {
							allowed << [from, to]
						}
						from = node_end(child) - 1
					}
				}
				to := node_end(node)
				if niw_has_irregular(c.src[from..to]) {
					allowed << [from, to]
				}
			}
			else {
				if niw_has_irregular(c.text(node)) {
					allowed << [node_start(node), node_end(node)]
				}
			}
		}
	}
	for mut range in allowed {
		range[0] = c.file_offset(range[0], false)
		range[1] = c.file_offset(range[1], true)
	}
	if o.skip_comments {
		for comment in c.file_comments(root) {
			text := c.src[comment.start..comment.end]
			value := if text.starts_with('//') { text[2..] } else { text[2..text.len - 2] }
			if niw_has_irregular(value) {
				allowed << [comment.start, comment.end]
			}
		}
	}
	by_loc := c.is_vue() && (src.contains('\u2028') || src.contains('\u2029'))
	lines := if by_loc { offsets.line_starts(src) } else { offsets.LineStarts{} }
	for error in errors {
		offset := error[0]
		if by_loc {
			place := NiwPlace{lines.line_index(offset), utf16_column(src, offset)}
			if allowed.any(niw_vue_place(src, it[0]).is_until(place)
				&& !niw_vue_place(src, it[1]).is_until(place)) {
				continue
			}
		} else if allowed.any(offset >= it[0] && offset < it[1]) {
			continue
		}
		findings << Finding{
			stmt:       c.position_range(offset, error[1])
			message_id: 'noIrregularWhitespace'
			text_loc:   true
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// NiwPlace is a place of the file by its line and its column (`loc`), both from 0.
struct NiwPlace {
	line   int
	column int
}

// is_until: the place is at or before the other.
fn (p NiwPlace) is_until(other NiwPlace) bool {
	return p.line < other.line || (p.line == other.line && p.column <= other.column)
}

// niw_vue_place is the `loc` of the nodes of a .vue file at a byte offset. The rule compares places by
// `loc`, and vue-eslint-parser's lines only end at a line feed, where the lines of ESLint, which the
// irregular whitespace is found in, also end at a U+2028 or a U+2029: after one of them the places of the
// two are not the same.
fn niw_vue_place(src string, offset int) NiwPlace {
	before := src[..offset]
	line_start := (before.last_index('\n') or { -1 }) + 1
	mut column := 0
	for b in before[line_start..].bytes() {
		if b & 0xC0 != 0x80 {
			column += if b >= 0xF0 { 2 } else { 1 }
		}
	}
	return NiwPlace{before.count('\n'), column}
}

// niw_rune_at is the character that starts at a byte offset, and its size.
fn niw_rune_at(s string, i int) (rune, int) {
	b := s[i]
	size := if b < 0x80 {
		1
	} else if b >= 0xf0 {
		4
	} else if b >= 0xe0 {
		3
	} else if b >= 0xc0 {
		2
	} else {
		1
	}
	end := if i + size > s.len { s.len } else { i + size }
	runes := s[i..end].runes()
	return if runes.len > 0 { runes[0] } else { rune(b) }, end - i
}
