module rules

// Port of the `jsx-a11y/img-redundant-alt` rule of eslint-plugin-jsx-a11y 6.10.2: the `alt` of an
// image does not say that it is one.

const jira_message = 'Redundant alt attribute. Screen-readers already announce `img` tags as an image. You don’t need to use the words `image`, `photo,` or `picture` (or any specified custom words) in the alt prop.'

// jira_is_redundant is containsRedundantWord: a text with a character of ASCII is compared word by
// word.
fn jira_is_redundant(alt string, words []string) bool {
	lower := jau_lower(alt)
	if alt.bytes().any(it >= 0x20 && it <= 0x7f) {
		return vue_split_whitespace(lower).any(it in words)
	}
	return words.any(lower.contains(it))
}

fn jira_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	tag := c.jxa_tag(mut r, node)!
	if tag != 'img' && tag !in r.jxa_list('components') {
		return
	}
	attributes := jau_attributes(t, node)
	alt := jau_get_prop(t, attributes, 'alt')
	if !alt.found {
		return
	}
	value := c.jau_literal_prop_value(t, alt)!
	is_hidden := c.jxa_is_hidden(t, js_any_text(tag), attributes)!
	text := jau_string(value) or { return }
	mut words := ['image', 'photo', 'picture']
	words << r.jxa_list('words').map(jau_lower(it))
	if !is_hidden && jira_is_redundant(text, words) {
		c.jxa_report(mut r, node, jira_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_img_redundant_alt(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_img_redundant_alt, root, abs_path, jira_check, mut stats)
}
