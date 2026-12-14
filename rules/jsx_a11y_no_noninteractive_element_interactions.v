module rules

// Port of the `jsx-a11y/no-noninteractive-element-interactions` rule of eslint-plugin-jsx-a11y
// 6.10.2: an element that is not interactive has no events of the mouse or the keyboard.

const jnei_message = 'Non-interactive elements should not be assigned mouse or keyboard event listeners.'

fn jnei_default_handlers() []string {
	mut out := jxa_focus_handlers.clone()
	out << jxa_image_handlers
	out << jxa_keyboard_handlers
	out << jxa_mouse_handlers
	return out
}

fn jnei_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	mut attributes := jau_attributes(t, node)
	tag := c.jxa_tag(mut r, node)!
	// The option of an element is the attributes to leave out of it.
	if tag in r.options {
		ignored := r.jxa_list(tag)
		attributes = attributes.filter(t.typ(it) == .jsx_attribute
			&& jau_prop_name(t, it) !in ignored)
	}
	handlers := if 'handlers' in r.options {
		r.jxa_list('handlers')
	} else {
		jnei_default_handlers()
	}
	has_handlers := c.jxa_has_handler(t, attributes, handlers)!
	if tag !in jxt_dom || !has_handlers || jxa_is_content_editable(t, attributes)
		|| c.jxa_is_hidden(t, js_any_text(tag), attributes)!
		|| c.jxa_is_presentation_role(t, attributes)!
		|| c.jxa_is_interactive_element(t, tag, attributes)!
		|| c.jxa_is_interactive_role(t, attributes)!
		|| (!c.jxa_is_non_interactive_element(t, tag, attributes)!
			&& !c.jxa_is_non_interactive_role(t, tag, attributes)!)
		|| c.jxa_is_abstract_role(t, tag, attributes)! {
		return
	}
	c.jxa_report(mut r, node, jnei_message)
}

fn (mut c Checker) lint_jsx_a11y_no_noninteractive_element_interactions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_noninteractive_element_interactions, root, abs_path, jnei_check, mut stats)
}
