module rules

// Port of the `jsx-a11y/no-redundant-roles` rule of eslint-plugin-jsx-a11y 6.10.2: the role of an
// element is not the one it has already.

fn jnrr_check(mut c Checker, mut r JxaRule, node int) ! {
	attributes := jau_attributes(r.t, node)
	tag := c.jxa_tag(mut r, node)!
	implicit := c.jxa_implicit_role(r.t, tag, attributes)!
	explicit := c.jxa_explicit_role(r.t, attributes)!
	if implicit == '' || implicit != explicit {
		return
	}
	allowed := if tag in r.options {
		r.jxa_list(tag)
	} else if tag == 'nav' {
		['navigation']
	} else {
		[]string{}
	}
	if implicit !in allowed {
		c.jxa_report(mut r, node, 'The element ${tag} has an implicit role of ${implicit}. Defining this explicitly is redundant and should be avoided.')
	}
}

fn (mut c Checker) lint_jsx_a11y_no_redundant_roles(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_redundant_roles, root, abs_path, jnrr_check, mut stats)
}
