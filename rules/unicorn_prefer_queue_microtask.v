module rules

import estree
import time
import x.json2

// Port of the `unicorn/prefer-queue-microtask` rule of eslint-plugin-unicorn 81.0.2, with its options
// and its fix.

const unevpqm_messages = {
	'prefer-queue-microtask': 'Prefer `queueMicrotask()` over `{{name}}`.'
}

struct UnevpqmOptions {
	check_set_immediate bool
	check_set_timeout   bool
}

fn unevpqm_options(options []json2.Any) !UnevpqmOptions {
	o := option_object(unicorn_prefer_queue_microtask, options, ['checkSetImmediate',
		'checkSetTimeout'])!
	return UnevpqmOptions{
		check_set_immediate: o.bool_value('checkSetImmediate')!
		check_set_timeout:   o.bool_value('checkSetTimeout')!
	}
}

fn (mut c Checker) lint_unicorn_prefer_queue_microtask(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	opts := unevpqm_options(c.rule_options(unicorn_prefer_queue_microtask))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .member_expression {
			stats.checked++
			if finding := c.unevpqm_next_tick(root, t, tokens, node) {
				findings << finding
			}
		} else if t.typ(node) == .call_expression {
			stats.checked++
			if finding := c.unevpqm_global_call(root, t, tokens, node, opts) {
				findings << finding
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevpqm_next_tick ports the listener of MemberExpression: `process.nextTick`.
fn (mut c Checker) unevpqm_next_tick(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	if !un_is_member(t, node,
		objects:    ['process']
		properties: ['nextTick']
		computed:   false
		optional:   false
	) || !c.unb_is_global_identifier(root, t, t.node(node, .object)?) {
		return none
	}
	parent := t.nodes[node].parent
	is_call := un_is_type(t, parent, .call_expression)
		&& t.node(parent, .callee) or { -1 } == node
	if is_call && (t.flag(parent, .optional) or { false }) {
		return none
	}
	// getProcessNextTickFix
	mut has_fix := false
	if is_call {
		call_arguments := t.list(parent, .arguments) or { []int{} }
		has_fix = call_arguments.len == 1 && t.typ(call_arguments[0]) != .spread_element
			&& tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len == 0
	}
	return Finding{
		stmt:       c.es_tree_position(t, t.node(node, .property)?)
		message_id: 'prefer-queue-microtask'
		data:       {
			'name': 'process.nextTick()'
		}
		has_fix:    has_fix
		fix:        if has_fix {
			fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'queueMicrotask')
		} else {
			Fix{}
		}
	}
}

// unevpqm_global_call ports the listener of CallExpression: `setImmediate(…)` and
// `setTimeout(…, 0)`.
fn (mut c Checker) unevpqm_global_call(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, node int, opts UnevpqmOptions) ?Finding {
	callee := t.node(node, .callee)?
	if t.typ(callee) != .identifier || (t.flag(node, .optional) or { false }) {
		return none
	}
	name := t.string_of(callee, .name)?
	call_arguments := t.list(node, .arguments)?
	is_immediate := opts.check_set_immediate && name == 'setImmediate' && call_arguments.len > 0
	is_timeout := opts.check_set_timeout && name == 'setTimeout' && call_arguments.len >= 2
		&& unb_is_number_literal_of(t, call_arguments[1], 0)
	if (!is_immediate && !is_timeout) || t.typ(call_arguments[0]) == .spread_element
		|| un_is_node_value_not_function(t, call_arguments[0]) || !unc_is_value_not_usable(t, node)
		|| !c.unb_is_global_identifier(root, t, callee) {
		return none
	}
	mut has_fix := false
	mut fix := Fix{}
	// getGlobalCallFix and getSetTimeoutFix
	expected := if is_immediate { 1 } else { 2 }
	if call_arguments.len == expected
		&& !c.unevpqm_has_this_bound_callback(root, t, call_arguments[0]) {
		mut fixes := [
			fix_replace_range(t.nodes[callee].start, t.nodes[callee].end, 'queueMicrotask'),
		]
		if is_timeout {
			fixes << c.un_remove_argument(t, tokens, call_arguments[1])?
		}
		has_fix, fix = c.merge_fixes(fixes) or { false, Fix{} }
	}
	return Finding{
		stmt:       c.es_tree_position(t, callee)
		message_id: 'prefer-queue-microtask'
		data:       {
			'name': '${name}()'
		}
		has_fix:    has_fix
		fix:        fix
	}
}

// unevpqm_has_this_bound_callback ports hasThisBoundCallback of the first argument:
// `setTimeout()` and `setImmediate()` call the callback with the timer as `this`, `queueMicrotask()`
// with `undefined`, so a callback that reads `this` is not interchangeable.
fn (mut c Checker) unevpqm_has_this_bound_callback(root C.vt_node, t &estree.EsTree, first int) bool {
	argument := un_unwrap_ts_expression(t, first)
	mut reference := argument
	if initializer := c.un_const_initializer(root, t, argument) {
		unwrapped := un_unwrap_ts_expression(t, initializer)
		if t.typ(unwrapped) == .identifier {
			reference = unwrapped
		}
	}
	mut callback := c.unc_function_from_identifier(root, t, reference)
	if callback < 0 {
		callback = argument
	}
	if t.typ(callback) !in [.function_declaration, .function_expression] {
		return false
	}
	mut parts := (t.list(callback, .params) or { []int{} }).clone()
	parts << t.node(callback, .body) or { return false }
	return parts.any(ucfs_is_node_contains_lexical_this(t, it))
}
