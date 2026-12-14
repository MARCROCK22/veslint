module rules

// Port of the `jsx-a11y/no-distracting-elements` rule of eslint-plugin-jsx-a11y 6.10.2: no
// `<marquee>` and no `<blink>`.

fn jnde_check(mut c Checker, mut r JxaRule, node int) ! {
	elements := if 'elements' in r.options { r.jxa_list('elements') } else { ['marquee', 'blink'] }
	tag := c.jxa_tag(mut r, node)!
	if tag != '' && tag in elements {
		c.jxa_report(mut r, node, 'Do not use <${tag}> elements as they can create visual accessibility issues and are deprecated.')
	}
}

fn (mut c Checker) lint_jsx_a11y_no_distracting_elements(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	return c.jxa_openings(jsx_a11y_no_distracting_elements, root, abs_path, jnde_check, mut stats)
}
