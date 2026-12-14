module rules

import jsregexp

// Port of the `jsx-a11y/accessible-emoji` rule of eslint-plugin-jsx-a11y 6.10.2 (deprecated): an
// emoji is in a span with the role `img` and a label.

const jaem_message = 'Emojis should be wrapped in <span>, have role="img", and have an accessible description with aria-label or aria-labelledby.'

// jaem_has_emoji is the test of the rule: a search with the flag `g` goes on from the end of the last
// match, also when that one was in another text.
fn (mut c Checker) jaem_has_emoji(mut r JxaRule, text string) !bool {
	if text.is_pure_ascii() {
		r.last_index = 0
		return false
	}
	units := utf16_units(text)
	from := r.last_index
	r.last_index = 0
	if from > units.len {
		return false
	}
	if !c.jxa_emoji_ready {
		c.jxa_emoji = jsregexp.js_regex_new(jxt_emoji, '')!
		c.jxa_emoji_ready = true
	}
	found, _, end, _ := c.jxa_emoji.exec(units, from)!
	if found {
		r.last_index = end
	}
	return found
}

fn jaem_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	children := t.list(t.nodes[node].parent, .children) or { []int{} }
	texts := children.filter(t.typ(it) == .jsx_text)
	if texts.len == 0 || !c.jaem_has_emoji(mut r, t.string_of(texts[0], .value) or { '' })! {
		return
	}
	attributes := jau_attributes(t, node)
	typ := c.jxa_type(mut r, node)!
	if c.jxa_is_hidden(t, typ, attributes)! {
		return
	}
	role := c.jxa_role(t, attributes)!
	has_label := jau_get_prop(t, attributes, 'aria-label').found
		|| jau_get_prop(t, attributes, 'aria-labelledby').found
	if !has_label || !jau_is_string(role, 'img') || !jau_is_string(typ, 'span') {
		c.jxa_report(mut r, node, jaem_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_accessible_emoji(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_accessible_emoji, root, abs_path, jaem_check, mut stats)
}
