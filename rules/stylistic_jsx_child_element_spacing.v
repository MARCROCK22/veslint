module rules

import time

// Port of the `@stylistic/jsx-child-element-spacing` rule of @stylistic/eslint-plugin 6.1.1 (no
// options): a line break between a text and an inline element, which renders no space. The inline
// elements are those of eslint-plugin-react's rule (rjce_inline).

const sjces_messages = {
	'spacingAfterPrev':  'Ambiguous spacing after previous element {{element}}'
	'spacingBeforeNext': 'Ambiguous spacing before next element {{element}}'
}

// A zero-width non-joiner makes the text boundary intentional and preserves adjacent spaces.
const sjces_non_joiner = '\u200c'

fn (mut c Checker) lint_stylistic_jsx_child_element_spacing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || !rea_is_jsx(t, node) {
			continue
		}
		stats.checked++
		children := rea_children(t, node)
		for i, child in children {
			if !rea_is_text(t, child) {
				continue
			}
			previous := if i > 0 { children[i - 1] } else { -1 }
			next := if i + 1 < children.len { children[i + 1] } else { -1 }
			if (previous < 0 && next < 0)
				|| (previous >= 0 && rea_element_name(t, previous) !in rjce_inline)
				|| (next >= 0 && rea_element_name(t, next) !in rjce_inline) {
				continue
			}
			text := rea_child_value(t, child)
			before := rea_leading_space(text)
			after := rea_trailing_space(text)
			if before.len == text.len {
				continue
			}
			if previous >= 0 && before.contains('\n')
				&& !text[before.len..].starts_with(sjces_non_joiner) {
				findings << Finding{
					stmt:       rea_point(t.nodes[previous].end)
					message_id: 'spacingAfterPrev'
					data:       {
						'element': rea_element_name(t, previous)
					}
				}
			} else if next >= 0 && after.contains('\n')
				&& !text[..text.len - after.len].ends_with(sjces_non_joiner) {
				findings << Finding{
					stmt:       rea_point(t.nodes[next].start)
					message_id: 'spacingBeforeNext'
					data:       {
						'element': rea_element_name(t, next)
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
