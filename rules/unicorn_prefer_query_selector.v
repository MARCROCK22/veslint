module rules

import estree
import json2
import jsregexp
import time

// Port of the `unicorn/prefer-query-selector` rule of eslint-plugin-unicorn 81.0.2, with its option
// (allowWithVariables) and fix.

const updqs_messages = {
	'prefer-query-selector': 'Prefer `.{{replacement}}()` over `.{{method}}()`.'
}

struct UpdqsOptions {
	allow_with_variables bool
}

fn updqs_options(options []json2.Any) !UpdqsOptions {
	o := option_object(unicorn_prefer_query_selector, options, ['allowWithVariables'])!
	return UpdqsOptions{
		allow_with_variables: o.bool_value('allowWithVariables')!
	}
}

fn (mut c Checker) lint_unicorn_prefer_query_selector(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	opts := updqs_options(c.rule_options(unicorn_prefer_query_selector))!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['getElementById', 'getElementsByClassName', 'getElementsByTagName',
				'getElementsByName']
			arguments_length: 1
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		stats.checked++
		findings << c.updqs_problem(t, tokens, node, opts) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (c &Checker) updqs_problem(t &estree.EsTree, tokens &SourceTokens, node int, opts UpdqsOptions) ?Finding {
	callee := t.node(node, .callee)?
	property := t.node(callee, .property)?
	argument := unb_unwrap_ts(t, (t.list(node, .arguments)?)[0])
	if unc_is_node_value_not_dom_node(t, t.node(callee, .object)?) {
		return none
	}
	method := t.string_of(property, .name)?
	if opts.allow_with_variables && method in ['getElementById', 'getElementsByClassName']
		&& c.updqs_is_non_literal(t, argument) {
		return none
	}
	access := if method == 'getElementById' {
		-1
	} else {
		c.updqs_first_element_access(t, tokens, node)
	}
	replacement := if method == 'getElementById' || access >= 0 {
		'querySelector'
	} else {
		'querySelectorAll'
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-query-selector'
		data:       {
			'replacement': replacement
			'method':      method
		}
	}
	if !c.updqs_can_be_fixed(t, argument, method) {
		return finding
	}
	mut fixes := [
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, replacement),
	]
	is_null := c.unb_is_null_literal(t, argument)
	scoped := !undom_is_document_object(t, t.node(callee, .object)?) && !is_null
	if scoped || (method != 'getElementsByTagName' && !is_null) {
		fixes << fix_replace_range(t.nodes[argument].start, t.nodes[argument].end, updqs_selector_text(t,
			argument, method, scoped)?)
	}
	if access >= 0 {
		if t.typ(access) == .member_expression {
			fixes << c.unc_remove_member_property(t, tokens, access)?
		} else {
			fixes << c.un_remove_method_call(t, tokens, access)
		}
	}
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}
}

// updqs_is_non_literal ports isNonLiteralArgument.
fn (c &Checker) updqs_is_non_literal(t &estree.EsTree, node int) bool {
	if c.unb_is_null_literal(t, node) || un_is_string_literal(t, node)
		|| t.typ(node) == .binary_expression {
		return false
	}
	if t.typ(node) != .template_literal {
		return true
	}
	return (t.list(node, .expressions) or { []int{} }).len > 0
		&& !(t.list(node, .quasis) or { []int{} }).any(js_trim(undom_cooked(t, it)) != '')
}

fn updqs_words(value string) []string {
	mut out := []string{}
	mut word := []rune{}
	for ch in jsregexp.runes_of_string(value) {
		if !is_js_space(ch) {
			word << ch
		} else if word.len > 0 {
			out << jsregexp.string_of_runes(word)
			word = []rune{}
		}
	}
	if word.len > 0 {
		out << jsregexp.string_of_runes(word)
	}
	return out
}

// updqs_needs_escaping ports stringNeedsEscaping.
fn updqs_needs_escaping(value string, raw string) bool {
	return value.contains_any('\n\r"\'\\') || raw.contains_any('\\\n\r')
		|| [value, raw].any(it.contains('\u2028') || it.contains('\u2029'))
}

// updqs_can_be_fixed ports canBeFixed, canUseSelectorArgument and nameValueNeedsEscaping.
fn (c &Checker) updqs_can_be_fixed(t &estree.EsTree, node int, method string) bool {
	if c.unb_is_null_literal(t, node) {
		return true
	}
	// A string literal or a template without expressions.
	value := un_static_string_value(t, node) or { return false }
	if js_trim(value) == '' {
		return false
	}
	return match method {
		'getElementById' {
			undom_is_simple_identifier(value)
		}
		'getElementsByTagName' {
			value == '*' || undom_is_simple_identifier(value)
		}
		'getElementsByClassName' {
			updqs_words(value).all(undom_is_simple_identifier(it))
		}
		else {
			raw := if t.typ(node) == .literal {
				un_raw(t, node)
			} else {
				quasis := t.list(node, .quasis) or { return false }
				undom_template_raw(t, quasis[0])
			}
			!updqs_needs_escaping(value, raw)
		}
	}
}

// updqs_first_element_access ports getFirstElementAccess: `[0]`, `.at(0)` or `.item(0)` after the
// call, -1 for none.
fn (c &Checker) updqs_first_element_access(t &estree.EsTree, tokens &SourceTokens, node int) int {
	member := t.nodes[node].parent
	if !un_is_type(t, member, .member_expression) || t.node(member, .object) or { -1 } != node {
		return -1
	}
	mut access := -1
	if t.flag(member, .computed) or { false } {
		if !(t.flag(member, .optional) or { false })
			&& unb_is_number_literal_of(t, t.node(member, .property) or { -1 }, 0) {
			access = member
		}
	} else {
		call := t.nodes[member].parent
		if un_is_method_call(t, call,
			methods:          ['at', 'item']
			arguments_length: 1
			optional_call:    false
			optional_member:  false
		) && unb_is_number_literal_of(t, (t.list(call, .arguments) or { return -1 })[0], 0) {
			access = call
		}
	}
	if access < 0 || unb_is_left_hand_side(t, access) {
		return -1
	}
	_, call_end := c.un_parenthesized_range(t, tokens, node)
	return if un_has_comment_in_range(tokens, call_end, t.nodes[access].end) { -1 } else { access }
}

// updqs_selector_text ports getLiteralFix and getTemplateLiteralFix for an argument without
// expressions.
fn updqs_selector_text(t &estree.EsTree, node int, method string, scoped bool) ?string {
	value := un_static_string_value(t, node)?
	is_literal := t.typ(node) == .literal
	quote := if is_literal { un_raw(t, node)[..1] } else { '`' }
	selector := match method {
		'getElementById' {
			'#${value}'
		}
		'getElementsByClassName' {
			updqs_words(value).map('.${it}').join('')
		}
		'getElementsByName' {
			// Inside a template literal the quote of the selector does not matter: a `'`.
			if quote == "'" { '[name="${value}"]' } else { "[name='${value}']" }
		}
		else {
			value
		}
	}
	return '${quote}${if scoped { ':scope ' } else { '' }}${selector}${quote}'
}
