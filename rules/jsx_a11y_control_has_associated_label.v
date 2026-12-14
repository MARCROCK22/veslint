module rules

// Port of the `jsx-a11y/control-has-associated-label` rule of eslint-plugin-jsx-a11y 6.10.2: an
// interactive element has a text.

const jcal_message = 'A control must be associated with a text label.'

fn jcal_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	element := t.nodes[node].parent
	typ := c.jxa_type(mut r, node)!
	tag := jau_string(typ) or { '' }
	attributes := jau_attributes(t, node)
	role := c.jxa_role(t, attributes)!
	if tag == 'link' || (typ.kind == .string_ && tag in r.jxa_list('ignoreElements'))
		|| r.jxa_list('ignoreRoles').any(jau_is_string(role, it)) {
		return
	}
	is_hidden := c.jxa_is_hidden(t, typ, attributes)!
	is_interactive := c.jxa_is_interactive_element(t, tag, attributes)!
	has_interactive_role := c.jxa_is_interactive_role(t, attributes)!
	if is_hidden {
		return
	}
	if !is_interactive && !(tag in jxt_dom && has_interactive_role)
		&& tag !in r.jxa_list('controlComponents') {
		return
	}
	if !c.jxa_may_have_label(mut r, element, r.jxa_list('labelAttributes'), r.jxa_depth(), 0)! {
		c.jxa_report(mut r, node, jcal_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_control_has_associated_label(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut r := c.jxa_rule(jsx_a11y_control_has_associated_label, root, abs_path) or { return [] }
	r.globs = rea_globs(r.jxa_list('controlComponents'))!
	return c.jxa_run(mut r, r.f.openings, jcal_check, mut stats)
}
