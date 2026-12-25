module rules

import json2
import time

// Port of the `unicorn/number-literal-case` rule of eslint-plugin-unicorn 81.0.2, with its option and
// its fix, for JavaScript numbers and for CSS (its JSON, SOML, TOML and YAML handlers are for other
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
	start := fixed.index('0x') or { return fixed }
	if lowercase {
		return fixed
	}
	mut end := start + 2
	for end < fixed.len && (fixed[end].is_hex_digit() || fixed[end] == `_`) {
		end++
	}
	return fixed[..start + 2] + fixed[start + 2..end].to_upper_ascii() + fixed[end..]
}

fn (mut c Checker) lint_unicorn_number_literal_case(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	lowercase := untxnl_options(c.rule_options(unicorn_number_literal_case))!
	mut findings := c.vue_wrap_template(unicorn_number_literal_case, abs_path, mut stats)!
	t := c.es_tree(root, abs_path) or { return findings }
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .literal || !t.visits(node) {
			continue
		}
		stats.checked++
		raw := c.vue_wrap_source(t.nodes[node].start, t.nodes[node].end)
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

// uncss_number_literal_case is the rule on a .css file, whose only letter in a number is the one of an
// exponent: the option does nothing there.
fn (mut f CssFile) uncss_number_literal_case() ! {
	untxnl_options(f.options)!
	for i, step in f.steps {
		if step.leaves || !uncss_is_numeric(step.node) || !f.text(step.node).contains('E') {
			continue
		}
		f.at(i, '01' + step.node.kind.type_name())
		for number in f.uncss_numbers(step.node) {
			end := number.start + number.raw.len
			fixed := number.raw.to_lower_ascii()
			if fixed != number.raw {
				f.uncss_report_indexes(number.start, end, Finding{
					message_id: 'number-literal-case'
					has_fix:    true
					fix:        fix_replace_range(number.start, end, fixed)
				})
			}
		}
	}
}
