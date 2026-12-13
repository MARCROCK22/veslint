module rules

import estree
import time

// Port of the `react/no-direct-mutation-state` rule of eslint-plugin-react 7.37.5: `this.state` is
// only assigned in the constructor.

const rndm_messages = {
	'noDirectMutation': 'Do not mutate state directly. Use setState().'
}

@[heap]
struct RndmMutations {
mut:
	nodes []int
}

// rndm_outer_member is getOuterMemberExpression.
fn rndm_outer_member(t &estree.EsTree, start int) int {
	mut node := start
	for rh_child(t, rh_child(t, node, .object), .property) >= 0 {
		node = rh_child(t, node, .object)
	}
	return node
}

fn (mut c Checker) lint_react_no_direct_mutation_state(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	mut mutations := map[int]&RndmMutations{}
	mut d := new_rea_detect(f, [])
	for step in t.steps() {
		d.step(step)
		node := step.node
		match rea_typ(t, node) {
			.method_definition {
				if t.string_of(node, .kind) or { '' } == 'constructor' {
					d.mark(node, 'inConstructor', !step.leave)
				}
			}
			.call_expression {
				d.mark(node, 'inCallExpression', !step.leave)
			}
			.assignment_expression, .update_expression {
				if step.leave {
					continue
				}
				stats.checked++
				component := d.get(d.parent_component(node)) or { continue }
				if component.marks['inConstructor'] && !component.marks['inCallExpression'] {
					continue
				}
				mut mutated := -1
				if rea_typ(t, node) == .assignment_expression {
					left := rh_child(t, node, .left)
					if rh_child(t, left, .object) >= 0
						&& rea_is_this_member(t, rndm_outer_member(t, left), 'state') {
						mutated = rh_child(t, left, .object)
					}
				} else {
					argument := rh_child(t, node, .argument)
					item := rndm_outer_member(t, argument)
					if rea_typ(t, argument) == .member_expression && rea_is_this_member(t, item, 'state') {
						mutated = item
					}
				}
				if mutated < 0 {
					continue
				}
				mut list := mutations[component.index] or { &RndmMutations{} }
				list.nodes << mutated
				if target := d.closest(node) {
					mutations[target.index] = list
				}
			}
			else {}
		}
	}
	if d.failed {
		return []
	}
	mut findings := []Finding{}
	for component in d.list() {
		list := mutations[component.index] or { continue }
		for node in list.nodes {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'noDirectMutation'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
