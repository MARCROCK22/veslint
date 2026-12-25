module rules

import time

// Port of the `unicorn/no-this-outside-of-class` rule of eslint-plugin-unicorn 81.0.2: `this` that no
// class (or explicit `this` parameter) binds.

const unthis_messages = {
	'no-this-outside-of-class': 'Do not use `this` outside of classes.'
}

fn (mut c Checker) lint_unicorn_no_this_outside_of_class(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .this_expression {
			continue
		}
		stats.checked++
		// `typeof this` in a type has no value at run time.
		if unc_is_in_type_query(t, node) || unc_class_or_explicit_this_binding(t, node) >= 0 {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-this-outside-of-class'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
