module rules

import time

// Port of the `react/prefer-read-only-props` rule of eslint-plugin-react 7.37.5: the props declared
// with a type of TypeScript are `readonly`.

const rpro_messages = {
	'readOnlyProp': "Prop '{{name}}' should be read-only."
}

fn (mut c Checker) lint_react_prefer_read_only_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for component in c.rea_components(root, abs_path, []) or { return [] } {
		stats.checked++
		if component.declared == unsafe { nil } {
			continue
		}
		for name in component.declared.names() {
			prop := component.declared.items[name] or { continue }
			if !rh_is(t, prop.node, .ts_property_signature)
				|| (rh_child(t, prop.node, .type_annotation) >= 0
					&& t.flag(prop.node, .readonly) or { false }) {
				continue
			}
			start := t.nodes[prop.node].start
			findings << Finding{
				stmt:       c.es_tree_position(t, prop.node)
				message_id: 'readOnlyProp'
				data:       {
					'name': name
				}
				has_fix:    true
				fix:        Fix{
					start: start
					end:   start
					text:  'readonly '
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
