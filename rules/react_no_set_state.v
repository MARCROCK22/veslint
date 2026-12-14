module rules

import time

// Port of the `react/no-set-state` rule of eslint-plugin-react 7.37.5: `this.setState` is not used.

const rnss_messages = {
	'noSetState': 'Do not use setState'
}

@[heap]
struct ReaNodeList {
mut:
	nodes []int
}

// add_to_component pushes a node to the list the component of a node has in `lists`, by index, as
// the rules that keep one do: the list of a node without a component is a new one, which takes the
// place of the one of the component around it.
fn (d &ReaDetect) add_to_component(mut lists map[int]&ReaNodeList, component int, node int, value int) {
	mut list := &ReaNodeList{}
	if found := d.get(component) {
		list = lists[found.index] or { list }
	}
	list.nodes << value
	if target := d.closest(node) {
		lists[target.index] = list
	}
}

fn (mut c Checker) lint_react_no_set_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut usages := map[int]&ReaNodeList{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		if step.leave || rea_typ(t, node) != .call_expression {
			continue
		}
		stats.checked++
		callee := rh_child(t, node, .callee)
		if rea_is_this_member(t, callee, 'setState') {
			d.add_to_component(mut usages, d.parent_component(node), node, callee)
		}
	}
	if d.failed {
		return []
	}
	mut findings := []Finding{}
	for component in d.list() {
		list := usages[component.index] or { continue }
		for node in list.nodes {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'noSetState'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
