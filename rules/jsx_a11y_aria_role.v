module rules

// Port of the `jsx-a11y/aria-role` rule of eslint-plugin-jsx-a11y 6.10.2: the roles exist and are not
// abstract.

const jaro_message = 'Elements with ARIA roles must use a valid, non-abstract ARIA role.'

fn jaro_check(mut c Checker, mut r JxaRule, node int) ! {
	if rea_flag(r.options, 'ignoreNonDOM', false)
		&& c.jxa_tag(mut r, r.t.nodes[node].parent)! !in jxt_dom {
		return
	}
	if jau_upper(jau_prop_name(r.t, node)) != 'ROLE' {
		return
	}
	value := c.jau_literal_prop_value(r.t, jau_attribute(r.t, node))!
	if jxa_is_nullish(value) {
		return
	}
	allowed := r.jxa_list('allowedInvalidRoles')
	for name in jxa_text(value)!.split(' ') {
		if name in allowed {
			continue
		}
		role := jxt_roles[name] or { JxtRole{ abstract: true } }
		if role.abstract {
			c.jxa_report(mut r, node, jaro_message)
			return
		}
	}
}

fn (mut c Checker) lint_jsx_a11y_aria_role(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_aria_role, root, abs_path, jaro_check, mut stats)
}
