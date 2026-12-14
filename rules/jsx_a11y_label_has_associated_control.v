module rules

// Port of the `jsx-a11y/label-has-associated-control` rule of eslint-plugin-jsx-a11y 6.10.2: a label
// has a text and a control.

const jlac_controls = ['input', 'meter', 'output', 'progress', 'select', 'textarea']

fn jlac_check(mut c Checker, mut r JxaRule, node int) ! {
	tag := c.jxa_tag(mut r, node)!
	if tag != 'label' && tag !in r.jxa_list('labelComponents') {
		return
	}
	element := r.t.nodes[node].parent
	has_id := c.jxa_has_label_id(r, node)!
	depth := r.jxa_depth()
	mut has_control := false
	for glob in r.globs {
		if c.jxa_may_contain(mut r, element, glob, depth, 1)! {
			has_control = true
			break
		}
	}
	if !c.jxa_may_have_label(mut r, element, r.jxa_list('labelAttributes'), depth, 0)! {
		c.jxa_report(mut r, node, 'A form label must have accessible text.')
		return
	}
	is_valid := match rea_text_option(r.options, 'assert', 'either') {
		'htmlFor' { has_id }
		'nesting' { has_control }
		'both' { has_id && has_control }
		else { has_id || has_control }
	}
	if !is_valid {
		c.jxa_report(mut r, node, 'A form label must be associated with a control.')
	}
}

fn (mut c Checker) lint_jsx_a11y_label_has_associated_control(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut r := c.jxa_rule(jsx_a11y_label_has_associated_control, root, abs_path) or { return [] }
	r.globs = rea_globs(jlac_controls)!
	r.globs << rea_globs(r.jxa_list('controlComponents'))!
	return c.jxa_run(mut r, r.f.openings, jlac_check, mut stats)
}
