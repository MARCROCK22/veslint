module rules

import time

// Port of the `react/no-find-dom-node` rule of eslint-plugin-react 7.37.5: `findDOMNode` is not called.

const rnfd_messages = {
	'noFindDOMNode': 'Do not use findDOMNode. It doesn’t work with function components and is deprecated in StrictMode. See https://reactjs.org/docs/react-dom.html#finddomnode'
}

fn (mut c Checker) lint_react_no_find_dom_node(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || rea_typ(t, step.node) != .call_expression {
			continue
		}
		stats.checked++
		callee := rh_child(t, step.node, .callee)
		if rh_name(t, callee) == 'findDOMNode'
			|| rh_name(t, rh_child(t, callee, .property)) == 'findDOMNode' {
			findings << Finding{
				stmt:       c.es_tree_position(t, callee)
				message_id: 'noFindDOMNode'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
