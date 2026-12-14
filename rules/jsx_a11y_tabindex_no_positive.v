module rules

// Port of the `jsx-a11y/tabindex-no-positive` rule of eslint-plugin-jsx-a11y 6.10.2: no `tabIndex`
// over zero.

const jtnp_message = 'Avoid positive integer values for tabIndex.'

fn jtnp_check(mut c Checker, mut r JxaRule, node int) ! {
	if jau_upper(jau_prop_name(r.t, node)) != 'TABINDEX' {
		return
	}
	value := c.jau_literal_prop_value(r.t, jau_attribute(r.t, node))!
	number := if value.kind == .bigint_ {
		stv_bigint_to_number(value) or { return jau_throws() }
	} else {
		stv_to_number(value) or { return jau_throws() }
	}
	if number > 0 {
		c.jxa_report(mut r, node, jtnp_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_tabindex_no_positive(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_tabindex_no_positive, root, abs_path, jtnp_check, mut stats)
}
