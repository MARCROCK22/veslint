module rules

// Port of the `jsx-a11y/no-interactive-element-to-noninteractive-role` rule of
// eslint-plugin-jsx-a11y 6.10.2: an interactive element keeps an interactive role.

const jnir_message = 'Interactive elements should not be assigned non-interactive roles.'

fn jnir_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	if jau_prop_name(t, node) != 'role' {
		return
	}
	opening := t.nodes[node].parent
	attributes := jau_attributes(t, opening)
	tag := c.jxa_tag(mut r, opening)!
	role := c.jxa_role(t, attributes)!
	if tag !in jxt_dom || r.jxa_list(tag).any(jau_is_string(role, it)) {
		return
	}
	if c.jxa_is_interactive_element(t, tag, attributes)!
		&& (c.jxa_is_non_interactive_role(t, tag, attributes)!
			|| c.jxa_is_presentation_role(t, attributes)!) {
		c.jxa_report(mut r, node, jnir_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_no_interactive_element_to_noninteractive_role(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_no_interactive_element_to_noninteractive_role, root, abs_path, jnir_check, mut stats)
}
