module rules

import estree
import math
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-includes` rule of eslint-plugin-unicorn 81.0.2 (it has no options;
// rules/shared/simple-array-search-rule.js), with its fixes and suggestions. It also runs on the
// expressions of Vue templates (checkVueTemplate).

const upincl_messages = {
	'prefer-includes':                      'Use `.includes()`, rather than `.{{method}}()`, when checking for existence.'
	'prefer-includes-over-some/error':      'Use `.includes()` instead of `.some()` when checking value existence.'
	'prefer-includes-over-some/suggestion': 'Replace `.some()` with `.includes()`.'
}

// upincl_is_nan ports isNaNValue: the static value of the node is NaN.
fn (mut c Checker) upincl_is_nan(t &estree.EsTree, node int) bool {
	value := c.un_static_value(t, node)
	return value.found && value.value.kind == .number_ && math.is_nan(value.value.number)
}

// upincl_some_problem is the problem of `array.some(element => element === value)`.
fn (mut c Checker) upincl_some_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node, methods: ['some'], arguments_length: 1, optional_call: false) {
		return none
	}
	callback := upsp_arguments(t, node)[0]
	comparison := un_simple_compare_body(t, callback)?
	finding := c.un_simple_array_search(mut ctx, node, 'some', 'includes')?
	receiver := unarrays2_object(t, node)
	mut visited := map[int]bool{}
	if c.unuita_is_iterator_expression(mut ctx, receiver, mut visited)
		&& !c.unb_is_target(t, receiver, UnbTypeOptions{
			...unb_indexed_collection_options()
			allow_nullish_in_mixed_union: true
		}, mut ctx.types) {
		return none
	}
	// `===` never finds NaN, and `.includes()` does.
	parameter := (t.list(callback, .params) or { return none })[0]
	left := t.node(comparison, .left)?
	search_value := if un_is_same_identifier(t, left, parameter) {
		t.node(comparison, .right)?
	} else {
		left
	}
	return if c.upincl_is_nan(t, search_value) { none } else { finding }
}

// upincl_is_boolean_like_type ports isBooleanLikeType: `boolean` or `true`.
fn (mut c Checker) upincl_is_boolean_like_type(typ TypeResponse) !bool {
	if typ.intrinsic_name == 'boolean' || typ.flags & sbe_type_flag_boolean != 0 || is_true_literal(typ) {
		return true
	}
	if typ.flags & type_flag_union == 0 {
		return false
	}
	members := c.members_of(typ)!
	return members.any(is_true_literal(it))
		&& members.all(is_true_literal(it) || is_false_literal(it))
}

// upincl_is_array_or_tuple_type ports isArrayOrTupleType.
fn (mut c Checker) upincl_is_array_or_tuple_type(typ TypeResponse) !bool {
	return typ.flags & type_flag_union == 0 && !c.property(typ, 'includes')!.is_null()
		&& (c.is_array(typ)! || c.is_tuple(typ)!)
}

// upincl_boolean_problem is the problem of `booleans.some(Boolean)` written with a function:
// `booleans.some(value => value)`.
fn (mut c Checker) upincl_boolean_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node, methods: ['some'], arguments_length: 1, optional_call: false) {
		return none
	}
	callback := upsp_arguments(t, node)[0]
	expression := un_single_return_expression(t, callback)
	if expression < 0 {
		return none
	}
	parameter := (t.list(callback, .params) or { return none })[0]
	// getBooleanPredicateReference
	if t.typ(parameter) != .identifier || !(un_is_same_identifier(t, expression, parameter)
		|| (un_is_call(t, expression, names: ['Boolean'], arguments_length: 1, optional: false)
			&& un_is_same_identifier(t, upsp_arguments(t, expression)[0], parameter))) {
		return none
	}
	parameter_type := c.un_ts_type(ctx, parameter)?
	receiver_type := c.un_ts_type(ctx, unarrays2_object(t, node))?
	if !(c.upincl_is_boolean_like_type(parameter_type) or { false })
		|| !(c.upincl_is_array_or_tuple_type(receiver_type) or { false }) {
		return none
	}
	property := unarrays2_property(t, node)
	mut fixes := []Fix{}
	if ctx.tokens.comments_inside(t.nodes[callback].start, t.nodes[callback].end).len == 0 {
		fixes << unarrays2_replace(t, property, 'includes')
		fixes << unarrays2_replace(t, callback, 'true')
	}
	return c.unarrays2_with_fixes(Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-includes-over-some/error'
	}, fixes)
}

// upincl_index_problem is the problem of `array.indexOf(value) !== -1` and the like.
fn (mut c Checker) upincl_index_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	operator := t.string_of(node, .operator)?
	is_last := upsp_is_method_named(t, left, 'lastIndexOf')
	if !is_last && !upsp_is_method_named(t, left, 'indexOf') {
		return none
	}
	// `indexOf()` only gives -1 or an index, so `<= -1` is `=== -1` too.
	if !(operator in ['!==', '!=', '>', '===', '==', '<='] && unc_is_negative_one(t, right))
		&& !(operator in ['>=', '<'] && unb_is_number_literal_of(t, right, 0)) {
		return none
	}
	target := unarrays2_object(t, left)
	if t.typ(target) == .identifier && upsp_name(t, target) in ['_', 'lodash', 'underscore'] {
		return none
	}
	mut arguments := upsp_arguments(t, left).clone()
	if arguments.len > 2 {
		return none
	}
	if arguments.len > 0 {
		// String#indexOf() makes a string of a RegExp, and String#includes() rejects it.
		if c.unb_is_reg_exp(t, arguments[0], true, mut ctx.types) && !c.un_is_array(mut ctx, target)
			&& !c.un_is_known_non_string(mut ctx, target) {
			return none
		}
		// `indexOf()` never finds NaN.
		if c.upincl_is_nan(t, arguments[0]) {
			return none
		}
	}
	// `lastIndexOf()` searches backward from its second argument, which a spread can hide.
	if is_last && (arguments.len > 1 || arguments.any(t.typ(it) == .spread_element)) {
		return none
	}
	property := unarrays2_property(t, left)
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-includes'
		data:       {
			'method': upsp_name(t, property)
		}
	}
	if arguments.len == 2 && unb_is_number_literal_of(t, arguments[1], 0) {
		arguments.delete_last()
	}
	mut preserved := [c.unb_parenthesized_range(t, tokens, target)]
	preserved << arguments.map(c.unb_parenthesized_range(t, tokens, it))
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), preserved, false) {
		return finding
	}
	is_negative := operator in ['===', '==', '<', '<=']
	object := c.un_member_object_text(t, tokens, target, if is_negative { target } else { node })
	texts := arguments.map(c.unb_call_argument_text(t, tokens, it))
	mut replacement := '${object}.includes(${texts.join(', ')})'
	if is_negative {
		replacement = '!${replacement}'
		if c.unb_should_add_parens_to_unary_replacement(t, tokens, node) {
			replacement = '(${replacement})'
			if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), replacement) {
				replacement = ';${replacement}'
			}
		}
	}
	mut fixes := [unarrays2_replace(t, node, replacement)]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	return c.unarrays2_with_fixes(finding, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_includes(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut findings := c.vue_wrap_template(unicorn_prefer_includes, abs_path, mut stats)!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		typ := t.typ(node)
		if typ !in [.call_expression, .binary_expression] || !t.visits(node) {
			continue
		}
		stats.checked++
		if typ == .binary_expression {
			findings << c.upincl_index_problem(mut ctx, node) or { continue }
			continue
		}
		if finding := c.upincl_some_problem(mut ctx, node) {
			findings << finding
		}
		if finding := c.upincl_boolean_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
