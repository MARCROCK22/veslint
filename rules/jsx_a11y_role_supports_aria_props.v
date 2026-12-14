module rules

// Port of the `jsx-a11y/role-supports-aria-props` rule of eslint-plugin-jsx-a11y 6.10.2: the role of
// an element takes its `aria-*` attributes.

fn jrsa_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	tag := c.jxa_tag(mut r, node)!
	prop := jau_get_prop(t, attributes, 'role')
	name := if prop.found {
		jau_string(c.jau_literal_prop_value(t, prop)!) or { return }
	} else {
		c.jxa_implicit_role(t, tag, attributes)!
	}
	role := jxt_roles[name] or { return }
	for attribute in attributes {
		if t.typ(attribute) != .jsx_attribute
			|| jxa_is_nullish(c.jau_prop_value(t, jau_attribute(t, attribute))!) {
			continue
		}
		attribute_name := jau_prop_name(t, attribute)
		for i, aria in jxt_aria {
			if aria.name == attribute_name && role.supports & (u64(1) << i) == 0 {
				implicit := if prop.found {
					''
				} else {
					' This role is implicit on the element ${tag}.'
				}
				c.jxa_report(mut r, node, 'The attribute ${attribute_name} is not supported by the role ${name}.${implicit}')
			}
		}
	}
}

fn (mut c Checker) lint_jsx_a11y_role_supports_aria_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_role_supports_aria_props, root, abs_path, jrsa_check, mut stats)
}
