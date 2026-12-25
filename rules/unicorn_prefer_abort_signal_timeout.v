module rules

import estree
import time

// Port of the `unicorn/prefer-abort-signal-timeout` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const unevast_messages = {
	'prefer-abort-signal-timeout':            'Prefer `AbortSignal.timeout()` over manually aborting an `AbortController` with `setTimeout()`.'
	'prefer-abort-signal-timeout/suggestion': 'Replace with `AbortSignal.timeout()`.'
}

fn (mut c Checker) lint_unicorn_prefer_abort_signal_timeout(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declarator {
			continue
		}
		stats.checked++
		if finding := c.unevast_declarator(root, t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unevast_declarator ports createProblem.
fn (mut c Checker) unevast_declarator(root C.vt_node, t &estree.EsTree, tokens &SourceTokens, declarator int) ?Finding {
	if !c.unevents_is_abort_controller_declarator(root, t, declarator) {
		return none
	}
	statement := unevents_next_statement(t, t.nodes[declarator].parent)
	call := c.unevast_timeout_call(root, t, statement)?
	arguments := t.list(call, .arguments)?
	callback, delay := arguments[0], arguments[1]
	name := t.string_of(t.node(declarator, .id)?, .name)?
	reference := c.unevents_abort_reference(root, t, callback, name, -1)
	if reference < 0 {
		return none
	}
	members := c.unevents_signal_members(root, t, declarator, [reference])?
	if t.typ(delay) == .sequence_expression || !c.unevast_is_valid_delay(root, t, delay)
		|| members.any(t.nodes[it].start >= t.nodes[statement].start
			&& t.nodes[it].end <= t.nodes[statement].end) {
		return none
	}
	return c.unevents_abort_controller_problem(root, t, tokens, UneventsAbortProblem{
		declarator:     declarator
		statements:     [statement]
		replacement:    'AbortSignal.timeout(${c.un_text(t, delay)})'
		signal_members: members
		message_id:     'prefer-abort-signal-timeout'
		suggestion_id:  'prefer-abort-signal-timeout/suggestion'
	})
}

// unevast_timeout_call ports getTimeoutCall: the global `setTimeout(callback, delay)` a statement is.
fn (mut c Checker) unevast_timeout_call(root C.vt_node, t &estree.EsTree, statement int) ?int {
	if !un_is_type(t, statement, .expression_statement) {
		return none
	}
	call := t.node(statement, .expression)?
	if !un_is_call(t, call, names: ['setTimeout'], arguments_length: 2, optional: false)
		|| !c.unb_is_global_identifier(root, t, t.node(call, .callee)?) {
		return none
	}
	return call
}

// unevast_is_valid_delay ports isValidAbortSignalTimeoutDelay: a delay that is not known to be out of
// the range `setTimeout()` takes.
fn (mut c Checker) unevast_is_valid_delay(root C.vt_node, t &estree.EsTree, node int) bool {
	result := c.unb_static_value_if_no_side_effects(root, t, node) or {
		mut visited := map[int]bool{}
		return !(c.unb_has_potentially_mutable_member_access(root, t, node, mut visited)
			&& c.un_static_value(t, node).found)
	}
	return un_is_safe_integer(result.value) && result.value.number >= 0
		&& result.value.number <= 2147483647
}
