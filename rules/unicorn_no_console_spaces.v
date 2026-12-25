module rules

import time

// Port of the `unicorn/no-console-spaces` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const uncs_messages = {
	'no-console-spaces': 'Do not use {{position}} space between `console.{{method}}` parameters.'
}

fn (mut c Checker) lint_unicorn_no_console_spaces(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			objects:           ['console']
			methods:           ['log', 'debug', 'info', 'warn', 'error']
			minimum_arguments: 2
			optional_call:     false
			optional_member:   false
		) {
			continue
		}
		method := t.string_of(t.node(t.node(node, .callee) or { continue }, .property) or {
			continue
		}, .name) or { continue }
		args := t.list(node, .arguments) or { continue }
		if c.uncs_has_format_substitution(mut ctx, args[0]) {
			continue
		}
		for index, argument in args {
			if !un_is_string_literal(t, argument) && t.typ(argument) != .template_literal {
				continue
			}
			raw := c.un_text(t, argument)
			value := raw[1..raw.len - 1]
			// Exactly one leading or trailing space; a trailing space escaped by a backslash belongs to
			// an escape sequence.
			if index != 0 && value.len > 1 && value[0] == ` ` && value[1] != ` ` {
				findings << c.uncs_problem(t.nodes[argument].start + 1, method, 'leading')
			}
			if index != args.len - 1 && value.len > 1 && value[value.len - 1] == ` `
				&& value[value.len - 2] != ` ` && !un_is_escaped_at(value, value.len - 1) {
				findings << c.uncs_problem(t.nodes[argument].end - 2, method, 'trailing')
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// uncs_has_format_substitution ports hasFormatSubstitution: a format specifier substitutes an
// argument without inserting a space (`%%` only escapes a percent sign).
fn (mut c Checker) uncs_has_format_substitution(mut ctx UnCtx, from int) bool {
	t := ctx.t
	node := unb_unwrap_ts(t, from)
	value := un_static_string_value(t, node) or {
		result := c.un_static_value_for_control_flow(mut ctx, node) or { StaticValue{} }
		if !result.found || result.value.kind != .string_ {
			// An interpolation can itself supply part of a format specifier.
			return t.typ(node) == .template_literal
		}
		stv_units_string(result.value.units)
	}
	// `/%[%Ocdfijos]/g`
	mut i := 0
	for i + 1 < value.len {
		if value[i] == `%` && value[i + 1] in [`%`, `O`, `c`, `d`, `f`, `i`, `j`, `o`, `s`] {
			if value[i + 1] != `%` {
				return true
			}
			i++
		}
		i++
	}
	return false
}

fn (c &Checker) uncs_problem(index int, method string, position string) Finding {
	return Finding{
		stmt:       c.position_range(index, index + 1)
		message_id: 'no-console-spaces'
		text_loc:   true
		data:       {
			'method':   method
			'position': position
		}
		has_fix:    true
		fix:        fix_remove_range(index, index + 1)
	}
}
