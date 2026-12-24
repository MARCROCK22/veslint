module rules

import estree
import json2
import time

// Port of the `@stylistic/jsx-indent-props` rule of @stylistic/eslint-plugin 6.1.1, with its options
// (`tab`, `first`, a number, or `indentMode` and `ignoreTernaryOperator`) and its fixes: the
// indentation of the props.

const sjip_messages = {
	'wrongIndent': 'Expected indentation of {{needed}} {{type}} {{characters}} but found {{gotten}}.'
}

struct SjipOptions {
	first          bool // the props are aligned with the first one
	tab            bool
	size           int
	ignore_ternary bool
}

fn sjip_options(options []json2.Any) !SjipOptions {
	first := if options.len > 0 { options[0] } else { json2.Any(4) }
	mut mode := first
	mut ignore_ternary := false
	if first is map[string]json2.Any {
		mode = first['indentMode'] or { json2.Any(4) }
		ignore_ternary = rea_flag(first, 'ignoreTernaryOperator', false)
	}
	text := rea_json_string(mode)
	return SjipOptions{
		first:          text == 'first'
		tab:            text == 'tab'
		size:           if text == 'tab' { 1 } else { rea_integer(mode) or { 4 } }
		ignore_ternary: ignore_ternary
	}
}

// SjipLine is what the rule remembers from a node to the next (`line`): the last `?` or `:` a line
// starts with.
struct SjipLine {
	options SjipOptions
mut:
	is_using_operator bool
	current_operator  bool
}

// node_indent ports getNodeIndent: the indentation of the line a node starts in.
fn (mut line SjipLine) node_indent(t &estree.EsTree, node int) int {
	text := t.src[rea_line_start(t, t.nodes[node].start)..t.nodes[node].end].all_before('\n')
	trimmed := text.trim_left(' \t')
	line.current_operator = trimmed.starts_with(':') || trimmed.starts_with('?')
	if line.current_operator {
		line.is_using_operator = true
	} else if text.contains('<') {
		line.is_using_operator = false
	}
	return text.len - text.trim_left(if line.options.tab { '\t' } else { ' ' }).len
}

fn (mut c Checker) lint_stylistic_jsx_indent_props(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	options := sjip_options(c.rule_options(stylistic_jsx_indent_props))!
	f := c.sjx_file(root, abs_path) or { return [] }
	t := f.t
	sw := time.new_stopwatch()
	mut line := SjipLine{
		options: options
	}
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
		mut needed := if options.first {
			rea_column_of(t, f.start(attributes[0]))
		} else {
			line.node_indent(t, node) + options.size
		}
		for attribute in attributes {
			gotten := line.node_indent(t, attribute)
			if line.is_using_operator && !line.current_operator && !options.first
				&& !options.ignore_ternary {
				needed += options.size
				line.is_using_operator = false
			}
			if gotten == needed || !f.is_first_in_line(attribute) {
				continue
			}
			if needed < -1 {
				// ESLint throws: `new Array(needed + 1)` has an invalid length.
				return []
			}
			start := f.start(attribute)
			findings << Finding{
				stmt:       c.es_tree_position(t, attribute)
				message_id: 'wrongIndent'
				data:       {
					'needed':     needed.str()
					'type':       if options.tab { 'tab' } else { 'space' }
					'characters': if needed == 1 { 'character' } else { 'characters' }
					'gotten':     gotten.str()
				}
				has_fix:    true
				fix:        fix_replace_range(rea_line_start(t, start), start, if needed > 0 {
					(if options.tab { '\t' } else { ' ' }).repeat(needed)
				} else {
					''
				})
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
