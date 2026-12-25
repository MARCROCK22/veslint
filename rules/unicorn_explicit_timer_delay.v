module rules

import estree
import time
import x.json2

// Port of the `unicorn/explicit-timer-delay` rule of eslint-plugin-unicorn 81.0.2, with its option and
// its fix.

const unevetd_messages = {
	'missing-delay':   '`{{name}}` should have an explicit delay argument.'
	'redundant-delay': '`{{name}}` should not have an explicit delay of `0`.'
}

const unevetd_timer_functions = ['setTimeout', 'setInterval']

// unevetd_options reads the mode, `always` or `never`.
fn unevetd_options(options []json2.Any) !string {
	mode := if options.len > 0 { options[0] } else { json2.Any('always') }
	if mode is string && mode in ['always', 'never'] {
		return mode
	}
	return error('the option of `${unicorn_explicit_timer_delay}` must be "always" or "never"')
}

fn (mut c Checker) lint_unicorn_explicit_timer_delay(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mode := unevetd_options(c.rule_options(unicorn_explicit_timer_delay))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression || (t.flag(node, .optional) or { false }) {
			continue
		}
		stats.checked++
		name := c.unevetd_timer_name(root, t, node) or { continue }
		call_arguments := t.list(node, .arguments) or { []int{} }
		if mode == 'always' && call_arguments.len < 2 {
			if call_arguments.len == 0 || t.typ(call_arguments[0]) == .spread_element {
				continue
			}
			_, end := c.un_parenthesized_range(t, tokens, call_arguments[0])
			findings << Finding{
				stmt:       c.es_tree_position(t, node)
				message_id: 'missing-delay'
				data:       {
					'name': name
				}
				has_fix:    true
				fix:        fix_insert_at(end, ', 0')
			}
			continue
		}
		if mode != 'never' || call_arguments.len != 2
			|| !unevetd_is_zero_delay(t, call_arguments[1]) {
			continue
		}
		// The removed range spans the comma, so a comment next to the delay would be lost.
		_, first_end := c.un_parenthesized_range(t, tokens, call_arguments[0])
		_, delay_end := c.un_parenthesized_range(t, tokens, call_arguments[1])
		has_fix := !un_has_comment_in_range(tokens, first_end, delay_end)
		findings << Finding{
			stmt:       c.es_tree_position(t, call_arguments[1])
			message_id: 'redundant-delay'
			data:       {
				'name': name
			}
			has_fix:    has_fix
			fix:        if has_fix { fix_remove_range(first_end, delay_end) } else { Fix{} }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevetd_timer_name ports checkTimerCall: the timer function a call calls, none for another call.
fn (mut c Checker) unevetd_timer_name(root C.vt_node, t &estree.EsTree, node int) ?string {
	callee := t.node(node, .callee)?
	if t.typ(callee) == .identifier {
		name := t.string_of(callee, .name)?
		if name in unevetd_timer_functions && c.es_is_global_reference(root, t.ts_node(callee)?) {
			return name
		}
		return none
	}
	if t.typ(callee) != .member_expression || (t.flag(callee, .computed) or { false }) {
		return none
	}
	property := t.node(callee, .property)?
	object := t.node(callee, .object)?
	if t.typ(property) != .identifier || t.typ(object) != .identifier {
		return none
	}
	name := t.string_of(property, .name)?
	if name in unevetd_timer_functions
		&& t.string_of(object, .name)? in ['window', 'globalThis', 'global', 'self']
		&& c.es_is_global_reference(root, t.ts_node(object)?) {
		return name
	}
	return none
}

// unevetd_is_zero_delay ports isZeroDelay: `0`, `+0` or `-0`.
fn unevetd_is_zero_delay(t &estree.EsTree, node int) bool {
	return unb_is_number_literal_of(t, node, 0) || (t.typ(node) == .unary_expression
		&& (t.string_of(node, .operator) or { '' }) in ['+', '-']
		&& unevetd_is_zero_delay(t, t.node(node, .argument) or { return false }))
}
