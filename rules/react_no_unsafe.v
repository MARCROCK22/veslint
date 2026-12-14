module rules

import json2
import time

// Port of the `react/no-unsafe` rule of eslint-plugin-react 7.37.5: a component has no `UNSAFE_` life
// cycle method.

const rnsf_messages = {
	'unsafeMethod': '{{method}} is unsafe for use in async rendering. Update the component to use {{newMethod}} instead. {{details}}'
}

const rnsf_methods = {
	'UNSAFE_componentWillMount':        'componentDidMount'
	'UNSAFE_componentWillReceiveProps': 'getDerivedStateFromProps'
	'UNSAFE_componentWillUpdate':       'componentDidUpdate'
}

fn rnsf_check_options(options []json2.Any) ! {
	option_object(react_no_unsafe, options, ['checkAliases'])!.bool_value('checkAliases')!
}

fn (mut c Checker) lint_react_no_unsafe(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_no_unsafe)
	aliases := option_object(react_no_unsafe, options, ['checkAliases'])!.bool_value('checkAliases')!
	f := c.rea_file(root, abs_path) or { return [] }
	if !f.version_at_least(16, 3, 0) {
		return []
	}
	sw := time.new_stopwatch()
	t := f.t
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave
			|| rea_typ(t, node) !in [.class_declaration, .class_expression, .object_expression] {
			continue
		}
		stats.checked++
		if !f.is_es5_component(node) && !f.is_es6_component(node) {
			continue
		}
		mut first := map[string]int{}
		for property in rea_component_properties(t, node) {
			method := rea_property_name(t, property)
			name := if aliases && !method.starts_with('UNSAFE_') {
				'UNSAFE_${method}'
			} else {
				method
			}
			new_method := rnsf_methods[name] or { continue }
			if method !in first {
				first[method] = property
			}
			// A method that is there twice is reported twice, at the first one.
			findings << Finding{
				stmt:       c.es_tree_position(t, first[method])
				message_id: 'unsafeMethod'
				data:       {
					'method':    method
					'newMethod': new_method
					'details':   'See https://reactjs.org/blog/2018/03/27/update-on-async-rendering.html.'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
