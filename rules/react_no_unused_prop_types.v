module rules

import json2
import time

// Port of the `react/no-unused-prop-types` rule of eslint-plugin-react 7.37.5: the props declared are
// used.

const rnup_messages = {
	'unusedPropType': "'{{name}}' PropType is defined but prop is never used"
}

struct RnupOptions {
	ignore            []string
	custom_validators []string
	skip_shape_props  bool
}

fn rnup_check_options(options []json2.Any) ! {
	rnup_options(options)!
}

fn rnup_options(options []json2.Any) !RnupOptions {
	o := option_object(react_no_unused_prop_types, options, ['ignore', 'customValidators',
		'skipShapeProps'])!
	return RnupOptions{
		ignore:            o.string_list('ignore')!
		custom_validators: o.string_list('customValidators')!
		skip_shape_props:  'skipShapeProps' !in o.values || o.bool_value('skipShapeProps')!
	}
}

// rnup_unused adds to `unused` the props that are not used, and those in them.
fn (d &ReaDetect) rnup_unused(component &ReaComponent, props []&ReaProp, options RnupOptions, mut unused []&ReaProp) {
	t := d.t
	for prop in props {
		nested := prop.typ in ['shape', 'exact']
		if nested && options.skip_shape_props {
			continue
		}
		if prop.node >= 0 {
			annotation := rh_child(t, rh_child(t, prop.node, .type_annotation), .type_annotation)
			if rh_is(t, annotation, .ts_never_keyword) {
				continue
			}
			if prop.full_name !in options.ignore && (component.used == unsafe { nil }
				|| !component.used.items.any(nested || prop.name == '__ANY_KEY__'
					|| it.name == prop.name)) {
				unused << prop
			}
		}
		if prop.children != unsafe { nil } {
			d.rnup_unused(component, prop.children.values(), options, mut unused)
		}
		d.rnup_unused(component, prop.members, options, mut unused)
	}
}

fn (mut c Checker) lint_react_no_unused_prop_types(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := rnup_options(c.rule_options(react_no_unused_prop_types))!
	mut d := c.rea_detected(root, abs_path, options.custom_validators) or { return [] }
	sw := time.new_stopwatch()
	t := d.t
	mut findings := []Finding{}
	for component in d.list() {
		stats.checked++
		if component.ignore_unused || component.declared == unsafe { nil } {
			continue
		}
		mut unused := []&ReaProp{}
		d.rnup_unused(component, component.declared.values(), options, mut unused)
		for prop in unused {
			key := rh_child(t, prop.node, .key)
			findings << Finding{
				stmt:       c.es_tree_position(t, if key >= 0 { key } else { prop.node })
				message_id: 'unusedPropType'
				data:       {
					'name': prop.full_name
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
