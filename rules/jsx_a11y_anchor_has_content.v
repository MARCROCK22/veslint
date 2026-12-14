module rules

// Port of the `jsx-a11y/anchor-has-content` rule of eslint-plugin-jsx-a11y 6.10.2: a link has
// something a screen reader can read.

const jahc_message = 'Anchors must have content and the content must be accessible by a screen reader.'

fn jahc_check(mut c Checker, mut r JxaRule, node int) ! {
	tag := c.jxa_tag(mut r, node)!
	if tag != 'a' && tag !in r.jxa_list('components') {
		return
	}
	if c.jxa_has_accessible_child(r.t, r.t.nodes[node].parent, r.f.settings)!
		|| jau_has_any_prop(r.t, jau_attributes(r.t, node), ['title', 'aria-label']) {
		return
	}
	c.jxa_report(mut r, node, jahc_message)
}

fn (mut c Checker) lint_jsx_a11y_anchor_has_content(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_anchor_has_content, root, abs_path, jahc_check, mut stats)
}
