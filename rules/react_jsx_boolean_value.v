module rules

import time

// Port of the `react/jsx-boolean-value` rule of eslint-plugin-react 7.37.5: the value of a prop that is
// true.

const rjbv_messages = {
	'omitBoolean':        'Value must be omitted for boolean attribute `{{propName}}`'
	'setBoolean':         'Value must be set for boolean attribute `{{propName}}`'
	'omitPropAndBoolean': 'Value must be omitted for `false` attribute: `{{propName}}`'
}

fn (mut c Checker) lint_react_jsx_boolean_value(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := c.rule_options(react_jsx_boolean_value)
	always := rea_first_text(options, 'never') == 'always'
	object := rea_options(if options.len > 1 { options[1..].clone() } else { [] })
	exceptions := jau_json_strings(object[if always { 'never' } else { 'always' }] or { '' })
	assume_false := rea_flag(object, 'assumeUndefinedIsFalse', false)
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_attribute {
			continue
		}
		stats.checked++
		name := rh_child(t, node, .name)
		excepted := rh_is(t, name, .jsx_identifier) && rh_name(t, name) in exceptions
		is_always := always != excepted
		value := rh_child(t, node, .value)
		expression := rh_child(t, value, .expression)
		mut message_id := ''
		mut fix := Fix{}
		if value < 0 {
			if is_always {
				message_id = 'setBoolean'
				fix = Fix{
					start: t.nodes[node].end
					end:   t.nodes[node].end
					text:  '={true}'
				}
			}
		} else if !is_always && t.typ(value) == .jsx_expression_container
			&& rh_is(t, expression, .literal) {
			if is_true := t.flag(expression, .value) {
				if is_true || assume_false {
					message_id = if is_true { 'omitBoolean' } else { 'omitPropAndBoolean' }
					fix = Fix{
						start: if is_true { t.nodes[name].end } else { t.nodes[name].start }
						end:   t.nodes[value].end
					}
				}
			}
		}
		if message_id != '' {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: message_id
				data:       {
					'propName': rea_attribute_name(t, node)
				}
				has_fix:    true
				fix:        fix
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
