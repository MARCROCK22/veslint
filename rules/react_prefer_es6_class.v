module rules

import json2
import time

// Port of the `react/prefer-es6-class` rule of eslint-plugin-react 7.37.5: the components are classes,
// or they are made with `createReactClass`.

const rpec_messages = {
	'shouldUseES6Class':    'Component should use es6 class instead of createClass'
	'shouldUseCreateClass': 'Component should use createClass instead of es6 class'
}

fn rpec_check_options(options []json2.Any) ! {
	if options.len > 0 && (options[0] as string) !in ['always', 'never'] {
		return error('the option of `${react_prefer_es6_class}` must be one of: always, never')
	}
}

fn (mut c Checker) lint_react_prefer_es6_class(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_prefer_es6_class)
	rpec_check_options(options)!
	never := options.len > 0 && (options[0] as string) == 'never'
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in f.t.steps() {
		node := step.node
		if step.leave
			|| rea_typ(f.t, node) != (if never { .class_declaration } else { .object_expression }) {
			continue
		}
		stats.checked++
		if never && f.is_es6_component(node) {
			findings << Finding{
				stmt:       c.es_tree_position(f.t, node)
				message_id: 'shouldUseCreateClass'
			}
		} else if !never && f.is_es5_component(node) {
			findings << Finding{
				stmt:       c.es_tree_position(f.t, node)
				message_id: 'shouldUseES6Class'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
