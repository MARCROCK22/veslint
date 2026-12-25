module rules

import json2
import svelte
import time

// Port of the `unicorn/prefer-named-character-references` rule of eslint-plugin-unicorn 81.0.2, with its
// option, its fix and its suggestion, for JSX, the texts and static attributes of Vue templates and of
// Svelte markup and, with `checkStrings`, JavaScript strings and templates and the strings of CSS (its
// HTML, JSON, Markdown, SOML, TOML and YAML handlers are for other languages).

const untxnc_messages = {
	'prefer-named-character-references': 'Prefer `{{replacement}}` over `{{reference}}`.'
	'replace':                           'Replace `{{reference}}` with `{{replacement}}`.'
}

fn untxnc_options(options []json2.Any) !bool {
	o := option_object(unicorn_prefer_named_character_references, options, ['checkStrings'])!
	return o.bool_value('checkStrings')!
}

// untxnc_raw_elements are the elements of HTML whose text the browser takes as it is written
// (rawHtmlTextElementNames).
const untxnc_raw_elements = ['iframe', 'noembed', 'noframes', 'noscript', 'plaintext', 'script',
	'style', 'xmp']

// untxnc_name is the name of the code point in one of the tables of unicorn_text_entities.v.
fn untxnc_name(codes []u32, names string, code u32) ?string {
	mut low := 0
	mut high := codes.len
	for low < high {
		middle := (low + high) / 2
		if codes[middle] < code {
			low = middle + 1
		} else {
			high = middle
		}
	}
	if low == codes.len || codes[low] != code {
		return none
	}
	return names.split(' ')[low]
}

// UntxncReference is a numeric reference of the text, with the named one that replaces it.
struct UntxncReference {
	start       int
	end         int
	replacement string
}

// untxnc_jsx_references are the references of a JSX text or attribute (getJsxReplacement).
fn untxnc_jsx_references(text string) []UntxncReference {
	mut out := []UntxncReference{}
	for reference in unc_numeric_character_references(text) {
		name := untxnc_name(untext_jsx_codes, untext_jsx_names, u32(reference.code_point)) or {
			continue
		}
		out << UntxncReference{
			start:       reference.start
			end:         reference.end
			replacement: '&${name};'
		}
	}
	return out
}

// untxnc_html_references are the references of a text of HTML (completeReferencePattern when they need
// the semicolon, htmlReferencePattern when not, and getHtmlReplacement: encodeHTML(decodeHTML(reference))
// when it is a name).
fn untxnc_html_references(text string, semicolon bool) []UntxncReference {
	mut out := []UntxncReference{}
	mut i := 0
	for {
		i = text.index_after('&#', i) or { break }
		length, character := html_numeric_reference(text, i + 1)
		end := i + 1 + length
		if length == 0 || (semicolon && text[end - 1] != `;`) {
			i += 2
			continue
		}
		code := u32(character.runes()[0])
		if name := untxnc_name(untext_html_codes, untext_html_names, code) {
			out << UntxncReference{
				start:       i
				end:         end
				replacement: '&${name};'
			}
		}
		i = end
	}
	return out
}

fn (c &Checker) untxnc_findings(start int, text string, references []UntxncReference, suggest bool) []Finding {
	mut out := []Finding{}
	for reference in references {
		data := {
			'reference':   text[reference.start..reference.end]
			'replacement': reference.replacement
		}
		from := start + reference.start
		to := start + reference.end
		fix := fix_replace_range(from, to, reference.replacement)
		out << Finding{
			stmt:        c.position_range(from, to)
			message_id:  'prefer-named-character-references'
			data:        data
			text_loc:    true
			has_fix:     !suggest
			fix:         if suggest { Fix{} } else { fix }
			suggestions: if suggest {
				[
					Suggestion{
						message_id: 'replace'
						data:       data
						fix:        fix
					},
				]
			} else {
				[]Suggestion{}
			}
		}
	}
	return out
}

// untxnc_vue_findings ports the listener of `Program` for a .vue file: the static attributes of the
// template (with a suggestion: Vue 2 only decodes a few references there) and its texts, but those of
// the elements whose text is raw and those vue-eslint-parser does not decode as HTML does.
fn (mut c Checker) untxnc_vue_findings(mut stats Stats) []Finding {
	mut out := []Finding{}
	if !c.vue_has_template() {
		return out
	}
	doc := c.vue.doc
	mut pending := [doc.template_body]
	for pending.len > 0 {
		element := &doc.nodes[pending.pop()]
		if element.start_tag >= 0 {
			for attribute in doc.nodes[element.start_tag].attributes {
				value := doc.nodes[attribute].value
				if value >= 0 && doc.nodes[value].typ == .v_literal {
					stats.checked++
					out << c.untxnc_findings(doc.nodes[value].start, c.vue_vnode_text(value), untxnc_html_references(c.vue_vnode_text(value),
						false), true)
				}
			}
		}
		if element.name.to_lower_ascii() in untxnc_raw_elements {
			continue
		}
		for child in element.children {
			node := &doc.nodes[child]
			if node.typ == .v_element {
				pending << child
			} else if node.typ == .v_text {
				stats.checked++
				text := c.vue_vnode_text(child)
				if text.contains('&#') && html_decode_text(untext_line_endings(text)) == node.text {
					out << c.untxnc_findings(node.start, text, untxnc_html_references(text, false),
						false)
				}
			}
		}
	}
	return out
}

// untxnc_svelte_in_raw_element: the text is in an element of HTML whose text is raw.
fn untxnc_svelte_in_raw_element(doc &svelte.Document, node int) bool {
	mut ancestor := doc.nodes[node].parent
	for ancestor >= 0 {
		element := &doc.nodes[ancestor]
		if element.kind == 'html' && element.typ == .element && !element.name_ref.es
			&& element.name_ref.idx >= 0
			&& doc.nodes[element.name_ref.idx].name.to_lower_ascii() in untxnc_raw_elements {
			return true
		}
		ancestor = element.parent
	}
	return false
}

// untxnc_svelte_findings ports the listeners of `SvelteText` and `SvelteLiteral`: the texts of the
// markup, but those the compiler leaves as they are written, and the attributes of the elements.
fn (mut c Checker) untxnc_svelte_findings(mut stats Stats) []Finding {
	mut out := []Finding{}
	if !c.is_svelte() {
		return out
	}
	doc := c.svelte.doc
	for i in c.sv_snodes() {
		node := &doc.nodes[i]
		if node.typ !in [.text, .literal] {
			continue
		}
		stats.checked++
		text := c.sv_snode_text(i)
		if !text.contains('&#') {
			continue
		}
		if node.typ == .text {
			// The compiler can join the texts around a comment: a reference needs its semicolon.
			if html_decode_text(untext_line_endings(text)) == node.value
				&& !untxnc_svelte_in_raw_element(doc, i) {
				out << c.untxnc_findings(node.start, text, untxnc_html_references(text, true), false)
			}
			continue
		}
		attribute := &doc.nodes[node.parent]
		if attribute.typ != .attribute || attribute.parent < 0 {
			continue
		}
		element := doc.nodes[attribute.parent].parent
		if element >= 0 && doc.nodes[element].typ == .element
			&& html_decode_attribute(text) == node.value {
			out << c.untxnc_findings(node.start, text, untxnc_html_references(text, false), false)
		}
	}
	return out
}

// uncss_prefer_named_character_references is the rule on a .css file.
fn (mut f CssFile) uncss_prefer_named_character_references() ! {
	check_strings := untxnc_options(f.options)!
	if !check_strings || !f.src.contains('&#') {
		return
	}
	f.uncss_on_root()
	for token in f.uncss_tokens() {
		if token.typ == .string {
			text := f.src[token.start..token.end]
			for finding in f.checker.untxnc_findings(token.start, text, untxnc_html_references(text, true),
				true) {
				f.uncss_add(finding)
			}
		}
	}
}

fn (mut c Checker) lint_unicorn_prefer_named_character_references(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	check_strings := untxnc_options(c.rule_options(unicorn_prefer_named_character_references))!
	if !c.src.contains('&#') {
		return findings
	}
	findings << c.untxnc_vue_findings(mut stats)
	findings << c.untxnc_svelte_findings(mut stats)
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.jsx_text {
				stats.checked++
				text := c.un_text(t, node)
				findings << c.untxnc_findings(t.nodes[node].start, text, untxnc_jsx_references(text),
					false)
			}
			.jsx_attribute {
				stats.checked++
				value := t.node(node, .value) or { continue }
				if un_is_string_literal(t, value) {
					text := c.un_text(t, value)
					findings << c.untxnc_findings(t.nodes[value].start, text, untxnc_jsx_references(text),
						false)
				}
			}
			.literal {
				if !check_strings || !un_is_string_literal(t, node) || upsr_restricted(t, node) {
					continue
				}
				stats.checked++
				text := c.un_text(t, node)
				findings << c.untxnc_findings(t.nodes[node].start, text, untxnc_html_references(text, true),
					true)
			}
			.template_literal {
				if !check_strings || upsr_restricted(t, node) {
					continue
				}
				stats.checked++
				for quasi in t.list(node, .quasis) or { []int{} } {
					text := c.un_text(t, quasi)
					findings << c.untxnc_findings(t.nodes[quasi].start, text, untxnc_html_references(text, true),
						true)
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
