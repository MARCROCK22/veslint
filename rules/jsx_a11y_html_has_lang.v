module rules

// Port of the `jsx-a11y/html-has-lang` rule of eslint-plugin-jsx-a11y 6.10.2: `<html>` has the
// attribute `lang`.

const jhhl_message = '<html> elements must have the lang prop.'

fn jhhl_check(mut c Checker, mut r JxaRule, node int) ! {
	typ := c.jxa_type(mut r, node)!
	if stv_to_boolean(typ) && !jau_is_string(typ, 'html') {
		return
	}
	lang := c.jau_prop_value(r.t, jau_get_prop(r.t, jau_attributes(r.t, node), 'lang'))!
	if !stv_to_boolean(lang) {
		c.jxa_report(mut r, node, jhhl_message)
	}
}

fn (mut c Checker) lint_jsx_a11y_html_has_lang(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_html_has_lang, root, abs_path, jhhl_check, mut stats)
}
