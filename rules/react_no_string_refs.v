module rules

import json2
import time

// Port of the `react/no-string-refs` rule of eslint-plugin-react 7.37.5: a `ref` is no text, and
// `this.refs` is not used.

const rnsr_messages = {
	'thisRefsDeprecated':    'Using this.refs is deprecated.'
	'stringInRefDeprecated': 'Using string literals in ref attributes is deprecated.'
}

fn rnsr_check_options(options []json2.Any) ! {
	option_object(react_no_string_refs, options, ['noTemplateLiterals'])!.bool_value('noTemplateLiterals')!
}

fn (mut c Checker) lint_react_no_string_refs(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_no_string_refs)
	templates := option_object(react_no_string_refs, options, ['noTemplateLiterals'])!.bool_value('noTemplateLiterals')!
	f := c.rea_file(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	t := f.t
	// `this.refs` can be written since React 18.3.
	refs := !f.version_at_least(18, 3, 0)
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave {
			continue
		}
		typ := rea_typ(t, node)
		if typ == .member_expression && refs {
			stats.checked++
			if rea_is_this_member(t, node, 'refs')
				&& (f.parent_es6_component(node) >= 0 || f.parent_es5_component(node) >= 0) {
				findings << Finding{
					stmt:       c.es_tree_position(t, node)
					message_id: 'thisRefsDeprecated'
				}
			}
		} else if typ == .jsx_attribute {
			stats.checked++
			if rh_name(t, rh_child(t, node, .name)) != 'ref' {
				continue
			}
			mut value := rh_child(t, node, .value)
			container := rh_is(t, value, .jsx_expression_container)
			if container {
				value = rh_child(t, value, .expression)
			}
			is_template := container && templates && rea_typ(t, value) == .template_literal
			if !is_template {
				rea_string_value(t, value) or { continue }
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'stringInRefDeprecated'
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
