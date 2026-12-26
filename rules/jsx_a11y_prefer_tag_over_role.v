module rules

// Port of the `jsx-a11y/prefer-tag-over-role` rule of eslint-plugin-jsx-a11y 6.10.2: an element of
// HTML with that role instead of the role.

fn jpto_check(mut c Checker, mut r JxaRule, node int) ! {
	value := c.jau_prop_value(r.t, jau_get_prop(r.t, jau_attributes(r.t, node), 'role'))!
	if !stv_to_boolean(value) {
		return
	}
	// getLastPropValue: an array has a lastIndexOf too, but not a substring.
	if value.kind == .array_ && !js_elements(value).any(jau_is_string(it, ' ')) {
		return
	}
	text := jau_string(value) or { return jau_throws() }
	role := text.all_after_last(' ')
	tags := jxt_role_elements[role] or { return }
	if c.jxa_tag(mut r, node)! in tags.elements {
		return
	}
	c.jxa_report(mut r, node, 'Use ${tags.text} instead of the "${role}" role to ensure accessibility across all devices.')
}

fn (mut c Checker) lint_jsx_a11y_prefer_tag_over_role(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_prefer_tag_over_role, root, abs_path, jpto_check, mut stats)
}
