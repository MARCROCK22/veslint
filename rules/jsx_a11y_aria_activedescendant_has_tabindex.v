module rules

// Port of the `jsx-a11y/aria-activedescendant-has-tabindex` rule of eslint-plugin-jsx-a11y 6.10.2:
// an element with `aria-activedescendant` can have the focus.

const jaad_message = 'An element that manages focus with `aria-activedescendant` must have a tabindex'

fn jaad_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	if !jau_get_prop(t, attributes, 'aria-activedescendant').found {
		return
	}
	tag := c.jxa_tag(mut r, node)!
	if tag !in jxt_dom {
		return
	}
	tab_index := c.jxa_tab_index(t, jau_get_prop(t, attributes, 'tabIndex'))!
	if c.jxa_is_interactive_element(t, tag, attributes)! && tab_index.kind == .undefined_ {
		return
	}
	if !jxa_at_least(tab_index, -1)! {
		c.jxa_report(mut r, node, jaad_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_aria_activedescendant_has_tabindex(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_aria_activedescendant_has_tabindex, root, abs_path, jaad_check, mut stats)
}
