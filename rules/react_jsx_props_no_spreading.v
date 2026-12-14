module rules

import time

// Port of the `react/jsx-props-no-spreading` rule of eslint-plugin-react 7.37.5: the props of an element
// are not spread.

const rjpn_messages = {
	'noSpreading': 'Prop spreading is forbidden'
}

fn (mut c Checker) lint_react_jsx_props_no_spreading(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := option_object_of(react_jsx_props_no_spreading, c.rule_options(react_jsx_props_no_spreading))
	ignore_html := rea_text_option(options.values, 'html', '') == 'ignore'
	ignore_custom := rea_text_option(options.values, 'custom', '') == 'ignore'
	ignore_explicit := rea_text_option(options.values, 'explicitSpread', '') == 'ignore'
	exceptions := options.string_list('exceptions')!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_spread_attribute {
			continue
		}
		stats.checked++
		name := rh_child(t, t.nodes[node].parent, .name)
		tag := if t.typ(name) == .jsx_member_expression {
			'${rea_name_or_undefined(t, rh_child(t, name, .object))}.${rh_name(t, rh_child(t, name, .property))}'
		} else {
			rh_name(t, name)
		}
		if tag != '' {
			// A tag like `a.b` is of both kinds.
			is_html := rea_starts_lower(tag)
			excepted := tag in exceptions
			if (is_html && ignore_html != excepted)
				|| ((!is_html || tag.contains('.')) && ignore_custom != excepted) {
				continue
			}
		}
		argument := rh_child(t, node, .argument)
		if ignore_explicit && rh_is(t, argument, .object_expression)
			&& (t.list(argument, .properties) or { []int{} }).all(t.typ(it) == .property) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'noSpreading'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
