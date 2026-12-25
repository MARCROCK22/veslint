module rules

import estree
import time

// Port of the `unicorn/no-unused-iterator-helper` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestion.

const ununusediter_messages = {
	'no-unused-iterator-helper':            'Consume the iterator returned by `.{{method}}(…)`; iterator helpers are lazy.'
	'no-unused-iterator-helper/suggestion': 'Use `.forEach()` to run the callback.'
}

fn (mut c Checker) lint_unicorn_no_unused_iterator_helper(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if finding := c.ununusediter_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ununusediter_discarded_expression ports getDiscardedExpression: the call with its wrappers when its
// value is not used, -1 when it is.
fn ununusediter_discarded_expression(t &estree.EsTree, call int) int {
	mut node := call
	mut parent := t.nodes[node].parent
	for parent >= 0 && (unb_is_ts_wrapper(t, parent)
		|| t.typ(parent) in [.await_expression, .chain_expression]) {
		node = parent
		parent = t.nodes[node].parent
	}
	if parent < 0 {
		return -1
	}
	is_discarded := match t.typ(parent) {
		.expression_statement {
			true
		}
		.unary_expression {
			(t.string_of(parent, .operator) or { '' }) == 'void'
		}
		.for_statement {
			t.node(parent, .init) or { -1 } == node || t.node(parent, .update) or { -1 } == node
		}
		else {
			false
		}
	}
	return if is_discarded { node } else { -1 }
}

// ununusediter_can_suggest_for_each ports canSuggestForEach: a `map()` with a callback and without
// types or an assertion on its result.
fn ununusediter_can_suggest_for_each(t &estree.EsTree, call int, method string, discarded int) bool {
	arguments := t.list(call, .arguments) or { return false }
	if method != 'map' || arguments.len != 1 || t.typ(arguments[0]) == .spread_element
		|| unb_has_type_arguments(t, call) {
		return false
	}
	mut expression := call
	for expression != discarded {
		expression = t.nodes[expression].parent
		if unb_is_ts_wrapper(t, expression) {
			return false
		}
	}
	return true
}

fn (mut c Checker) ununusediter_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	discarded := ununusediter_discarded_expression(t, node)
	if discarded < 0 {
		return none
	}
	mut visited := map[int]bool{}
	if !c.unuita_is_lazy_iterator_helper_call(mut ctx, node, mut visited) {
		return none
	}
	property := t.node(t.node(node, .callee)?, .property)?
	method := t.string_of(property, .name)?
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'no-unused-iterator-helper'
		data:       {
			'method': method
		}
	}
	if !ununusediter_can_suggest_for_each(t, node, method, discarded) {
		return finding
	}
	return c.uncollections_suggest(finding, 'no-unused-iterator-helper/suggestion', finding.data,
		[
			fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'forEach'),
		])
}
