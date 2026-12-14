module rules

// Port of the `jsx-a11y/no-aria-hidden-on-focusable` rule of eslint-plugin-jsx-a11y 6.10.2: what is
// hidden from a screen reader cannot have the focus.

const jnah_message = 'aria-hidden="true" must not be set on focusable elements.'

fn jnah_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	tag := c.jxa_tag(mut r, node)!
	hidden := c.jau_prop_value(t, jau_get_prop(t, attributes, 'aria-hidden'))!
	if hidden.kind != .boolean_ || !hidden.boolean {
		return
	}
	// isFocusable
	tab_index := c.jxa_tab_index(t, jau_get_prop(t, attributes, 'tabIndex'))!
	if jxa_at_least(tab_index, 0)! || (tab_index.kind == .undefined_
		&& c.jxa_is_interactive_element(t, tag, attributes)!) {
		c.jxa_report(mut r, node, jnah_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_no_aria_hidden_on_focusable(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_aria_hidden_on_focusable, root, abs_path, jnah_check, mut stats)
}
