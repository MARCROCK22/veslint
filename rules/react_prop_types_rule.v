module rules

import json2
import time

// Port of the `react/prop-types` rule of eslint-plugin-react 7.37.5: the props a component uses are
// declared.

const rpty_messages = {
	'missingPropType': "'{{name}}' is missing in props validation"
}

struct RptyOptions {
	ignore            []string
	custom_validators []string
	skip_undeclared   bool
}

fn rpty_check_options(options []json2.Any) ! {
	rpty_options(options)!
}

fn rpty_options(options []json2.Any) !RptyOptions {
	o := option_object(react_prop_types, options, ['ignore', 'customValidators', 'skipUndeclared'])!
	return RptyOptions{
		ignore:            o.string_list('ignore')!
		custom_validators: o.string_list('customValidators')!
		skip_undeclared:   o.bool_value('skipUndeclared')!
	}
}

fn (o RptyOptions) must_validate(component &ReaComponent) bool {
	return component.used != unsafe { nil } && !component.ignore_props
		&& !(o.skip_undeclared && component.declared == unsafe { nil })
}

// rpty_is_declared is internalIsDeclaredInComponent: `props` (nil for undefined) have the path
// `names`.
fn rpty_is_declared(props &ReaProps, names []string) bool {
	mut declared := unsafe { props }
	for i, key in names {
		if declared == unsafe { nil } {
			return key == '__COMPUTED_PROP__'
		}
		prop := declared.items[key] or {
			if key in rea_object_members {
				// a function of Object.prototype, with nothing declared in it
				declared = unsafe { nil }
				continue
			}
			declared.items['__ANY_KEY__'] or { return key == '__COMPUTED_PROP__' }
		}
		if prop.typ == '' {
			return true
		}
		if prop.typ == 'union' {
			// accept everything at the last key, else check all of the types
			return i + 1 >= names.len || prop.members.any(rpty_is_declared(&ReaProps{
				items: {
					key: it
				}
			}, names[i..]))
		}
		declared = prop.children
	}
	return true
}

// rpty_is_declared_in is isDeclaredInComponent: in the component or one around it.
fn (d &ReaDetect) rpty_is_declared_in(from int, names []string) bool {
	mut node := from
	for node >= 0 {
		if component := d.get(node) {
			if component.confidence >= 2 {
				declared := if component.declared == unsafe { nil } {
					&ReaProps{}
				} else {
					component.declared
				}
				if rpty_is_declared(declared, names) {
					return true
				}
			}
		}
		node = d.t.nodes[node].parent
	}
	return false
}

fn (mut c Checker) lint_react_prop_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rpty_options(c.rule_options(react_prop_types))!
	mut d := c.rea_detected(root, abs_path, options.custom_validators) or { return [] }
	sw := time.new_stopwatch()
	t := d.t
	mut findings := []Finding{}
	list := d.list()
	for component in list {
		stats.checked++
		if !options.must_validate(component) {
			continue
		}
		arguments := t.list(component.node, .arguments) or { []int{} }
		if rh_name(t, rh_child(t, component.node, .callee)) == 'memo' && arguments.len > 0
			&& rh_name(t, rh_child(t, arguments[0], .callee)) == 'forwardRef' {
			start := t.nodes[arguments[0]].start
			inner := list.filter(t.nodes[it.node].start == start)
			if inner.len == 0 {
				return []
			}
			if inner[0].ignore_props || options.must_validate(inner[0]) {
				continue
			}
		}
		for used in component.used.items {
			if used.all_names[0] in options.ignore
				|| d.rpty_is_declared_in(component.node, used.all_names) {
				continue
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, used.node)
				message_id: 'missingPropType'
				data:       {
					'name': used.all_names.join('.').replace('.__COMPUTED_PROP__', '[]')
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
