module rules

import time

// Port of the `react/prefer-exact-props` rule of eslint-plugin-react 7.37.5: the propTypes are given
// through one of the functions of the setting propWrapperFunctions that are `exact`. Its check of
// the object types of Flow has no place in TypeScript.

const rpep_messages = {
	'propTypes': 'Component propTypes should be exact by using {{exactPropWrappers}}.'
}

// rpep_is_loose: an object with properties, or a call of a function that does not make it exact.
fn (f &ReaFile) rpep_is_loose(node int, wrappers []ReaPropWrapper) bool {
	return match rea_typ(f.t, node) {
		.object_expression {
			(f.t.list(node, .properties) or { []int{} }).len > 0
		}
		.call_expression {
			!rea_is_prop_wrapper(wrappers, f.text(rh_child(f.t, node, .callee)))
		}
		else {
			false
		}
	}
}

fn (mut c Checker) lint_react_prefer_exact_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	f := c.rea_file(root, abs_path) or { return [] }
	wrappers := f.prop_wrappers.filter(it.exact)
	if wrappers.len == 0 {
		return []
	}
	sw := time.new_stopwatch()
	t := f.t
	wrapper_names := wrappers.map(if it.object != '' && it.property != '' {
		"'${it.object}.${it.property}'"
	} else {
		"'${it.property}'"
	}).join(', ')
	text := if wrappers.len > 1 { 'one of ${wrapper_names}' } else { wrapper_names }
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || rea_typ(t, node) !in [.property_definition, .member_expression]
			|| !rea_is_prop_types(t, node) {
			continue
		}
		stats.checked++
		mut value := rh_child(t, node, .value)
		if rea_typ(t, node) == .member_expression {
			value = rh_child(t, t.nodes[node].parent, .right)
			if value < 0 {
				// ESLint throws a TypeError.
				return []
			}
			if rea_typ(t, value) == .identifier {
				value = f.value_of_variable(node, rh_name(t, value))
			}
		}
		if value >= 0 && f.rpep_is_loose(value, wrappers) {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'propTypes'
				data:       {
					'exactPropWrappers': text
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
