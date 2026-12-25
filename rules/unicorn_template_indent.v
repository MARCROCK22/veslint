module rules

import esquery
import estree
import json2
import math
import time

// Port of the `unicorn/template-indent` rule of eslint-plugin-unicorn 81.0.2, with its fix and its
// options (`indent`, `tags`, `functions`, `selectors` and `comments`), and of what it uses of
// strip-indent 4.1.1, indent-string 5.0.0 and detect-indent 7.0.2 (the last one, in unicorn_utils.v).

const unti_messages = {
	'template-indent': 'Templates should be properly indented.'
}

// What stands for an expression between the texts of a template: no template has a U+0000.
const unti_delimiter = '\x00PLACEHOLDER\x00'

struct UntiOptions {
	indent    string // '' when the option is not given
	tags      []string
	functions []string
	selectors []string
	comments  []string // in lower case
}

fn unti_options(options []json2.Any) !UntiOptions {
	o := option_object(unicorn_template_indent, options, ['indent', 'tags', 'functions', 'selectors',
		'comments'])!
	mut indent := ''
	if value := o.values['indent'] {
		if value is string {
			if value == '' || value.trim('\t ') != '' {
				return error('option `indent` of `${unicorn_template_indent}` must be spaces or tabs')
			}
			indent = value
		} else {
			number := json_number(value)
			if json_kind(value) != .number || number < 1 || number != math.floor(number)
				|| number > 0xffff {
				return error('option `indent` of `${unicorn_template_indent}` must be a text or a positive integer')
			}
			indent = ' '.repeat(int(number))
		}
	}
	selectors := o.string_list('selectors')!
	if selectors.any(js_trim(it) == '') {
		return error('option `selectors` of `${unicorn_template_indent}` must not have an empty selector')
	}
	return UntiOptions{
		indent:    indent
		tags:      o.string_list('tags')!
		functions: o.string_list('functions')!
		selectors: selectors
		comments:  o.string_list('comments')!.map(uncomments_lower(it))
	}
}

// unti_check_options is unti_options for check_options.
fn unti_check_options(options []json2.Any) !bool {
	unti_options(options)!
	return true
}

// unti_line_ending_len is the length of a match of /\r\n?|\n/u at `at`, 0 without it.
fn unti_line_ending_len(text string, at int) int {
	if text[at] == `\r` {
		return if at + 1 < text.len && text[at + 1] == `\n` { 2 } else { 1 }
	}
	return if text[at] == `\n` { 1 } else { 0 }
}

// unti_split_lines is `text.split(/\r\n?|\n/u)`.
fn unti_split_lines(text string) []string {
	mut lines := []string{}
	mut start := 0
	for i := 0; i < text.len; {
		len := unti_line_ending_len(text, i)
		if len == 0 {
			i++
			continue
		}
		lines << text[start..i]
		i += len
		start = i
	}
	lines << text[start..]
	return lines
}

// unti_line_starts are the places where `^` matches with the flag `m`.
fn unti_line_starts(text string) []int {
	mut starts := [0]
	for i := 0; i < text.len; i++ {
		b := text[i]
		if b == `\n` || b == `\r` {
			starts << i + 1
		} else if b == 0xe2 && i + 2 < text.len && text[i + 1] == 0x80
			&& text[i + 2] in [u8(0xa8), 0xa9] {
			starts << i + 3
		}
	}
	return starts
}

// unti_strip_indent is stripIndent(text): without the smallest indentation of its lines.
fn unti_strip_indent(text string) string {
	starts := unti_line_starts(text)
	mut smallest := -1
	for start in starts {
		// /^[ \t]*(?=\S)/gm
		mut at := start
		for at < text.len && text[at] in [` `, `\t`] {
			at++
		}
		r, len := uncomments_char_at(text, at)
		if len > 0 && !is_js_space(r) && (smallest < 0 || at - start < smallest) {
			smallest = at - start
		}
	}
	if smallest <= 0 {
		return text
	}
	mut out := []u8{cap: text.len}
	mut from := 0
	for start in starts {
		// ^[ \t]{smallest}
		end := start + smallest
		if end <= text.len && text[start..end].trim('\t ') == '' {
			out << text[from..start].bytes()
			from = end
		}
	}
	out << text[from..].bytes()
	return out.bytestr()
}

// unti_indent_string is indentString(text, 1, {indent}): the indentation at each /^(?!\s*$)/gm.
fn unti_indent_string(text string, indent string) string {
	mut out := []u8{cap: text.len + 64}
	mut from := 0
	for start in unti_line_starts(text) {
		mut at := start
		mut blank := true
		for {
			r, len := uncomments_char_at(text, at)
			if len == 0 || uncomments_is_line_ending(r) {
				break
			}
			if !is_js_space(r) {
				blank = false
				break
			}
			at += len
		}
		if !blank {
			out << text[from..start].bytes()
			out << indent.bytes()
			from = start
		}
	}
	out << text[from..].bytes()
	return out.bytestr()
}

// unti_trim_outer_line_endings is `text.replaceAll(outerLineEndingsPattern, '')`: without a line ending
// at its start, and without one before the spaces and tabs of its end.
fn unti_trim_outer_line_endings(text string) string {
	if text == '' {
		return text
	}
	start := unti_line_ending_len(text, 0)
	mut end := text.len
	for end > start && text[end - 1] in [` `, `\t`] {
		end--
	}
	if end > start && text[end - 1] == `\n` {
		return text[start..if end - 1 > start && text[end - 2] == `\r` { end - 2 } else { end - 1 }]
	}
	if end > start && text[end - 1] == `\r` {
		return text[start..end - 1]
	}
	return text[start..]
}

// unti_detect_indent is detectIndent(lines.join('\n')).indent, of the lines getTextForIndentDetection
// leaves: the blank ones are empty.
fn unti_detect_indent(lines []string) string {
	mut key, count := un_detect_indent_key(lines, true)
	if count == 0 {
		key, _ = un_detect_indent_key(lines, false)
	}
	return match true {
		key.starts_with('s') { ' '.repeat(key[1..].int()) }
		key.starts_with('t') { '\t'.repeat(key[1..].int()) }
		else { '' }
	}
}

fn unti_without_blank_lines(lines []string) []string {
	return lines.map(if js_trim(it) == '' { '' } else { it })
}

// unti_file_indent ports getFileIndent. `t` is at the file's offsets.
fn (c &Checker) unti_file_indent(t &estree.EsTree, text string) string {
	mut lines := unti_without_blank_lines(un_source_lines(text))
	starts := c.parser_line_starts(text)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .template_literal || t.nodes[node].start < 0 {
			continue
		}
		first := starts.line_index(t.nodes[node].start) + 1
		last := starts.line_index(t.nodes[node].end)
		for line in first .. last + 1 {
			if line < lines.len {
				lines[line] = ''
			}
		}
	}
	return unti_detect_indent(lines)
}

// unti_template_indent ports getTemplateIndent.
fn unti_template_indent(template string) string {
	lines := unti_without_blank_lines(unti_split_lines(template))
	stripped := unti_detect_indent(unti_strip_indent(lines.join('\n')).split('\n'))
	return if stripped != '' { stripped } else { unti_detect_indent(lines) }
}

fn unti_format(template string, eol string, parent_margin string, indent string) string {
	trimmed := unti_trim_outer_line_endings(unti_strip_indent(template))
	return eol + unti_indent_string(trimmed, parent_margin + indent) + eol + parent_margin
}

// unti_should_indent ports shouldIndent.
fn (c &Checker) unti_should_indent(t &estree.EsTree, tokens &SourceTokens, node int, opts &UntiOptions) bool {
	if opts.comments.len > 0 {
		if previous := tokens.before(t.nodes[node].start, true) {
			if previous.kind == .block_comment
				&& uncomments_lower(js_trim(c.unb_comment_value(previous))) in opts.comments {
				return true
			}
		}
	}
	if upsr_jest_inline_snapshot(t, node)
		|| (opts.tags.len > 0 && un_is_tagged_template(t, node, opts.tags)) {
		return true
	}
	parent := t.nodes[node].parent
	return opts.functions.len > 0 && un_is_type(t, parent, .call_expression)
		&& node in (t.list(parent, .arguments) or { []int{} })
		&& un_is_node_matches(t, t.node(parent, .callee) or { return false }, opts.functions)
}

// unti_selected are the TemplateLiterals the selectors of the option match.
fn (mut c Checker) unti_selected(t &estree.EsTree, selectors []string) !map[int]bool {
	mut selected := map[int]bool{}
	if selectors.len == 0 {
		return selected
	}
	if !c.is_svelte() {
		for m in esquery.run(t, selectors)! {
			selected[m.node] = true
		}
		return selected
	}
	// The selectors match nodes of the document's tree, which has the place of each one in the file.
	doc := c.svelte.doc
	mut starts := map[int]bool{}
	for m in svelte_selector_matches(doc, c.sv_steps(), selectors)! {
		if m.node.es && doc.es.typ(m.node.idx) == .template_literal {
			starts[doc.es.nodes[m.node.idx].start] = true
		}
	}
	if starts.len > 0 {
		file := c.file_tree(t)
		for node in 0 .. file.nodes.len {
			if file.typ(node) == .template_literal && file.nodes[node].start in starts {
				selected[node] = true
			}
		}
	}
	return selected
}

fn (mut c Checker) lint_unicorn_template_indent(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := unti_options(c.rule_options(unicorn_template_indent))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	selected := c.unti_selected(t, opts.selectors)!
	text := c.file_text()
	mut file_indent := ''
	mut has_file_indent := false
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .template_literal || !(node in selected
			|| c.unti_should_indent(t, tokens, node, &opts)) {
			continue
		}
		stats.checked++
		quasis := t.list(node, .quasis) or { continue }
		mut texts := []string{cap: quasis.len}
		for quasi in quasis {
			// The range of the text of the element, without its delimiters.
			range := un_replace_template_element(t, quasi, '')
			texts << c.src[range.start..range.end]
		}
		joined := texts.join(unti_delimiter)
		mut first := 0
		for first < joined.len && unti_line_ending_len(joined, first) == 0 {
			first++
		}
		if first == joined.len || js_trim(joined[..first]) != '' {
			continue
		}
		eol := joined[first..first + unti_line_ending_len(joined, first)]
		start := c.file_offset(t.nodes[node].start, false)
		parent_margin := if c.vue.shifted {
			rea_leading_space(c.parser_line_text(start))
		} else {
			line_start := un_line_start(text, start)
			text[line_start..uncomments_skip_space(text, line_start)]
		}
		mut indent := opts.indent
		if indent == '' {
			if !has_file_indent {
				has_file_indent = true
				file_indent = c.unti_file_indent(c.file_tree(t), text)
			}
			indent = file_indent
			if indent == '' && parent_margin == '' {
				indent = unti_template_indent(joined)
			}
			if indent == '' {
				indent = if parent_margin.starts_with('\t') { '\t' } else { '  ' }
			}
		}
		normalized := unti_split_lines(joined).join(eol)
		mut fixed := unti_format(joined, eol, parent_margin, indent)
		if normalized != joined {
			// Removing white space can bring a bare CR and LF together, merging two line endings.
			normalized_fixed := unti_format(normalized, eol, parent_margin, indent)
			if unti_split_lines(fixed).join(eol) != normalized_fixed {
				fixed = normalized_fixed
			}
		}
		if fixed == joined {
			continue
		}
		mut fixes := []Fix{}
		for i, replacement in fixed.split(unti_delimiter) {
			fixes << un_replace_template_element(t, quasis[i], replacement)
		}
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'template-indent'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
