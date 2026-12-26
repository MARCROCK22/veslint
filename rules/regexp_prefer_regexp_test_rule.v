module rules

import estree
import time

// Port of the `regexp/prefer-regexp-test` rule of eslint-plugin-regexp 3.3.3 (it has no options), with
// its fix: a call of `match` of a string or of `exec` of a RegExp (by TypeScript's types) whose result
// is only used as a boolean (a condition, `!`, `Boolean(…)`, a comparison with null).

const regexp_prefer_regexp_test_messages = {
	'disallow': 'Use the `RegExp#test()` method instead of `{{target}}`, if you need a boolean.'
}

fn (mut c Checker) lint_regexp_prefer_regexp_test(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) != .call_expression || !rx_is_known_method_call(t, node, {
			'match': 1
			'exec':  1
		}) || !rxprt_is_use_boolean(t, node) {
			continue
		}
		stats.checked++
		callee := t.node(node, .callee) or { continue }
		object := t.node(callee, .object) or { continue }
		property := t.node(callee, .property) or { continue }
		if rx_method_name(t, node) == 'exec' {
			if !c.rx_is_regexp(root, t, abs_path, object) {
				continue
			}
			mut fixes := [
				fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'test'),
			]
			fixes << c.rxprt_convert_comparison(t, node)
			_, fix := c.merge_fixes(fixes)!
			findings << Finding{
				stmt:       c.es_tree_position(t, property)
				message_id: 'disallow'
				data:       {
					'target': 'RegExp#exec'
				}
				has_fix:    true
				fix:        fix
			}
			continue
		}
		if !c.rx_is_string(root, t, abs_path, object) {
			continue
		}
		argument := (t.list(node, .arguments) or { continue })[0]
		evaluated := c.rx_static_value(root, t, argument)
		mut is_regexp := evaluated.found && evaluated.value.kind == .regexp_
		if is_regexp {
			if js_regexp(evaluated.value).flags.contains('g') {
				continue
			}
		} else {
			is_regexp = c.rx_is_regexp(root, t, abs_path, argument)
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'disallow'
			data:       {
				'target': 'String#match'
			}
		}
		// `match` takes other arguments than a RegExp, `test` is not theirs.
		if is_regexp && !un_has_side_effect(t, callee) && !un_has_side_effect(t, argument) {
			tokens := c.un_tokens(t)
			open := c.un_token_after_punctuator(tokens, t.nodes[callee].end, '(') or { continue }
			close := un_last_token(t, tokens, node) or { continue }
			mut fixes := [
				fix_replace_range(t.nodes[object].start, t.nodes[object].end, c.src[open.end..close.start]),
				fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'test'),
				fix_replace_range(open.end, close.start, c.src[t.nodes[object].start..t.nodes[object].end]),
			]
			fixes << c.rxprt_convert_comparison(t, node)
			_, fix := c.merge_fixes(fixes)!
			finding = rx_with_fix(finding, fix)
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// rxprt_is_use_boolean ports isUseBoolean: the value of the expression is only used as a boolean.
fn rxprt_is_use_boolean(t &estree.EsTree, node int) bool {
	parent := rx_parent(t, node)
	if parent < 0 {
		return false
	}
	match t.typ(parent) {
		.unary_expression {
			return (t.string_of(parent, .operator) or { '' }) == '!'
		}
		.call_expression {
			callee := t.node(parent, .callee) or { return false }
			args := t.list(parent, .arguments) or { []int{} }
			return es_tree_is_specific_id(t, callee, 'Boolean') && args.len > 0 && args[0] == node
		}
		.if_statement, .conditional_expression, .while_statement, .do_while_statement,
		.for_statement {
			return (t.node(parent, .test) or { -1 }) == node
		}
		.binary_expression {
			return rxprt_is_comparison_to_null(t, parent)
		}
		.logical_expression {
			return (t.string_of(parent, .operator) or { '' }) in ['&&', '||']
				&& rxprt_is_use_boolean(t, parent)
		}
		else {
			return false
		}
	}
}

// rxprt_is_comparison_to_null ports isComparisonToNull: `=== null` or `!== null`.
fn rxprt_is_comparison_to_null(t &estree.EsTree, binary int) bool {
	if (t.string_of(binary, .operator) or { '' }) !in ['===', '!=='] {
		return false
	}
	right := t.node(binary, .right) or { return false }
	return t.typ(right) == .literal && t.prop(right, .regex) == none && t.prop(right, .bigint) == none
		&& t.get(right, .value) is estree.Null
}

// rxprt_convert_comparison ports convertComparison, for the comparison with null the call is in, if
// any: the operator and what follows it removed, and a `!` before for `===`.
fn (mut c Checker) rxprt_convert_comparison(t &estree.EsTree, call int) []Fix {
	comparison := rx_parent(t, call)
	if comparison < 0 || t.typ(comparison) != .binary_expression
		|| !rxprt_is_comparison_to_null(t, comparison) {
		return []
	}
	left := t.node(comparison, .left) or { return [] }
	right := t.node(comparison, .right) or { return [] }
	operator := t.string_of(comparison, .operator) or { return [] }
	tokens := c.un_tokens(t)
	mut token := tokens.before(t.nodes[right].start, false) or { return [] }
	for !c.token_is(token, operator) {
		token = tokens.before(token.start, false) or { return [] }
	}
	before := tokens.before(token.start, true) or { return [] }
	mut fixes := [fix_remove_range(before.end, t.nodes[comparison].end)]
	if operator == '===' {
		fixes << fix_insert_at(t.nodes[left].start, '!')
	}
	return fixes
}
