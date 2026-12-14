module rules

// Port of the `jsx-a11y/aria-unsupported-elements` rule of eslint-plugin-jsx-a11y 6.10.2: elements as
// `meta` or `script` have no role and no `aria-*` attributes.

fn jaue_check(mut c Checker, mut r JxaRule, node int) ! {
	if !(jxt_dom[c.jxa_tag(mut r, node)!] or { false }) {
		return
	}
	for attribute in jau_attributes(r.t, node) {
		if r.t.typ(attribute) != .jsx_attribute {
			continue
		}
		name := jau_lower(jau_prop_name(r.t, attribute))
		if name == 'role' || jxt_aria.any(it.name == name) {
			c.jxa_report(mut r, node, "This element does not support ARIA roles, states and properties. Try removing the prop '${name}'.")
		}
	}
}

fn (mut c Checker) lint_jsx_a11y_aria_unsupported_elements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_aria_unsupported_elements, root, abs_path, jaue_check, mut stats)
}
