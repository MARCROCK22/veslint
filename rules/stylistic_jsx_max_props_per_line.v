module rules

import json2
import math
import time

// Port of the `@stylistic/jsx-max-props-per-line` rule of @stylistic/eslint-plugin 6.1.1, with its
// options (`maximum`, a number with `when` or `single` and `multi`) and its fixes: how many props a
// line has.

const sjmp_messages = {
	'newLine': 'Prop `{{prop}}` must be placed on a new line'
}

// SjmpOptions: the props of a line of an element of one line, and of several.
struct SjmpOptions {
	single f64
	multi  f64
}

fn sjmp_options(options []json2.Any) !SjmpOptions {
	given := sty_option_object(options, 0)
	maximum := given['maximum'] or { json2.Any(1) }
	if maximum is map[string]json2.Any {
		single := maximum['single'] or { json2.Any(math.inf(1)) }
		multi := maximum['multi'] or { json2.Any(math.inf(1)) }
		return SjmpOptions{
			single: single.f64()
			multi:  multi.f64()
		}
	}
	return SjmpOptions{
		single: if rea_text_option(given, 'when', '') == 'multiline' {
			math.inf(1)
		} else {
			maximum.f64()
		}
		multi:  maximum.f64()
	}
}

fn (mut c Checker) lint_stylistic_jsx_max_props_per_line(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjmp_options(c.rule_options(stylistic_jsx_max_props_per_line))!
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
		if attributes.len == 0
			|| math.is_inf(if is_single { options.single } else { options.multi }, 1) {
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
				options.single
			} else {
				options.multi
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
					'prop': sjx_prop_name(t, attribute)
				}
				has_fix:    true
				fix:        fix_replace_range(t.nodes[line[0]].start, t.nodes[line.last()].end,
					groups.join('\n'))
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
