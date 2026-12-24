module rules

import json2
import time

// Port of the `@stylistic/jsx-equals-spacing` rule of @stylistic/eslint-plugin 6.1.1, with its option
// (`always` or `never`) and its fixes: the spaces around the `=` of an attribute.

const sjes_messages = {
	'noSpaceBefore':   "There should be no space before '='"
	'noSpaceAfter':    "There should be no space after '='"
	'needSpaceBefore': "A space is required before '='"
	'needSpaceAfter':  "A space is required after '='"
}

// sjes_always tells whether the option is `always`.
fn sjes_always(options []json2.Any) !bool {
	return sty_option_string(options, 0, 'never') == 'always'
}

fn (mut c Checker) lint_stylistic_jsx_equals_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	always := sjes_always(c.rule_options(stylistic_jsx_equals_spacing))!
	f := c.sjx_file(root, abs_path) or { return [] }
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
		name_end := f.end(rh_child(t, node, .name))
		value_start := f.start(value)
		equal := f.tokens.after(name_end, false) or { continue }
		if f.tokens.is_space_between(name_end, equal.start) != always {
			findings << Finding{
				stmt:       rea_point(equal.start)
				message_id: if always { 'needSpaceBefore' } else { 'noSpaceBefore' }
				has_fix:    true
				fix:        if always {
					fix_replace_range(equal.start, equal.start, ' ')
				} else {
					fix_replace_range(name_end, equal.start, '')
				}
			}
		}
		if f.tokens.is_space_between(equal.end, value_start) != always {
			findings << Finding{
				stmt:       rea_point(equal.start)
				message_id: if always { 'needSpaceAfter' } else { 'noSpaceAfter' }
				has_fix:    true
				fix:        if always {
					fix_replace_range(equal.end, equal.end, ' ')
				} else {
					fix_replace_range(equal.end, value_start, '')
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
