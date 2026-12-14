module rules

// Port of the `jsx-a11y/iframe-has-title` rule of eslint-plugin-jsx-a11y 6.10.2: an iframe has a
// title.

const jift_message = '<iframe> elements must have a unique title property.'

fn jift_check(mut c Checker, mut r JxaRule, node int) ! {
	typ := c.jxa_type(mut r, node)!
	if stv_to_boolean(typ) && !jau_is_string(typ, 'iframe') {
		return
	}
	title := c.jau_prop_value(r.t, jau_get_prop(r.t, jau_attributes(r.t, node), 'title'))!
	if jau_string(title) or { '' } == '' {
		c.jxa_report(mut r, node, jift_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_iframe_has_title(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_iframe_has_title, root, abs_path, jift_check, mut stats)
}
