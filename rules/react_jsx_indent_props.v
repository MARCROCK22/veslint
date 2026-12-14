module rules

import estree
import json2
import time

// Port of the `react/jsx-indent-props` rule of eslint-plugin-react 7.37.5: the indentation of the props.

const rjip_messages = {
	'wrongIndent': 'Expected indentation of {{needed}} {{type}} {{characters}} but found {{gotten}}.'
}

struct RjipRule {
	first          bool // the props are aligned with the first one
	tab            bool
	size           int
	ignore_ternary bool
mut:
	// What the rule remembers from a node to the next: the last `?` or `:` a line starts with.
	in_ternary bool
	at_ternary bool
}

fn rjip_rule(options []json2.Any) RjipRule {
	given := rea_options(options)
	ignore_ternary := rea_flag(given, 'ignoreTernaryOperator', false)
	mode := if given.len > 0 || options.len == 0 {
		given['indentMode'] or { json2.Any(json2.null) }
	} else {
		options[0]
	}
	text := rea_json_string(mode)
	return RjipRule{
		first:          text == 'first'
		tab:            text == 'tab'
		size:           if text == 'tab' { 1 } else { rea_integer(mode) or { 4 } }
		ignore_ternary: ignore_ternary
	}
}

// rjip_indent is getNodeIndent: the indentation of the line a node starts in.
fn (mut r RjipRule) rjip_indent(t &estree.EsTree, node int) int {
	text := t.src[rea_line_start(t, t.nodes[node].start)..t.nodes[node].end].all_before('\n')
	trimmed := text.trim_left(' \t')
	r.at_ternary = trimmed.starts_with(':') || trimmed.starts_with('?')
	if r.at_ternary {
		r.in_ternary = true
	} else if text.contains('<') {
		r.in_ternary = false
	}
	return text.len - text.trim_left(if r.tab { '\t' } else { ' ' }).len
}

fn (mut c Checker) lint_react_jsx_indent_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut r := rjip_rule(c.rule_options(react_jsx_indent_props))
	f := c.rea_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .jsx_opening_element {
			continue
		}
		attributes := jau_attributes(t, node)
		if attributes.len == 0 {
			continue
		}
		stats.checked++
		mut needed := if r.first {
			rea_column_of(t, t.nodes[attributes[0]].start)
		} else {
			r.rjip_indent(t, node) + r.size
		}
		for attribute in attributes {
			gotten := r.rjip_indent(t, attribute)
			if r.in_ternary && !r.at_ternary && !r.first && !r.ignore_ternary {
				needed += r.size
				r.in_ternary = false
			}
			if gotten == needed || !f.is_first_in_line(attribute) {
				continue
			}
			if needed < 0 {
				// ESLint throws: it repeats a space less than no times.
				return []
			}
			start := t.nodes[attribute].start
			findings << Finding{
				stmt:       c.es_tree_position(t, attribute)
				message_id: 'wrongIndent'
				data:       {
					'needed':     needed.str()
					'type':       if r.tab { 'tab' } else { 'space' }
					'characters': if needed == 1 { 'character' } else { 'characters' }
					'gotten':     gotten.str()
				}
				has_fix:    true
				fix:        Fix{
					start: rea_line_start(t, start)
					end:   start
					text:  (if r.tab { '\t' } else { ' ' }).repeat(needed)
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
