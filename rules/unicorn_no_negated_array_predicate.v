module rules

import estree
import time

// Port of the `unicorn/no-negated-array-predicate` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix. It runs on the expressions of a Vue template too.

const unnap_messages = {
	'no-negated-array-predicate': 'Prefer `Array#{{replacement}}()` with a negated predicate over negating `Array#{{method}}()`.'
}

fn (mut c Checker) lint_unicorn_no_negated_array_predicate(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := c.vue_wrap_template(unicorn_no_negated_array_predicate, abs_path, mut stats)!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .unary_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		if !unnap_is_negated(t, node) {
			continue
		}
		// `!foo.every(…)!` puts the `!` inside the non-null assertion.
		call := un_unwrap_ts_expression(t, t.node(node, .argument) or { continue })
		if !un_is_method_call(t, call,
			methods:           ['every', 'some']
			minimum_arguments: 1
			maximum_arguments: 2
			optional_call:     false
			optional_member:   false
		) || unb_has_type_arguments(t, call) {
			continue
		}
		callback := unarrays1_arguments(t, call)[0]
		returned := unnap_returned_expression(t, callback)
		// Resolving the receiver type is expensive, so it runs last.
		if returned < 0 || c.un_is_known_non_indexed_collection(mut ctx, unarrays1_object(t, call)) {
			continue
		}
		bang := un_first_token(t, tokens, node, 0) or { continue }
		after_bang := tokens.after(bang.end, false) or { continue }
		same_line := !c.parser_breaks_line(c.vue_wrap_source(bang.end, after_bang.start))
		keyword_parent := c.unb_unparenthesized_keyword_argument_parent(t, tokens, node)
		if un_is_type(t, keyword_parent, .yield_expression) && !same_line {
			continue
		}
		property := unarrays1_property(t, call)
		method := unarrays1_name(t, property)
		replacement := if method == 'every' { 'some' } else { 'every' }
		finding := Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'no-negated-array-predicate'
			data:       {
				'method':      method
				'replacement': replacement
			}
		}
		range, text := c.unnap_replacement_predicate(t, tokens, returned)
		// The tokens of a template are not the ones of sourceCode, and its statements have no fix.
		in_template := c.unb_template_snippet() != none
		predicate := if in_template { callback } else { returned }
		if c.unb_is_in_vue_template_statement(t, node)
			|| tokens.comments_exist_between(bang.end, after_bang.start)
			|| tokens.comments_inside(t.nodes[predicate].start, t.nodes[predicate].end).any(it.start >= range.start && it.end <= range.end) {
			findings << finding
			continue
		}
		argument := t.node(node, .argument) or { continue }
		needs_parens := !c.un_is_parenthesized(t, tokens, argument)
			&& c.unb_should_add_parens_to_expression_start(t, tokens, argument, node)
		mut fixes := [
			fix_remove_range(bang.start, bang.end),
			fix_replace_range(t.nodes[property].start, t.nodes[property].end, replacement),
			fix_replace_range(range.start, range.end, text),
		]
		if needs_parens {
			fixes << fix_insert_at(t.nodes[argument].start, '(')
			fixes << fix_insert_at(t.nodes[argument].end, ')')
		}
		if !same_line && unc_is_return_or_throw(t, keyword_parent) {
			fixes << c.un_add_parens_to_return_or_throw(t, tokens, keyword_parent)
		} else if !in_template {
			fixes << c.unb_fix_space_around_keyword(t, tokens, node)
			next := if needs_parens { '(' } else { c.token_text(after_bang) }
			if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), next) {
				fixes << fix_insert_at(t.nodes[node].start, ';')
			}
		}
		has_fix, fix := c.merge_fixes(fixes)!
		findings << Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unnap_is_negated ports isNegatedExpression.
fn unnap_is_negated(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .unary_expression) && unarrays1_operator(t, node) == '!'
}

// unnap_returned_expression ports getReturnedExpression: what the callback returns, -1 for none.
fn unnap_returned_expression(t &estree.EsTree, callback int) int {
	if !unb_is_function(t, callback) || unarrays1_flag(t, callback, .async)
		|| unarrays1_flag(t, callback, .generator) || t.node(callback, .return_type) != none
		|| t.node(callback, .type_parameters) != none {
		return -1
	}
	return un_function_return_expression(t, callback)
}

// unnap_replacement_predicate ports getReplacementPredicate: the range to replace, and the negated
// predicate.
fn (c &Checker) unnap_replacement_predicate(t &estree.EsTree, tokens &SourceTokens, node int) (UnRange, string) {
	if !unnap_is_negated(t, node) {
		start, end := c.un_parenthesized_range(t, tokens, node)
		return UnRange{start, end}, c.unb_negated_expression_text(t, tokens, node)
	}
	argument := t.node(node, .argument) or { node }
	range := UnRange{t.nodes[node].start, t.nodes[node].end}
	text := c.un_text(t, argument)
	parent := t.nodes[node].parent
	// needsParenthesesInConciseArrowBody
	if un_is_type(t, parent, .arrow_function_expression)
		&& t.node(parent, .body) or { -1 } == node && (t.typ(argument) == .sequence_expression
		|| unb_trim_start(text).starts_with('{')) {
		return range, '(${text})'
	}
	return range, text
}
