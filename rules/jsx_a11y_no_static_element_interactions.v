module rules

// Port of the `jsx-a11y/no-static-element-interactions` rule of eslint-plugin-jsx-a11y 6.10.2: an
// element without a meaning, as `<div>`, has a role when it has events.

const jnse_message = 'Avoid non-native interactive elements. If using native HTML is not possible, add an appropriate role and support for tabbing, mouse, keyboard, and touch inputs to an interactive content element.'

fn jnse_default_handlers() []string {
	mut out := jxa_focus_handlers.clone()
	out << jxa_keyboard_handlers
	out << jxa_mouse_handlers
	return out
}

fn jnse_check(mut c Checker, mut r JxaRule, node int) ! {
	t := r.t
	attributes := jau_attributes(t, node)
	tag := c.jxa_tag(mut r, node)!
	handlers := if 'handlers' in r.options {
		r.jxa_list('handlers')
	} else {
		jnse_default_handlers()
	}
	has_handlers := c.jxa_has_handler(t, attributes, handlers)!
	if tag !in jxt_dom || !has_handlers || c.jxa_is_hidden(t, js_any_text(tag), attributes)!
		|| c.jxa_is_presentation_role(t, attributes)!
		|| c.jxa_is_interactive_element(t, tag, attributes)!
		|| c.jxa_is_interactive_role(t, attributes)!
		|| c.jxa_is_non_interactive_element(t, tag, attributes)!
		|| c.jxa_is_non_interactive_role(t, tag, attributes)!
		|| c.jxa_is_abstract_role(t, tag, attributes)!
		|| (rea_flag(r.options, 'allowExpressionValues', false)
			&& jxa_is_non_literal(t, attributes, 'role')) {
		return
	}
	c.jxa_report(mut r, node, jnse_message)
}

fn (mut c Checker) lint_jsx_a11y_no_static_element_interactions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_static_element_interactions, root, abs_path, jnse_check, mut stats)
}
