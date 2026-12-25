module rules

import estree
import regexpp
import time

// Port of the `prefer-named-capture-group` rule of ESLint 10.17.0 (it has no options), with its
// suggestions.

const pncg_messages = {
	'addGroupName':  'Add name to capture group.'
	'addNonCapture': 'Convert group to non-capturing.'
	'required':      "Capture group '{{group}}' should be converted to a named or non-capturing group."
}

fn (mut c Checker) lint_prefer_named_capture_group(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for call in c.cmi_regexp_calls(root, t) {
		stats.checked++
		arguments := t.list(call, .arguments) or { continue }
		if arguments.len == 0 {
			continue
		}
		pattern := c.cmi_string_if_constant(t, arguments[0], true) or { continue }
		if pattern.len == 0 {
			continue
		}
		flags := if arguments.len > 1 {
			c.cmi_string_if_constant(t, arguments[1], true) or { []u16{} }
		} else {
			[]u16{}
		}
		c.pncg_check(t, pattern, call, arguments[0], stv_units_string(flags), mut findings)
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .literal || !t.visits(node) {
			continue
		}
		regex := t.prop(node, .regex) or { continue }
		stats.checked++
		c.pncg_check(t, utf16_units(regex.str), node, node, regex.str2, mut findings)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// pncg_check ports checkRegex: `node` is what is reported and `regex_node` what has the pattern.
fn (c &Checker) pncg_check(t &estree.EsTree, pattern []u16, node int, regex_node int, flags string, mut findings []Finding) {
	ast := regexpp.parse_pattern(pattern, 0, pattern.len, es_regex_pattern_flags(flags),
		regexpp.Options{}) or { return }
	for event in ast.visit_events() {
		group := ast.nodes[event.node]
		if !event.enter || group.kind != .capturing_group || group.has_name {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'required'
			data:        {
				'group': stv_units_string(ast.raw16(event.node))
			}
			suggestions: c.pncg_suggestions(t, group.start, pattern, regex_node)
		}
	}
}

// pncg_suggestions ports suggestIfPossible.
fn (c &Checker) pncg_suggestions(t &estree.EsTree, group_start int, pattern []u16, regex_node int) []Suggestion {
	raw := c.un_text(t, regex_node)
	match t.typ(regex_node) {
		.literal {
			if un_is_string_literal(t, regex_node) && raw.contains('\\') {
				return []
			}
		}
		.template_literal {
			if (t.list(regex_node, .expressions) or { []int{} }).len > 0 || raw.len < 2
				|| utf16_units(raw[1..raw.len - 1]) != pattern {
				return []
			}
		}
		else {
			return []
		}
	}
	at := t.nodes[regex_node].start + es_units_byte_offset(raw, group_start + 2)
	return [
		Suggestion{
			message_id: 'addGroupName'
			fix:        fix_insert_at(at,
				'?<temp${js_number_to_string(pncg_highest_temp(stv_units_string(pattern)) + 1)}>')
		},
		Suggestion{
			message_id: 'addNonCapture'
			fix:        fix_insert_at(at, '?:')
		},
	]
}

// pncg_highest_temp is the highest number of the names `temp1`, `temp2`… (`/temp\d+/gu`) of a pattern.
fn pncg_highest_temp(pattern string) f64 {
	mut highest := f64(0)
	mut from := 0
	for {
		at := pattern.index_after('temp', from) or { break }
		mut end := at + 4
		for end < pattern.len && pattern[end].is_digit() {
			end++
		}
		if end > at + 4 {
			number := pattern[at + 4..end].f64()
			if number > highest {
				highest = number
			}
		}
		from = end
	}
	return highest
}
