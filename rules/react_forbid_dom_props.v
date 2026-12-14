module rules

import json2
import time

// Port of the `react/forbid-dom-props` rule of eslint-plugin-react 7.37.5: some props are not given to
// the elements of the DOM.

const rfdp_messages = {
	'propIsForbidden': 'Prop "{{prop}}" is forbidden on DOM Nodes'
	'error':           '{{message}}'
}

struct RfdpProp {
	any        bool // in any element
	disallowed []string
	message    string
}

fn (mut c Checker) lint_react_forbid_dom_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	list := rea_options(c.rule_options(react_forbid_dom_props))['forbid'] or {
		json2.Any([]json2.Any{})
	}
	mut forbid := map[string]RfdpProp{}
	for item in list.as_array() {
		if item is string {
			forbid[item] = RfdpProp{
				any: true
			}
			continue
		}
		entry := item.as_map()
		// An entry without a name is the one of no prop.
		name := entry['propName'] or { continue }
		forbid[rea_json_string(name)] = RfdpProp{
			any:        'disallowedFor' !in entry
			disallowed: jau_json_strings(entry['disallowedFor'] or { json2.Any(json2.null) })
			message:    rea_json_string(entry['message'] or { json2.Any('') })
		}
	}
	if forbid.len == 0 {
		return []
	}
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		tag := rh_name(t, rh_child(t, t.nodes[node].parent, .name))
		prop := rh_name(t, rh_child(t, node, .name))
		if prop == '' || !rea_starts_lower(tag) {
			continue
		}
		entry := forbid[prop] or { continue }
		if !entry.any && tag !in entry.disallowed {
			continue
		}
		data := {
			'prop': prop
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if entry.message != '' { 'error' } else { 'propIsForbidden' }
			data:       if entry.message != '' {
				{
					'message': interpolate(entry.message, data)
				}
			} else {
				data
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
