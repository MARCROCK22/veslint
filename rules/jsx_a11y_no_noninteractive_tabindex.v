module rules

// Port of the `jsx-a11y/no-noninteractive-tabindex` rule of eslint-plugin-jsx-a11y 6.10.2: only an
// interactive element has a `tabIndex`.

const jnti_message = '`tabIndex` should only be declared on interactive elements.'

fn jnti_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	tag := c.jxa_tag(mut r, node)!
	prop := jau_get_prop(t, attributes, 'tabIndex')
	tab_index := c.jxa_tab_index(t, prop)!
	if tab_index.kind == .undefined_ {
		return
	}
	role := c.jxa_role(t, attributes)!
	if tag !in jxt_dom || tag in r.jxa_list('tags')
		|| r.jxa_list('roles').any(jau_is_string(role, it))
		|| (rea_flag(r.options, 'allowExpressionValues', false)
			&& jxa_is_non_literal(t, attributes, 'role'))
		|| c.jxa_is_interactive_element(t, tag, attributes)!
		|| c.jxa_is_interactive_role(t, attributes)! || !jxa_at_least(tab_index, 0)! {
		return
	}
	c.jxa_report(mut r, prop.node, jnti_message)
}

fn (mut c Checker) lint_jsx_a11y_no_noninteractive_tabindex(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_noninteractive_tabindex, root, abs_path, jnti_check, mut stats)
}
