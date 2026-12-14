module rules

import json2
import math
import time

// Port of the `react/jsx-max-props-per-line` rule of eslint-plugin-react 7.37.5: how many props a line
// has.

const rjmp_messages = {
	'newLine': 'Prop `{{prop}}` must be placed on a new line'
}

// RjmpOptions: the props of a line of an element of one line, and of several.
struct RjmpOptions {
	single f64 = math.inf(1)
	multi  f64 = math.inf(1)
}

fn rjmp_options(options []json2.Any) RjmpOptions {
	given := rea_options(options)
	maximum := given['maximum'] or { json2.Any(f64(1)) }
	if maximum is map[string]json2.Any {
		mut out := RjmpOptions{}
		if value := maximum['single'] {
			out = RjmpOptions{
				...out
				single: value.f64()
			}
		}
		if value := maximum['multi'] {
			out = RjmpOptions{
				...out
				multi: value.f64()
			}
		}
		return out
	}
	return RjmpOptions{
		single: if rea_text_option(given, 'when', '') == 'multiline' {
			math.inf(1)
		} else {
			maximum.f64()
		}
		multi:  maximum.f64()
	}
}

fn (mut c Checker) lint_react_jsx_max_props_per_line(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	o := rjmp_options(c.rule_options(react_jsx_max_props_per_line))
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		attributes := jau_attributes(t, node)
		is_single := !rea_is_multiline(t, node)
		if attributes.len == 0 || math.is_inf(if is_single { o.single } else { o.multi }, 1) {
			continue
		}
		stats.checked++
		mut lines := [][]int{}
		for i, attribute in attributes {
			if i > 0 && rea_end_line(t, attributes[i - 1]) == rea_start_line(t, attribute) {
				lines[lines.len - 1] << attribute
			} else {
				lines << [attribute]
			}
		}
		for line in lines {
			maximum := if is_single && rea_start_line(t, line[0]) == rea_start_line(t, node) {
				o.single
			} else {
				o.multi
			}
			if f64(line.len) <= maximum {
				continue
			}
			if maximum != math.floor(maximum) {
				// ESLint throws: there is no prop 1.5.
				return []
			}
			count := int(maximum)
			attribute := line[count]
			mut groups := []string{}
			for i := 0; i < line.len; i += count {
				end := if i + count < line.len { i + count } else { line.len }
				groups << line[i..end].map(rh_text(t, it)).join(' ')
			}
			findings << Finding{
				stmt:       c.es_tree_position(t, attribute)
				message_id: 'newLine'
				data:       {
					'prop': if t.typ(attribute) == .jsx_spread_attribute {
						rh_text(t, rh_child(t, attribute, .argument))
					} else {
						rea_attribute_name(t, attribute)
					}
				}
				has_fix:    true
				fix:        Fix{
					start: t.nodes[line[0]].start
					end:   t.nodes[line.last()].end
					text:  groups.join('\n')
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
