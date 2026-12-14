module rules

// Port of the `jsx-a11y/heading-has-content` rule of eslint-plugin-jsx-a11y 6.10.2: a heading has
// something a screen reader can read.

const jhhc_message = 'Headings must have content and the content must be accessible by a screen reader.'

fn jhhc_check(mut c Checker, mut r JxaRule, node int) ! {
	tag := c.jxa_tag(mut r, node)!
	if tag !in ['h1', 'h2', 'h3', 'h4', 'h5', 'h6'] && tag !in r.jxa_list('components') {
		return
	}
	if c.jxa_has_accessible_child(r.t, r.t.nodes[node].parent, r.f.settings)!
		|| c.jxa_is_hidden(r.t, js_any_text(tag), jau_attributes(r.t, node))! {
		return
	}
	c.jxa_report(mut r, node, jhhc_message)
}

fn (mut c Checker) lint_jsx_a11y_heading_has_content(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_heading_has_content, root, abs_path, jhhc_check, mut stats)
}
