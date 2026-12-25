module rules

import css { Node }
import jsregexp

// Port of the `no-duplicate-keyframe-selectors` rule of @eslint/css 2.0.1.

const css_ndk_messages = {
	'duplicateKeyframeSelector': "Unexpected duplicate selector '{{selector}}' found within keyframe block."
}

const css_ndk_at_rules = ['keyframes', '-o-keyframes', '-moz-keyframes', '-webkit-keyframes']

fn (mut f CssFile) no_duplicate_keyframe_selectors() {
	mut inside := false
	mut seen := map[string]bool{}
	for i, step in f.steps {
		node := step.node
		if node.kind == .atrule && node.name.to_lower_ascii() in css_ndk_at_rules {
			inside = !step.leaves
			if inside {
				seen.clear()
			}
			continue
		}
		if step.leaves || !inside || node.kind != .rule {
			continue
		}
		f.at(i, '01Rule')
		for selector in node.first.children {
			parts := css_ndk_parts(selector)
			key := parts.map(css_ndk_percentage(it)).join(' ')
			if key !in seen {
				seen[key] = true
				continue
			}
			f.report_node(selector, Finding{
				message_id: 'duplicateKeyframeSelector'
				data:       {
					'selector': parts.join(' ')
				}
			})
		}
	}
}

fn css_ndk_parts(selector &Node) []string {
	mut parts := []string{}
	for component in selector.children {
		if component.kind == .percentage {
			parts << component.value + '%'
		} else if component.kind == .type_selector {
			parts << component.name
		}
	}
	return parts
}

// css_ndk_percentage is what tells a part of a selector from another: `from` is 0% and `to` 100%.
fn css_ndk_percentage(part string) string {
	lower := jsregexp.lower_case(part)
	return match lower {
		'from' { '0%' }
		'to' { '100%' }
		else { lower }
	}
}
