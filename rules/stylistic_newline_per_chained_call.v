module rules

import time
import x.json2

// Port of the `@stylistic/newline-per-chained-call` rule of @stylistic/eslint-plugin 6.1.1, with its
// option (`ignoreChainWithDepth`, 2 by default) and its fixes.

const snpc_messages = {
	'expected': 'Expected line break before `{{callee}}`.'
}

fn snpc_options(given []json2.Any) !int {
	options := sty_options(given, decoded_default_options(stylistic_newline_per_chained_call))
	object := sty_option_object(options, 0)
	return if value := object['ignoreChainWithDepth'] { slay_number(value) or { 2 } } else { 2 }
}

fn (mut c Checker) lint_stylistic_newline_per_chained_call(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	ignored_depth := snpc_options(c.rule_options(stylistic_newline_per_chained_call))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		if !step.leave || t.typ(step.node) != .call_expression {
			continue
		}
		stats.checked++
		callee := es_tree_skip_chain(t, t.node(step.node, .callee) or { -1 })
		if callee < 0 || t.typ(callee) != .member_expression {
			continue
		}
		object := t.node(callee, .object) or { continue }
		property := t.node(callee, .property) or { continue }
		mut parent := es_tree_skip_chain(t, object)
		mut depth := 1
		for {
			parent_callee := es_tree_skip_chain(t, t.node(parent, .callee) or { break })
			depth++
			// `'object' in parentCallee`
			if t.typ(parent_callee) != .member_expression {
				break
			}
			parent = es_tree_skip_chain(t, t.node(parent_callee, .object) or { break })
		}
		if depth <= ignored_depth
			|| !sty_same_line_offsets(t, t.nodes[object].end, t.nodes[property].start) {
			continue
		}
		first := c.slay_not_closing_paren_after(tokens, t.nodes[object].end) or { continue }
		// getPropertyText: the first line of the property, with its prefix.
		computed := t.flag(callee, .computed) or { false }
		optional := t.flag(callee, .optional) or { false }
		text := c.src[t.nodes[property].start..t.nodes[property].end]
		line_end, next := sntr_line_end(text, 0)
		prefix := if computed {
			if optional { '?.[' } else { '[' }
		} else if optional {
			'?.'
		} else {
			'.'
		}
		suffix := if computed && next < 0 { ']' } else { '' }
		findings << Finding{
			stmt:       c.position_range(first.start, t.nodes[callee].end)
			message_id: 'expected'
			data:       {
				'callee': prefix + text[..line_end] + suffix
			}
			has_fix:    true
			fix:        fix_insert_at(first.start, '\n')
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
