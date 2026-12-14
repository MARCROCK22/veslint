module rules

// Port of the `jsx-a11y/anchor-is-valid` rule of eslint-plugin-jsx-a11y 6.10.2: an anchor goes
// somewhere; one that only has an `onClick` is a button.

const jaiv_prefer_button = 'Anchor used as a button. Anchors are primarily expected to navigate. Use the button element instead. Learn more: https://github.com/jsx-eslint/eslint-plugin-jsx-a11y/blob/HEAD/docs/rules/anchor-is-valid.md'
const jaiv_no_href = 'The href attribute is required for an anchor to be keyboard accessible. Provide a valid, navigable address as the href value. If you cannot provide an href, but still need the element to resemble a link, use a button and change it with appropriate styles. Learn more: https://github.com/jsx-eslint/eslint-plugin-jsx-a11y/blob/HEAD/docs/rules/anchor-is-valid.md'
const jaiv_invalid_href = 'The href attribute requires a valid value to be accessible. Provide a valid, navigable address as the href value. If you cannot provide a valid href, but still need the element to resemble a link, use a button and change it with appropriate styles. Learn more: https://github.com/jsx-eslint/eslint-plugin-jsx-a11y/blob/HEAD/docs/rules/anchor-is-valid.md'

// jaiv_is_javascript is /^\W*?javascript:/.
fn jaiv_is_javascript(href string) bool {
	for i, c in href {
		if c.is_alnum() || c == `_` {
			return href[i..].starts_with('javascript:')
		}
	}
	return false
}

fn jaiv_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	tag := c.jxa_tag(mut r, node)!
	if tag != 'a' && tag !in r.jxa_list('components') {
		return
	}
	attributes := jau_attributes(t, node)
	aspects := if 'aspects' in r.options {
		r.jxa_list('aspects')
	} else {
		['noHref', 'invalidHref', 'preferButton']
	}
	mut has_href := false
	mut has_invalid_href := false
	mut props := ['href']
	props << r.jxa_list('specialLink')
	for name in props {
		value := c.jau_prop_value(t, jau_get_prop(t, attributes, name))!
		if jxa_is_nullish(value) {
			continue
		}
		has_href = true
		if href := jau_string(value) {
			if href in ['', '#'] || jaiv_is_javascript(href) {
				has_invalid_href = true
			}
		}
	}
	has_on_click := jau_get_prop(t, attributes, 'onClick').found
	if !has_href {
		if attributes.any(t.typ(it) == .jsx_spread_attribute) {
			return
		}
		if has_on_click && 'preferButton' in aspects {
			c.jxa_report(mut r, node, jaiv_prefer_button)
		} else if 'noHref' in aspects {
			c.jxa_report(mut r, node, jaiv_no_href)
		}
		return
	}
	if has_invalid_href {
		if has_on_click && 'preferButton' in aspects {
			c.jxa_report(mut r, node, jaiv_prefer_button)
		} else if 'invalidHref' in aspects {
			c.jxa_report(mut r, node, jaiv_invalid_href)
		}
	}
}

fn (mut c Checker) lint_jsx_a11y_anchor_is_valid(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_anchor_is_valid, root, abs_path, jaiv_check, mut stats)
}
