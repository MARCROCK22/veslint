module rules

import json2
import time

// Port of the `unicorn/number-literal-case` rule of eslint-plugin-unicorn 81.0.2, with its option and
// its fix, for JavaScript numbers (its CSS, JSON, SOML, TOML and YAML handlers are for other
// languages).

const untxnl_messages = {
	'number-literal-case': 'Invalid number literal casing.'
}

// untxnl_options tells whether the digits of a hexadecimal number go in lower case.
fn untxnl_options(options []json2.Any) !bool {
	o := option_object(unicorn_number_literal_case, options, ['hexadecimalValue'])!
	return o.string_value('hexadecimalValue', ['uppercase', 'lowercase'])! == 'lowercase'
}

// untxnl_fix ports fix: everything in lower case but the digits of a hexadecimal number.
fn untxnl_fix(raw string, lowercase bool) string {
	fixed := raw.to_lower_ascii()
	if lowercase || !fixed.starts_with('0x') {
		return fixed
	}
	return '0x' + fixed[2..].to_upper_ascii()
}

fn (mut c Checker) lint_unicorn_number_literal_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	lowercase := untxnl_options(c.rule_options(unicorn_number_literal_case))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .literal {
			continue
		}
		stats.checked++
		raw := un_raw(t, node)
		fixed := if unc_is_numeric_literal(t, node) {
			untxnl_fix(raw, lowercase)
		} else if unb_is_bigint_literal(t, node) {
			untxnl_fix(raw[..raw.len - 1], lowercase) + 'n'
		} else {
			raw
		}
		if fixed != raw {
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'number-literal-case'
				has_fix:    true
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, fixed)
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
