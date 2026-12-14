module rules

// Port of the `jsx-a11y/interactive-supports-focus` rule of eslint-plugin-jsx-a11y 6.10.2: an element
// with an interactive role and events can have the focus.

fn jisf_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	tag := c.jxa_tag(mut r, node)!
	has_handlers := jau_has_any_prop(t, attributes, jxa_mouse_handlers)
		|| jau_has_any_prop(t, attributes, jxa_keyboard_handlers)
	tab_index := c.jxa_tab_index(t, jau_get_prop(t, attributes, 'tabIndex'))!
	if tag !in jxt_dom || !has_handlers || c.jxa_is_disabled(t, attributes)!
		|| c.jxa_is_hidden(t, js_any_text(tag), attributes)!
		|| c.jxa_is_presentation_role(t, attributes)!
		|| !c.jxa_is_interactive_role(t, attributes)!
		|| c.jxa_is_interactive_element(t, tag, attributes)!
		|| c.jxa_is_non_interactive_element(t, tag, attributes)!
		|| c.jxa_is_non_interactive_role(t, tag, attributes)! || tab_index.kind != .undefined_ {
		return
	}
	role := c.jxa_role(t, attributes)!
	ability := if role.kind == .string_ && jau_string(role) or { '' } in r.jxa_list('tabbable') {
		'tabbable'
	} else {
		'focusable'
	}
	c.jxa_report(mut r, node, "Elements with the '${jxa_text(role)!}' interactive role must be ${ability}.")
}

fn (mut c Checker) lint_jsx_a11y_interactive_supports_focus(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_interactive_supports_focus, root, abs_path, jisf_check, mut stats)
}
