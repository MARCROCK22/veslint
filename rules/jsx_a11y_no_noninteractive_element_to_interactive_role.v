module rules

// Port of the `jsx-a11y/no-noninteractive-element-to-interactive-role` rule of
// eslint-plugin-jsx-a11y 6.10.2: an element that is not interactive has no interactive role.

const jnri_message = 'Non-interactive elements should not be assigned interactive roles.'

fn jnri_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	if jau_prop_name(t, node) != 'role' {
		return
	}
	opening := t.nodes[node].parent
	attributes := jau_attributes(t, opening)
	tag := c.jxa_tag(mut r, opening)!
	role := c.jxa_explicit_role(t, attributes)!
	if tag !in jxt_dom || (role != '' && role in r.jxa_list(tag)) {
		return
	}
	if c.jxa_is_non_interactive_element(t, tag, attributes)!
		&& c.jxa_is_interactive_role(t, attributes)! {
		c.jxa_report(mut r, node, jnri_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_no_noninteractive_element_to_interactive_role(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_no_noninteractive_element_to_interactive_role, root, abs_path, jnri_check, mut stats)
}
