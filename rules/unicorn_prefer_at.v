module rules

import estree
import time
import x.json2

// Port of the `unicorn/prefer-at` rule of eslint-plugin-unicorn 81.0.2, with its options
// (`getLastElementFunctions` and `checkAllIndexAccess`), its fixes and its suggestions. It reads types
// to leave the collections of the DOM, which have no `.at()`.

const upat_messages = {
	'negative-index':          'Prefer `.at(…)` over `[….length - index]`.'
	'index':                   'Prefer `.at(…)` over index access.'
	'string-char-at-negative': 'Prefer `String#at(…)` over `String#charAt(….length - index)`.'
	'string-char-at':          'Prefer `String#at(…)` over `String#charAt(…)`.'
	'string-substring':        'Prefer `String#at(…)` over `String#substring(…)` when getting one character.'
	'slice':                   'Prefer `.at(…)` over the first element from `.slice(…)`.'
	'get-last-function':       'Prefer `.at(-1)` over `{{description}}(…)` to get the last element.'
	'use-at':                  'Use `.at(…)`.'
}

struct UpatOptions {
	functions        []string // getLastElementFunctions
	check_all_access bool     // checkAllIndexAccess
}

fn upat_options(options []json2.Any) !UpatOptions {
	o := option_object(unicorn_prefer_at, options, ['getLastElementFunctions', 'checkAllIndexAccess'])!
	return UpatOptions{
		functions:        o.string_list('getLastElementFunctions')!
		check_all_access: o.bool_value('checkAllIndexAccess')!
	}
}

fn upat_is_unsupported_receiver(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return t.typ(node) in [.object_expression, .arrow_function_expression, .function_expression,
		.class_expression]
		|| (t.typ(node) == .literal && !un_is_string_literal(t, node))
}

// upat_is_obviously_non_array ports isObviouslyNonArrayReceiver.
fn (mut c Checker) upat_is_obviously_non_array(root C.vt_node, t &estree.EsTree, from int) bool {
	if upat_is_unsupported_receiver(t, from) {
		return true
	}
	initializer := c.un_const_initializer(root, t, un_unwrap_ts_expression(t, from)) or {
		return false
	}
	return upat_is_unsupported_receiver(t, initializer)
}

// upat_negative_integer ports isLiteralNegativeInteger: the number of `-number`, 0 for anything else.
fn upat_negative_integer(t &estree.EsTree, node int) f64 {
	if !un_is_type(t, node, .unary_expression) || (t.string_of(node, .operator) or { '' }) != '-' {
		return 0
	}
	argument := t.node(node, .argument) or { return 0 }
	value := t.get(argument, .value)
	if t.typ(argument) == .literal && value is f64 {
		number := JsAny{
			kind:   .number_
			number: value
		}
		if value > 0 && un_is_safe_integer(number) {
			return value
		}
	}
	return 0
}

// upat_first_element_method ports getFirstElementGetMethod: how the first (or last) element of the
// call is read, '' for none.
fn upat_first_element_method(t &estree.EsTree, node int) string {
	member := t.nodes[node].parent
	if !un_is_type(t, member, .member_expression) || (t.node(member, .object) or { -1 }) != node {
		return ''
	}
	if un_is_member(t, member, optional: false, computed: true)
		&& unb_is_number_literal_of(t, t.node(member, .property) or { -1 }, 0) {
		return if un_is_left_hand_side(t, member)
			|| unc_is_reference_context(t, un_outermost_chain_and_ts_expression(t, member)) {
			''
		} else {
			'zero-index'
		}
	}
	call := t.nodes[member].parent
	for method in ['shift', 'pop'] {
		if un_is_method_call(t, call,
			methods:          [method]
			arguments_length: 0
			optional_call:    false
			optional_member:  false
		) && (t.node(call, .callee) or { -1 }) == member {
			return method
		}
	}
	return ''
}

// upat_slice_result ports getSliceCallResult: the slice has one element, read in that way.
fn upat_slice_result(t &estree.EsTree, node int) string {
	arguments := upsp_arguments(t, node)
	start := upat_negative_integer(t, arguments[0])
	if start == 0 {
		return ''
	}
	method := upat_first_element_method(t, node)
	if method == '' {
		return ''
	}
	if arguments.len == 1 {
		return if start == 1 { method } else { '' }
	}
	end := upat_negative_integer(t, arguments[1])
	return if end != 0 && -end == -start + 1 { method } else { '' }
}

fn upat_is_dom_collection_expression(t &estree.EsTree, from int) bool {
	node := un_unwrap_chain_and_ts_expression(t, from)
	return un_is_member(t, node, properties: ['childNodes', 'children'])
		|| un_is_method_call(t, node,
			methods: ['getElementsByClassName', 'getElementsByName', 'getElementsByTagName',
				'getElementsByTagNameNS', 'querySelectorAll']
		)
}

// upat_is_dom_collection_node is the isTargetNode of isDomCollectionType.
fn upat_is_dom_collection_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return upat_is_dom_collection_expression(t, node) || (t.typ(node) == .chain_expression
		&& c.unb_get_type(t, t.node(node, .expression) or { return false }, *o, mut ctx, mut visited) == .target)
}

// upat_is_dom_collection ports isDomCollectionReceiver.
fn (mut c Checker) upat_is_dom_collection(mut ctx UnCtx, node int) bool {
	return upat_is_dom_collection_expression(ctx.t, node) || c.unb_is_target(ctx.t, node, UnbTypeOptions{
		family:                       .builtin
		target_type_names:            ['NodeList', 'NodeListOf', 'HTMLCollection', 'HTMLCollectionOf']
		allow_nullish_in_mixed_union: true
		target_node_hook:             upat_is_dom_collection_node
	}, mut ctx.types)
}

// upat_index_problem is the problem of `array[array.length - 1]`, or of any index with
// `checkAllIndexAccess`.
fn (mut c Checker) upat_index_problem(mut ctx UnCtx, node int, o UpatOptions) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	if !(t.flag(node, .computed) or { false }) || un_is_left_hand_side(t, node)
		|| unc_is_reference_context(t, un_outermost_chain_and_ts_expression(t, node)) {
		return none
	}
	index := t.node(node, .property)?
	object := t.node(node, .object)?
	length := c.upni_length_node(t, index, object) or { -1 }
	if length < 0 {
		if !o.check_all_access {
			return none
		}
		value := c.un_static_value_if_no_side_effects(mut ctx, index)?
		if !un_is_safe_non_negative_integer(value.value)
			|| c.upat_is_obviously_non_array(ctx.root, t, object) {
			return none
		}
	}
	if upsp_is_identifier_named(t, object, 'arguments') || c.upat_is_dom_collection(mut ctx, object) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, index)
		message_id: if length >= 0 { 'negative-index' } else { 'index' }
	}
	mut fixes := []Fix{}
	if length >= 0 {
		fixes << c.unarrays2_remove_length_node(t, tokens, length) or { return finding }
		// Only remove the space of `foo[foo.length - 1]`.
		if t.typ(index) == .binary_expression && (t.string_of(index, .operator) or { '' }) == '-'
			&& (t.node(index, .left) or { -1 }) == length {
			number := t.node(index, .right)?
			raw := un_raw(t, number)
			if t.typ(number) == .literal && raw != '' && raw.bytes().all(it.is_digit()) {
				minus := tokens.before(t.nodes[number].start, false)?
				between := c.src[minus.end..t.nodes[number].start]
				if c.token_is(minus, '-') && between != '' && between.runes().all(is_js_space(it)) {
					fixes << fix_remove_range(minus.end, t.nodes[number].start)
				}
			}
		}
	}
	mut opening := tokens.before(t.nodes[index].start, false)?
	for !c.token_is(opening, '[') {
		opening = tokens.before(opening.start, false)?
	}
	mut closing := tokens.after(t.nodes[index].end, false)?
	for !c.token_is(closing, ']') {
		closing = tokens.after(closing.end, false)?
	}
	fixes << fix_replace_range(opening.start, opening.end, if t.flag(node, .optional) or { false } {
		'at('
	} else {
		'.at('
	})
	fixes << fix_replace_range(closing.start, closing.end, ')')
	if c.un_is_in_unparenthesized_new_callee(t, tokens, node) {
		fixes << fix_insert_at(t.nodes[node].start, '(')
		fixes << fix_insert_at(t.nodes[node].end, ')')
	}
	return c.unarrays2_with_fixes(finding, fixes)
}

// upat_char_at_problem is the problem of `string.charAt(string.length - 1)`, or of any index with
// `checkAllIndexAccess`.
fn (mut c Checker) upat_char_at_problem(mut ctx UnCtx, node int, o UpatOptions) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['charAt']
		arguments_length: 1
		optional_call:    false
	) {
		return none
	}
	index := upsp_arguments(t, node)[0]
	length := c.upni_length_node(t, index, unarrays2_object(t, node)) or { -1 }
	if length < 0 {
		if !o.check_all_access {
			return none
		}
		// `charAt()` gives an empty string for a negative index, and `at()` counts from the end.
		if value := c.un_static_value_if_no_side_effects(mut ctx, index) {
			if value.value.kind != .symbol_ {
				is_negative := stv_binary_operation('<', value.value, JsAny{ kind: .number_ }) or {
					JsAny{}
				}
				if is_negative.kind == .boolean_ && is_negative.boolean {
					return none
				}
			}
		}
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, index)
		message_id: if length >= 0 { 'string-char-at-negative' } else { 'string-char-at' }
	}
	mut fixes := []Fix{}
	if length >= 0 {
		fixes << c.unarrays2_remove_length_node(t, ctx.tokens, length) or { return finding }
	}
	fixes << unarrays2_replace(t, unarrays2_property(t, node), 'at')
	return c.unarrays2_with_suggestion(finding, 'use-at', map[string]string{}, fixes)
}

// upat_substring_problem is the problem of `string.substring(index, index + 1)`.
fn (mut c Checker) upat_substring_problem(ctx &UnCtx, node int) ?Finding {
	t := ctx.t
	index := c.unarrays2_substring_index(t, node)
	if index < 0 {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'string-substring'
	}
	arguments := upsp_arguments(t, node)
	start, _ := c.un_parenthesized_range(t, ctx.tokens, arguments[0])
	_, end := c.un_parenthesized_range(t, ctx.tokens, arguments[1])
	if un_has_comment_in_range(ctx.tokens, start, end) {
		return finding
	}
	return c.unarrays2_with_suggestion(finding, 'use-at', map[string]string{}, [
		unarrays2_replace(t, unarrays2_property(t, node), 'at'),
		fix_replace_range(start, end, c.un_parenthesized_text(t, ctx.tokens, index)),
	])
}

// upat_slice_problem is the problem of `array.slice(-1)[0]` and the like.
fn (mut c Checker) upat_slice_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:           ['slice']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
	) {
		return none
	}
	method := upat_slice_result(t, node)
	if method == '' || c.upat_is_dom_collection(mut ctx, unarrays2_object(t, node)) {
		return none
	}
	member := t.nodes[node].parent
	element := if method == 'zero-index' { member } else { t.nodes[member].parent }
	property := unarrays2_property(t, node)
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'slice'
	}
	if un_has_comment_in_range(ctx.tokens, t.nodes[node].start, t.nodes[element].end) {
		return finding
	}
	mut fixes := [unarrays2_replace(t, property, 'at')]
	arguments := upsp_arguments(t, node)
	if arguments.len != 1 {
		_, start := c.un_parenthesized_range(t, ctx.tokens, arguments[0])
		closing := un_last_token(t, ctx.tokens, node)?
		fixes << fix_remove_range(start, closing.start)
	}
	if method == 'zero-index' {
		fixes << c.unc_remove_member_property(t, ctx.tokens, element)?
	} else {
		fixes << c.un_remove_method_call(t, ctx.tokens, element)
	}
	return c.unarrays2_with_fixes(finding, fixes)
}

// upat_function_problem is the problem of `_.last(array)`.
fn (mut c Checker) upat_function_problem(mut ctx UnCtx, node int, functions []string) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	if !un_is_call(t, node, arguments_length: 1, optional: false) {
		return none
	}
	callee := t.node(node, .callee)?
	mut matched := ''
	mut found := false
	for function in functions {
		if un_node_matches_name_or_path(t, callee, function) {
			matched = function
			found = true
			break
		}
	}
	if !found {
		return none
	}
	array := upsp_arguments(t, node)[0]
	if upsp_is_identifier_named(t, array, 'arguments') || c.upat_is_dom_collection(mut ctx, array) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, callee)
		message_id: 'get-last-function'
		data:       {
			'description': js_trim(matched)
		}
	}
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, tokens, array),
	], false) {
		return finding
	}
	mut fixed := '${c.un_member_object_text(t, tokens, array, node)}.at(-1)'
	if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), fixed) {
		fixed = ';${fixed}'
	}
	mut fixes := [unarrays2_replace(t, node, fixed)]
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	return c.unarrays2_with_fixes(finding, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_at(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	o := upat_options(c.rule_options(unicorn_prefer_at))!
	mut functions := o.functions.clone()
	functions << ['_.last', 'lodash.last', 'underscore.last']
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .member_expression {
			stats.checked++
			findings << c.upat_index_problem(mut ctx, node, o) or { continue }
		}
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if finding := c.upat_char_at_problem(mut ctx, node, o) {
			findings << finding
		}
		if finding := c.upat_substring_problem(ctx, node) {
			findings << finding
		}
		if finding := c.upat_slice_problem(mut ctx, node) {
			findings << finding
		}
		if finding := c.upat_function_problem(mut ctx, node, functions) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
