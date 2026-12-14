module rules

// Port of the `jsx-a11y/no-autofocus` rule of eslint-plugin-jsx-a11y 6.10.2: no `autoFocus`.

const jnaf_message = 'The autoFocus prop should not be used, as it can reduce usability and accessibility for users.'

fn jnaf_check(mut c Checker, mut r JxaRule, node int) ! {
	if rea_flag(r.options, 'ignoreNonDOM', false)
		&& c.jxa_tag(mut r, r.t.nodes[node].parent)! !in jxt_dom {
		return
	}
	if jau_prop_name(r.t, node) == 'autoFocus' {
		c.jxa_report(mut r, node, jnaf_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_no_autofocus(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_no_autofocus, root, abs_path, jnaf_check, mut stats)
}
