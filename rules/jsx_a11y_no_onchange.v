module rules

// Port of the `jsx-a11y/no-onchange` rule of eslint-plugin-jsx-a11y 6.10.2 (deprecated): a select has
// an `onBlur` and not an `onChange`.

const jnoc_message = 'onBlur must be used instead of onchange, unless absolutely necessary and it causes no negative consequences for keyboard only or screen reader users.'

fn jnoc_check(mut c Checker, mut r JxaRule, node int) ! {
	if c.jxa_tag(mut r, node)! !in ['select', 'option'] {
		return
	}
	attributes := jau_attributes(r.t, node)
	if jau_get_prop(r.t, attributes, 'onChange').found
		&& !jau_get_prop(r.t, attributes, 'onBlur').found {
		c.jxa_report(mut r, node, jnoc_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_no_onchange(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_onchange, root, abs_path, jnoc_check, mut stats)
}
