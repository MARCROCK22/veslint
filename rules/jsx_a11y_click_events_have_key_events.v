module rules

// Port of the `jsx-a11y/click-events-have-key-events` rule of eslint-plugin-jsx-a11y 6.10.2: what has
// an `onClick` also has an event of the keyboard.

const jcek_message = 'Visible, non-interactive elements with click handlers must have at least one keyboard listener.'

fn jcek_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	if !jau_get_prop(t, attributes, 'onclick').found {
		return
	}
	tag := c.jxa_tag(mut r, node)!
	if tag !in jxt_dom || c.jxa_is_hidden(t, js_any_text(tag), attributes)!
		|| c.jxa_is_presentation_role(t, attributes)!
		|| c.jxa_is_interactive_element(t, tag, attributes)!
		|| jau_has_any_prop(t, attributes, ['onkeydown', 'onkeyup', 'onkeypress']) {
		return
	}
	c.jxa_report(mut r, node, jcek_message)
}

fn (mut c Checker) lint_jsx_a11y_click_events_have_key_events(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_click_events_have_key_events, root, abs_path, jcek_check, mut stats)
}
