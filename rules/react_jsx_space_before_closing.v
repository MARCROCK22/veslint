module rules

import time

// Port of the `react/jsx-space-before-closing` rule of eslint-plugin-react 7.37.5 (deprecated: it is an
// option of jsx-tag-spacing): the space before the `/>` of an element.

const rjsb_messages = {
	'noSpaceBeforeClose':   'A space is forbidden before closing bracket'
	'needSpaceBeforeClose': 'A space is required before closing bracket'
}

fn (mut c Checker) lint_react_jsx_space_before_closing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	always := rea_first_text(c.rule_options(react_jsx_space_before_closing), 'always') == 'always'
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element
			|| !(t.flag(node, .self_closing) or { false }) {
			continue
		}
		stats.checked++
		left := t.nodes[rea_before_closing_bracket(t, node)].end
		// The `/`, or the `<` of the type arguments of an element without attributes.
		slash := f.tokens.after(left, false) or { continue }
		if rea_line_of(t, left) != rea_line_of(t, slash.start) {
			continue
		}
		spaced := f.tokens.is_space_between(left, slash.start)
		if spaced == always {
			continue
		}
		findings << Finding{
			stmt:       rea_point(slash.start)
			message_id: if always { 'needSpaceBeforeClose' } else { 'noSpaceBeforeClose' }
			has_fix:    true
			fix:        Fix{
				start: if always {
					slash.start
				} else if previous := f.tokens.before(slash.start, false) {
					previous.end
				} else {
					left
				}
				end:   slash.start
				text:  if always { ' ' } else { '' }
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
