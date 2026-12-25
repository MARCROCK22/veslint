module rules

import estree
import time

// Port of the `unicorn/no-magic-escape-sequences` rule of eslint-plugin-unicorn 81.0.2, which has no
// fix.

const untxme_messages = {
	'no-magic-escape-sequences': 'Extract `{{escape}}` into a named constant.'
}

// untxme_is_declared: a `declare` around the node.
fn untxme_is_declared(t &estree.EsTree, node int) bool {
	mut ancestor := t.nodes[node].parent
	for ancestor >= 0 {
		if t.flag(ancestor, .declare_) or { false } {
			return true
		}
		ancestor = t.nodes[ancestor].parent
	}
	return false
}

// untxme_should_skip ports shouldSkipString: where only a literal can be, or TypeScript or a bundler
// may need one.
fn untxme_should_skip(t &estree.EsTree, node int, expression int) bool {
	parent := t.nodes[expression].parent
	return upsr_restricted(t, node)
		|| (un_is_type(t, parent, .import_expression) && t.node(parent, .source) or { -1 } == expression)
		|| (un_is_call(t, parent, names: ['require'], arguments_length: 1, optional: false)
			&& (t.list(parent, .arguments) or { []int{} })[0] == expression)
		|| (parent >= 0 && unc_module_relative_url_argument(t, parent) == expression)
		|| untxme_is_declared(t, node)
}

// untxme_is_constant_initializer ports isNamedConstantInitializer.
fn untxme_is_constant_initializer(t &estree.EsTree, expression int) bool {
	parent := t.nodes[expression].parent
	return un_is_type(t, parent, .variable_declarator)
		&& t.node(parent, .init) or { -1 } == expression
		&& un_is_type(t, t.node(parent, .id) or { -1 }, .identifier)
		&& untext_declarator_kind(t, parent) == 'const'
}

fn (c &Checker) untxme_finding(start int, escape string) Finding {
	return Finding{
		stmt:       c.position_range(start, start + escape.len)
		message_id: 'no-magic-escape-sequences'
		data:       {
			'escape': escape
		}
		text_loc:   true
	}
}

// untxme_is_decoded: the text of the node in the file, without its delimiters (`open` and `close` bytes),
// is not the one the parser read, whose character references vue-eslint-parser decodes in an expression
// of the template (its line endings are `\n`). The delimiters may be references too.
fn (c &Checker) untxme_is_decoded(t &estree.EsTree, node int, open int, close int) bool {
	if c.vue_wrap_text.snippet == unsafe { nil } {
		return false
	}
	start, end := t.nodes[node].start, t.nodes[node].end
	text := c.vue_wrap_source(start, end)
	inner := if text.len >= open + close { text[open..text.len - close] } else { '' }
	return untext_line_endings(inner) != untext_line_endings(c.src[start + open..end - close])
}

// untxme_string_problems ports getStringProblems: each run of numeric escapes of the raw text of a string
// or of a piece of a template, whose closing delimiter has `close` bytes.
fn (c &Checker) untxme_string_problems(t &estree.EsTree, node int, close int, is_constant_initializer bool) []Finding {
	mut out := []Finding{}
	if c.untxme_is_decoded(t, node, 1, close) {
		return out
	}
	start := t.nodes[node].start + 1
	raw := c.src[start..t.nodes[node].end - close]
	// The matches of stringEscapePattern: they may cover the whole text.
	mut covered := 0
	mut i := 0
	for i < raw.len {
		if raw[i] != `\\` {
			i++
			continue
		}
		mut end := i
		for {
			end = (untext_numeric_escape(raw, end) or { break }).end
		}
		if end > i {
			out << c.untxme_finding(start + i, raw[i..end])
		} else {
			end = i + 1
			if end >= raw.len {
				break
			}
			end += if raw[end] == `\r` && untext_at(raw, end + 1) == `\n` {
				2
			} else {
				utf8_char_len(raw[end])
			}
		}
		covered += end - i
		i = end
	}
	return if is_constant_initializer && covered == raw.len { []Finding{} } else { out }
}

// untxme_jsx_problems ports getJsxProblems: the numeric references, but those of the characters JSX
// needs escaped.
fn (c &Checker) untxme_jsx_problems(t &estree.EsTree, node int) []Finding {
	raw := c.un_text(t, node)
	if c.untxme_is_decoded(t, node, 0, 0) {
		return []
	}
	delimiters := if t.typ(node) == .jsx_text { '<>{}' } else { raw[..1] }
	mut out := []Finding{}
	for reference in unc_numeric_character_references(raw) {
		code := reference.code_point
		if code <= 0x10ffff && !(code < 0x80 && delimiters.contains_u8(u8(code))) {
			out << c.untxme_finding(t.nodes[node].start + reference.start,
				raw[reference.start..reference.end])
		}
	}
	return out
}

fn (mut c Checker) lint_unicorn_no_magic_escape_sequences(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	// TypeScript may need literal initializers in a declaration file.
	if untext_is_declaration_file(abs_path) {
		return []
	}
	mut findings := c.vue_wrap_template(unicorn_no_magic_escape_sequences, abs_path, mut stats)!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if !t.visits(node) {
			continue
		}
		match t.typ(node) {
			.jsx_text {
				stats.checked++
				findings << c.untxme_jsx_problems(t, node)
			}
			.literal {
				stats.checked++
				if !un_is_string_literal(t, node) {
					continue
				}
				if un_is_type(t, t.nodes[node].parent, .jsx_attribute) {
					findings << c.untxme_jsx_problems(t, node)
					continue
				}
				raw := un_raw(t, node)
				if !raw.contains_u8(`\\`) {
					continue
				}
				expression := unb_outermost_ts(t, node)
				if !untxme_should_skip(t, node, expression) {
					findings << c.untxme_string_problems(t, node, 1, untxme_is_constant_initializer(t,
						expression))
				}
			}
			.template_literal {
				stats.checked++
				expression := unb_outermost_ts(t, node)
				if un_is_tagged_template(t, node, []) || untxme_should_skip(t, node, expression) {
					continue
				}
				is_constant := (t.list(node, .expressions) or { []int{} }).len == 0
					&& untxme_is_constant_initializer(t, expression)
				for quasi in t.list(node, .quasis) or { []int{} } {
					tail := t.flag(quasi, .tail) or { false }
					findings << c.untxme_string_problems(t, quasi, if tail { 1 } else { 2 },
						is_constant)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
