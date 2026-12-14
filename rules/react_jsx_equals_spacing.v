module rules

import time

// Port of the `react/jsx-equals-spacing` rule of eslint-plugin-react 7.37.5: the spaces around the `=`
// of an attribute.

const rjes_messages = {
	'noSpaceBefore':   "There should be no space before '='"
	'noSpaceAfter':    "There should be no space after '='"
	'needSpaceBefore': "A space is required before '='"
	'needSpaceAfter':  "A space is required after '='"
}

fn (mut c Checker) lint_react_jsx_equals_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	always := rea_first_text(c.rule_options(react_jsx_equals_spacing), 'never') == 'always'
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		value := rh_child(t, node, .value)
		if value < 0 {
			continue
		}
		stats.checked++
		name_end := t.nodes[rh_child(t, node, .name)].end
		value_start := t.nodes[value].start
		equal := f.tokens.after(name_end, false) or { continue }
		spaced_before := f.tokens.is_space_between(name_end, equal.start)
		spaced_after := f.tokens.is_space_between(equal.end, value_start)
		if spaced_before != always {
			findings << Finding{
				stmt:       rea_point(equal.start)
				message_id: if always { 'needSpaceBefore' } else { 'noSpaceBefore' }
				has_fix:    true
				fix:        Fix{
					start: if always { equal.start } else { name_end }
					end:   equal.start
					text:  if always { ' ' } else { '' }
				}
			}
		}
		if spaced_after != always {
			findings << Finding{
				stmt:       rea_point(equal.start)
				message_id: if always { 'needSpaceAfter' } else { 'noSpaceAfter' }
				has_fix:    true
				fix:        Fix{
					start: equal.end
					end:   if always { equal.end } else { value_start }
					text:  if always { ' ' } else { '' }
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
