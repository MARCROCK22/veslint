module rules

// Port of the `jsx-a11y/scope` rule of eslint-plugin-jsx-a11y 6.10.2: only `<th>` has a `scope`.

const jsco_message = 'The scope prop can only be used on <th> elements.'

fn jsco_check(mut c Checker, mut r JxaRule, node int) ! {
	name := jau_prop_name(r.t, node)
	if name != '' && jau_upper(name) != 'SCOPE' {
		return
	}
	tag := c.jxa_tag(mut r, r.t.nodes[node].parent)!
	if tag in jxt_dom && tag != 'th' {
		c.jxa_report(mut r, node, jsco_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_scope(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_scope, root, abs_path, jsco_check, mut stats)
}
