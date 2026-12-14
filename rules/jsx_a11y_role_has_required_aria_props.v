module rules

import estree

// Port of the `jsx-a11y/role-has-required-aria-props` rule of eslint-plugin-jsx-a11y 6.10.2: the
// attributes a role needs are there.

// jrhr_is_semantic is isSemanticRoleElement: the element with those attributes has the role, as
// `<input type="checkbox" role="switch">`.
fn (mut c Checker) jrhr_is_semantic(t &estree.EsTree, tag string, attributes []int) !bool {
	role := jau_string(c.jxa_role(t, attributes)!) or { return false }
	for element in jxt_semantic_elements {
		if element.element == tag && role in element.roles
			&& c.jxa_has_attributes(t, element.attributes, attributes)! {
			return true
		}
	}
	return false
}

fn jrhr_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	if jau_lower(jau_prop_name(t, node)) != 'role' {
		return
	}
	opening := t.nodes[node].parent
	tag := c.jxa_tag(mut r, opening)!
	if tag !in jxt_dom {
		return
	}
	value := c.jau_literal_prop_value(t, jau_attribute(t, node))!
	if jxa_is_nullish(value) {
		return
	}
	attributes := jau_attributes(t, opening)
	roles := jau_lower(jxa_text(value)!).split(' ')
	if c.jrhr_is_semantic(t, tag, attributes)! {
		return
	}
	for role in roles {
		required := jxt_roles[role] or { continue }.required
		if !required.all(jau_get_prop(t, attributes, it).found) {
			c.jxa_report(mut r, node, 'Elements with the ARIA role "${role}" must have the following attributes defined: ${required.join(',')}')
		}
	}
}

fn (mut c Checker) lint_jsx_a11y_role_has_required_aria_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_attributes(jsx_a11y_role_has_required_aria_props, root, abs_path, jrhr_check, mut stats)
}
