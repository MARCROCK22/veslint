module rules

// Port of the `jsx-a11y/no-access-key` rule of eslint-plugin-jsx-a11y 6.10.2: no `accessKey`.

const jnak_message = 'No access key attribute allowed. Inconsistencies between keyboard shortcuts and keyboard commands used by screen readers and keyboard-only users create a11y complications.'

fn jnak_check(mut c Checker, mut r JxaRule, node int) ! {
	value := c.jau_prop_value(r.t, jau_get_prop(r.t, jau_attributes(r.t, node), 'accesskey'))!
	if stv_to_boolean(value) {
		c.jxa_report(mut r, node, jnak_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_no_access_key(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_access_key, root, abs_path, jnak_check, mut stats)
}
