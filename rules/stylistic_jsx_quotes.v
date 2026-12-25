module rules

import json2
import time

// Port of the `@stylistic/jsx-quotes` rule of @stylistic/eslint-plugin 6.1.1, with its option
// (`prefer-double` or `prefer-single`) and its fixes: the quotes of the attributes.

const sjqu_messages = {
	'unexpected': 'Unexpected usage of {{description}}.'
}

// sjqu_prefers_single tells whether the option is `prefer-single`.
fn sjqu_prefers_single(options []json2.Any) !bool {
	return sty_option_string(options, 0, 'prefer-double') == 'prefer-single'
}

fn (mut c Checker) lint_stylistic_jsx_quotes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	single := sjqu_prefers_single(c.rule_options(stylistic_jsx_quotes))!
	quote := if single { "'" } else { '"' }
	other := if single { '"' } else { "'" }
	t := c.es_tree(root, abs_path) or { return [] }
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for step in t.steps() {
		if step.leave || t.typ(step.node) != .jsx_attribute {
			continue
		}
		node := rh_child(t, step.node, .value)
		if !rh_is(t, node, .literal) {
			continue
		}
		stats.checked++
		value := rea_string_value(t, node) or { continue }
		raw := rh_text(t, node)
		if value.contains(quote) || squo_is_surrounded_by(raw, quote) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'unexpected'
			data:       {
				'description': if single { 'doublequote' } else { 'singlequote' }
			}
			has_fix:    true
			fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, raw.replace(other,
				quote))
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
