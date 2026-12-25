module rules

import jsregexp

// Port of the `jsx-a11y/anchor-ambiguous-text` rule of eslint-plugin-jsx-a11y 6.10.2: the text of a
// link says where it goes.

const jaat_words = ['click here', 'here', 'link', 'a link', 'learn more']

// jaat_standard is standardizeSpaceAndCase.
fn jaat_standard(value JsAny) !string {
	text := jau_string(value) or { return jau_throws() }
	mut out := []rune{}
	mut spaces := []rune{}
	for c in jsregexp.runes_of_string(js_trim(text)) {
		if c in [`,`, `.`, `?`, `¿`, `!`, `‽`, `¡`, `;`, `:`] {
			continue
		}
		if is_js_space(c) {
			spaces << c
			continue
		}
		if spaces.len > 0 {
			out << if spaces.len == 1 { spaces[0] } else { ` ` }
			spaces.clear()
		}
		out << c
	}
	if spaces.len > 0 {
		out << if spaces.len == 1 { spaces[0] } else { ` ` }
	}
	return jau_lower(jsregexp.string_of_runes(out))
}

// jaat_text is getAccessibleChildText of a JSXElement.
fn (mut c Checker) jaat_text(mut r JxaRule, element int) !string {
	t := r.t
	opening := rh_child(t, element, .opening_element)
	attributes := jau_attributes(t, opening)
	label := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'aria-label'))!
	if stv_to_boolean(label) {
		return jaat_standard(label)
	}
	alt := c.jau_literal_prop_value(t, jau_get_prop(t, attributes, 'alt'))!
	typ := c.jxa_type(mut r, opening)!
	if jau_is_string(typ, 'img') && stv_to_boolean(alt) {
		return jaat_standard(alt)
	}
	if c.jxa_is_hidden(t, typ, attributes)! {
		return ''
	}
	mut texts := []string{}
	for child in t.list(element, .children) or { []int{} } {
		texts << match t.typ(child) {
			.jsx_text { t.string_of(child, .value) or { '' } }
			.jsx_element { c.jaat_text(mut r, child)! }
			else { '' }
		}
	}
	return jaat_standard(js_any_text(texts.join(' ')))
}

fn (r &JxaRule) jaat_ambiguous_words() []string {
	return if 'words' in r.options { r.jxa_list('words') } else { jaat_words }
}

fn jaat_check(mut c Checker, mut r JxaRule, node int) ! {
	if c.jxa_tag(mut r, node)! != 'a' {
		return
	}
	text := c.jaat_text(mut r, r.t.nodes[node].parent)!
	words := r.jaat_ambiguous_words()
	if text in words {
		c.jxa_report(mut r, node, 'Ambiguous text within anchor. Screen reader users rely on link text for context; the words "${words.join('", "')}" are ambiguous and do not provide enough context.')
	}
}

fn (mut c Checker) lint_jsx_a11y_anchor_ambiguous_text(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_anchor_ambiguous_text, root, abs_path, jaat_check, mut stats)
}
