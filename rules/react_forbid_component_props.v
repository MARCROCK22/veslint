module rules

import json2
import time

// Port of the `react/forbid-component-props` rule of eslint-plugin-react 7.37.5: some props are not
// given to components.

const rfcp_messages = {
	'propIsForbidden': 'Prop "{{prop}}" is forbidden on Components'
	'error':           '{{message}}'
}

// RfcpProp is what the option says of a prop, or of those of a pattern.
struct RfcpProp {
	allowed             []string
	allowed_patterns    []ReaGlob
	disallowed          []string
	disallowed_patterns []ReaGlob
	message             string
	is_pattern          bool
	pattern             ReaGlob
}

fn rfcp_check_options(options []json2.Any) ! {
	rfcp_options(options)!
}

fn rfcp_options(options []json2.Any) !map[string]RfcpProp {
	o := if options.len > 0 && options[0] is map[string]json2.Any {
		options[0].as_map()
	} else {
		map[string]json2.Any{}
	}
	forbid := o['forbid'] or {
		return {
			'className': RfcpProp{}
			'style':     RfcpProp{}
		}
	}
	if forbid !is []json2.Any {
		return error('option `forbid` of `${react_forbid_component_props}` must be a list')
	}
	mut out := map[string]RfcpProp{}
	for item in forbid.as_array() {
		if item is string {
			out[item] = RfcpProp{}
			continue
		}
		given := option_object(react_forbid_component_props, [item], ['propName', 'propNamePattern',
			'allowedFor', 'allowedForPatterns', 'disallowedFor', 'disallowedForPatterns', 'message'])!
		name := rea_json_string(given.values['propName'] or { json2.Any('') })
		pattern := rea_json_string(given.values['propNamePattern'] or { json2.Any('') })
		out[if name != '' { name } else { pattern }] = RfcpProp{
			allowed:             given.string_list('allowedFor')!
			allowed_patterns:    rea_globs(given.string_list('allowedForPatterns')!)!
			disallowed:          given.string_list('disallowedFor')!
			disallowed_patterns: rea_globs(given.string_list('disallowedForPatterns')!)!
			message:             rea_json_string(given.values['message'] or { json2.Any('') })
			is_pattern:          pattern != ''
			pattern:             new_rea_glob(if name != '' { name } else { pattern })!
		}
	}
	return out
}

// rfcp_is_forbidden_for tells whether the option forbids the prop in a tag.
fn (p RfcpProp) rfcp_is_forbidden_for(tag string) bool {
	if p.disallowed.len > 0 || p.disallowed_patterns.len > 0 {
		return tag in p.disallowed || p.disallowed_patterns.any(it.matches(tag))
	}
	return tag !in p.allowed && !p.allowed_patterns.any(it.matches(tag))
}

fn (mut c Checker) lint_react_forbid_component_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	forbid := rfcp_options(c.rule_options(react_forbid_component_props))!
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut patterns := []RfcpProp{}
	for _, entry in forbid {
		if entry.is_pattern {
			patterns << entry
		}
	}
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || rea_typ(t, node) != .jsx_attribute {
			continue
		}
		stats.checked++
		element := rh_child(t, t.nodes[node].parent, .name)
		mut tag := rh_name(t, element)
		mut name := tag
		if rea_typ(t, element) == .jsx_member_expression {
			name = rh_name(t, rh_child(t, element, .property))
			tag = '${rea_name_or_undefined(t, rh_child(t, element, .object))}.${name}'
		}
		if rea_starts_lower(name) {
			continue
		}
		attribute := rh_child(t, node, .name)
		if rea_typ(t, attribute) == .jsx_namespaced_name {
			// No name is equal to its `name`, which is a node, and minimatch throws with it.
			if patterns.any(!it.pattern.comment) {
				return []
			}
			continue
		}
		prop := rh_name(t, attribute)
		mut found := forbid[prop] or { RfcpProp{} }
		if prop !in forbid {
			matching := patterns.filter(it.pattern.matches(prop))
			if matching.len == 0 {
				continue
			}
			found = matching[0]
		}
		if rea_typ(t, element) == .jsx_namespaced_name
			&& (if found.disallowed.len > 0 {
				found.disallowed_patterns
			} else if found.disallowed_patterns.len > 0 {
				found.disallowed_patterns
			} else {
				found.allowed_patterns
			}).any(!it.comment) {
			return []
		}
		if !found.rfcp_is_forbidden_for(tag) {
			continue
		}
		data := {
			'prop': prop
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: if found.message != '' { 'error' } else { 'propIsForbidden' }
			data:       if found.message != '' {
				{
					'message': interpolate(found.message, data)
				}
			} else {
				data
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
