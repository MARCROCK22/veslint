module rules

import json2
import time

// Port of the `react/no-multi-comp` rule of eslint-plugin-react 7.37.5: a file has one component.

const rnmc_messages = {
	'onlyOneComponent': 'Declare only one React component per file'
}

fn rnmc_check_options(options []json2.Any) ! {
	rnmc_ignore_stateless(options)!
}

fn rnmc_ignore_stateless(options []json2.Any) !bool {
	o := option_object(react_no_multi_comp, options, ['ignoreStateless'])!
	return o.bool_value('ignoreStateless')
}

fn (mut c Checker) lint_react_no_multi_comp(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	ignore_stateless := rnmc_ignore_stateless(c.rule_options(react_no_multi_comp))!
	mut d := c.rea_detected(root, abs_path, []) or { return [] }
	sw := time.new_stopwatch()
	t := d.t
	mut findings := []Finding{}
	mut found := false
	for component in d.list() {
		stats.checked++
		if ignore_stateless && (rea_is_function_type(rea_typ(t, component.node))
			|| d.is_wrapper(component.node)) {
			continue
		}
		if found {
			findings << Finding{
				stmt:       c.es_tree_position(t, component.node)
				message_id: 'onlyOneComponent'
			}
		}
		found = true
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
