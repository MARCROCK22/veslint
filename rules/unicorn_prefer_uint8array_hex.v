module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-uint8array-hex` rule of eslint-plugin-unicorn 81.0.2, with its option
// (`checkBufferDecoding`), fix and suggestion.

const uu8h_messages = {
	'prefer-uint8array-hex/error':           'Prefer `{{replacement}}` over {{description}}.'
	'prefer-uint8array-hex/suggestion':      'Replace with `{{replacement}}`.'
	'prefer-uint8array-hex/buffer-decoding': 'Prefer `Uint8Array.{{method}}()` over `Buffer.{{method}}()`, which returns a `Uint8Array`.'
}

const uu8h_pair_patterns = ['..', '.{2}', '.{1,2}', '[0-9a-f]{2}', '[\\da-f]{2}']

struct Uu8hOptions {
	check_buffer_decoding bool
}

fn uu8h_options(options []json2.Any) !Uu8hOptions {
	o := option_object(unicorn_prefer_uint8array_hex, options, ['checkBufferDecoding'])!
	return Uu8hOptions{
		check_buffer_decoding: o.bool_value('checkBufferDecoding')!
	}
}

// ---- the types

fn uu8h_byte_array_hook(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	return unintl_buffer_hook(mut c, t, node, o, mut ctx, mut visited)
		|| un_is_method_call(t, node,
			objects:         ['Uint8Array']
			methods:         ['from', 'of', 'fromHex', 'fromBase64']
			computed:        false
			optional_call:   false
			optional_member: false
		)
}

fn uu8h_static_type(value JsAny, t &estree.EsTree, node int) UnbKind {
	return UnbKind.non_target
}

// uu8h_buffer_options are the options of getBufferType.
fn uu8h_buffer_options() UnbTypeOptions {
	return UnbTypeOptions{
		...unintl_buffer_options()
		prefer_type_reference_definitions: true
	}
}

// uu8h_byte_array_options are the options of getByteArrayType.
fn uu8h_byte_array_options() UnbTypeOptions {
	return UnbTypeOptions{
		...uu8h_buffer_options()
		target_type_names:        ['Buffer', 'Uint8Array']
		target_constructor_names: ['Uint8Array']
		target_node_hook:         uu8h_byte_array_hook
	}
}

// uu8h_decoding_options are the options of getByteArrayType with decodingTypeCheckerOverrides.
fn uu8h_decoding_options() UnbTypeOptions {
	return UnbTypeOptions{
		...uu8h_byte_array_options()
		static_type_hook:     uu8h_static_type
		non_target_node_hook: unintl_non_buffer_input_hook
	}
}

// uu8h_is_known_non_string ports isKnownNonStringInput.
fn (mut c Checker) uu8h_is_known_non_string(t &estree.EsTree, node int, mut types UnbTypeContext) bool {
	kind := c.unb_kind_of(t, node, uu8h_decoding_options(), mut types)
	return kind == .target || (kind == .non_target && !c.unb_is_string(t, node, mut types))
}

// ---- the forms

// uu8h_is_plain_call ports isPlainMethodCall.
fn uu8h_is_plain_call(t &estree.EsTree, node int, method string, count int) bool {
	return un_is_method_call(t, node,
		methods:          [method]
		arguments_length: count
		computed:         false
		optional_call:    false
		optional_member:  false
	)
}

// uu8h_receiver is `node.callee.object`.
fn uu8h_receiver(t &estree.EsTree, call int) int {
	return unternary_node(t, unternary_node(t, call, .callee), .object)
}

// uu8h_argument is an argument of a call, -1 for none.
fn uu8h_argument(t &estree.EsTree, call int, index int) int {
	arguments := unternary_arguments(t, call)
	return if index < arguments.len { arguments[index] } else { -1 }
}

fn uu8h_text(t &estree.EsTree, node int) ?string {
	if node < 0 {
		return none
	}
	return un_static_string_value(t, node)
}

fn uu8h_is_hex_encoding(t &estree.EsTree, node int) bool {
	text := uu8h_text(t, node) or { return false }
	return unweb_js_lower(text) == 'hex'
}

// uu8h_callback ports getCallback: the name of the only parameter of a function, and the expression it
// returns, -1 for none.
fn uu8h_callback(t &estree.EsTree, from int) (string, int) {
	node := unb_unwrap_ts(t, from)
	if node < 0 || t.typ(node) !in [.arrow_function_expression, .function_expression]
		|| unternary_flag(t, node, .async) || unternary_flag(t, node, .generator) {
		return '', -1
	}
	params := t.list(node, .params) or { return '', -1 }
	if params.len != 1 || t.typ(params[0]) != .identifier {
		return '', -1
	}
	expression := un_function_return_expression(t, node)
	if expression < 0 {
		return '', -1
	}
	return unternary_name(t, params[0]), unb_unwrap_ts(t, expression)
}

// uu8h_zero_prefixed ports getZeroPrefixedExpression, -1 for none.
fn uu8h_zero_prefixed(t &estree.EsTree, node int) int {
	if un_is_type(t, node, .binary_expression) && unternary_operator(t, node) == '+' {
		prefix := uu8h_text(t, unternary_node(t, node, .left)) or { '' }
		if prefix in ['0', '00'] {
			return unternary_node(t, node, .right)
		}
	}
	if un_is_type(t, node, .template_literal) {
		expressions := t.list(node, .expressions) or { return -1 }
		quasis := t.list(node, .quasis) or { return -1 }
		if expressions.len == 1 && quasis.len == 2 && undom_cooked(t, quasis[0]) in [
			'0',
			'00',
		]
			&& undom_cooked(t, quasis[1]) == '' {
			return expressions[0]
		}
	}
	return -1
}

// uu8h_is_encoding_callback ports isEncodingCallback.
fn uu8h_is_encoding_callback(t &estree.EsTree, node int) bool {
	parameter, expression := uu8h_callback(t, node)
	mut number_text := -1
	if uu8h_is_plain_call(t, expression, 'padStart', 2)
		&& unb_is_number_literal_of(t, uu8h_argument(t, expression, 0), 2)
		&& (uu8h_text(t, uu8h_argument(t, expression, 1)) or { '' }) == '0' {
		number_text = uu8h_receiver(t, expression)
	} else if uu8h_is_plain_call(t, expression, 'slice', 1) {
		index := uu8h_argument(t, expression, 0)
		if !un_is_type(t, index, .unary_expression) || unternary_operator(t, index) != '-'
			|| !unb_is_number_literal_of(t, unternary_node(t, index, .argument), 2) {
			return false
		}
		number_text = uu8h_zero_prefixed(t, uu8h_receiver(t, expression))
	} else {
		return false
	}
	if !uu8h_is_plain_call(t, number_text, 'toString', 1)
		|| !unb_is_number_literal_of(t, uu8h_argument(t, number_text, 0), 16) {
		return false
	}
	object := uu8h_receiver(t, number_text)
	return un_is_type(t, object, .identifier) && unternary_name(t, object) == parameter
}

// uu8h_is_decoding_callback ports isDecodingCallback.
fn uu8h_is_decoding_callback(t &estree.EsTree, node int) bool {
	parameter, expression := uu8h_callback(t, node)
	if !un_is_call(t, expression, names: ['parseInt'], arguments_length: 2, optional: false)
		&& !(uu8h_is_plain_call(t, expression, 'parseInt', 2)
			&& unternary_name(t, uu8h_receiver(t, expression)) == 'Number') {
		return false
	}
	first := uu8h_argument(t, expression, 0)
	return un_is_type(t, first, .identifier) && unternary_name(t, first) == parameter
		&& unb_is_number_literal_of(t, uu8h_argument(t, expression, 1), 16)
}

// uu8h_encoding_input ports getEncodingInput, -1 for none.
fn uu8h_encoding_input(t &estree.EsTree, node int) int {
	if !uu8h_is_plain_call(t, node, 'join', 1)
		|| (uu8h_text(t, uu8h_argument(t, node, 0)) or { '-' }) != '' {
		return -1
	}
	mapped := unb_unwrap_ts(t, uu8h_receiver(t, node))
	if uu8h_is_plain_call(t, mapped, 'from', 2)
		&& unternary_name(t, uu8h_receiver(t, mapped)) == 'Array'
		&& uu8h_is_encoding_callback(t, uu8h_argument(t, mapped, 1)) {
		return uu8h_argument(t, mapped, 0)
	}
	if uu8h_is_plain_call(t, mapped, 'call', 2)
		&& un_is_prototype_property(t, uu8h_receiver(t, mapped), 'Array', ['map'])
		&& uu8h_is_encoding_callback(t, uu8h_argument(t, mapped, 1)) {
		return uu8h_argument(t, mapped, 0)
	}
	if !uu8h_is_plain_call(t, mapped, 'map', 1)
		|| !uu8h_is_encoding_callback(t, uu8h_argument(t, mapped, 0)) {
		return -1
	}
	copied := unb_unwrap_ts(t, uu8h_receiver(t, mapped))
	if un_is_type(t, copied, .array_expression) {
		elements := t.list(copied, .elements) or { []int{} }
		if elements.len == 1 && un_is_type(t, elements[0], .spread_element) {
			return unternary_node(t, elements[0], .argument)
		}
	}
	if uu8h_is_plain_call(t, copied, 'from', 1)
		&& unternary_name(t, uu8h_receiver(t, copied)) == 'Array' {
		return uu8h_argument(t, copied, 0)
	}
	return -1
}

// uu8h_decoding_input ports getDecodingInput, -1 for none.
fn uu8h_decoding_input(t &estree.EsTree, node int) int {
	mut pairs := -1
	mut callback := -1
	is_from := unternary_name(t, uu8h_receiver(t, node)) == 'Uint8Array'
	if is_from && uu8h_is_plain_call(t, node, 'from', 2) {
		pairs = uu8h_argument(t, node, 0)
		callback = uu8h_argument(t, node, 1)
	} else if un_is_new(t, node, names: ['Uint8Array'], arguments_length: 1)
		|| (is_from && uu8h_is_plain_call(t, node, 'from', 1)) {
		mapped := unb_unwrap_ts(t, uu8h_argument(t, node, 0))
		if !uu8h_is_plain_call(t, mapped, 'map', 1) {
			return -1
		}
		pairs = uu8h_receiver(t, mapped)
		callback = uu8h_argument(t, mapped, 0)
	} else {
		return -1
	}
	if !uu8h_is_decoding_callback(t, callback) {
		return -1
	}
	pairs = unb_unwrap_ts(t, pairs)
	if un_is_type(t, pairs, .logical_expression) && unternary_operator(t, pairs) in [
		'??',
		'||',
	]
		&& un_is_empty_array(t, unternary_node(t, pairs, .right)) {
		pairs = unb_unwrap_ts(t, unternary_node(t, pairs, .left))
	}
	if !uu8h_is_plain_call(t, pairs, 'match', 1) {
		return -1
	}
	regex := t.get(uu8h_argument(t, pairs, 0), .regex)
	if regex is estree.RegexInfo {
		if regex.pattern in uu8h_pair_patterns && regex.flags.contains('g')
			&& regex.flags.contains_only('gisuv') {
			return uu8h_receiver(t, pairs)
		}
	}
	return -1
}

fn uu8h_is_immediately_accessed(t &estree.EsTree, node int) bool {
	outermost := unb_outermost_ts(t, node)
	parent := t.nodes[outermost].parent
	return un_is_type(t, parent, .member_expression)
		&& unternary_node(t, parent, .object) == outermost
}

// ---- the problems

// Uu8hReport is what getProblem does: decoding or encoding, with a fix, a suggestion or nothing.
@[params]
struct Uu8hReport {
	decoding       bool
	autofix        bool
	no_suggestions bool
}

// uu8h_fixes is the fixer of getProblem; none when it would lose a comment.
fn (c &Checker) uu8h_fixes(ctx &UnCtx, node int, input int, decoding bool) []Fix {
	t := ctx.t
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, ctx.tokens, input),
	], false) {
		return []
	}
	mut text := if decoding {
		'Uint8Array.fromHex(${c.un_parenthesized_text(t, ctx.tokens, input)})'
	} else {
		'${c.unb_member_object_text(t, ctx.tokens, input, node)}.toHex()'
	}
	start, end := t.nodes[node].start, t.nodes[node].end
	if c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(start, false), text) {
		text = ';${text}'
	}
	mut fixes := [fix_replace_range(start, end, text)]
	fixes << c.unb_fix_space_around_keyword(t, ctx.tokens, node)
	return fixes
}

// uu8h_problem ports getProblem (one problem or none).
fn (c &Checker) uu8h_problem(ctx &UnCtx, node int, input int, o Uu8hReport) ![]Finding {
	t := ctx.t
	if t.typ(input) == .super {
		return []
	}
	replacement := if o.decoding { 'Uint8Array.fromHex()' } else { 'Uint8Array#toHex()' }
	mut has_fix := false
	mut fix := Fix{}
	mut suggestions := []Suggestion{}
	if o.autofix || !o.no_suggestions {
		fixes := c.uu8h_fixes(ctx, node, input, o.decoding)
		if fixes.len > 0 {
			if o.autofix {
				has_fix, fix = c.merge_fixes(fixes)!
			} else {
				_, suggestion := c.suggestion('prefer-uint8array-hex/suggestion', {
					'replacement': replacement
				}, fixes)!
				suggestions << suggestion
			}
		}
	}
	return [
		Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'prefer-uint8array-hex/error'
			data:        {
				'replacement': replacement
				'description': if o.decoding { 'this hex decoding' } else { 'this hex encoding' }
			}
			has_fix:     has_fix
			fix:         fix
			suggestions: suggestions
		},
	]
}

// uu8h_node_problem is the listener of the calls and the `new`.
fn (mut c Checker) uu8h_node_problem(mut ctx UnCtx, node int, options Uu8hOptions) ![]Finding {
	t := ctx.t
	decoding := c.unintl_buffer_decoding_problem(mut ctx, node, 'fromHex', 'prefer-uint8array-hex/buffer-decoding')!
	if decoding.len > 0 {
		return decoding
	}
	encoding_input := uu8h_encoding_input(t, node)
	if encoding_input >= 0
		&& !un_is_type(t, unb_unwrap_ts(t, encoding_input), .chain_expression) {
		kind := c.unb_kind_of(t, encoding_input, uu8h_byte_array_options(), mut ctx.types)
		if kind != .non_target {
			return c.uu8h_problem(ctx, node, encoding_input, autofix: kind == .target)
		}
	}
	if uu8h_is_plain_call(t, node, 'toString', 1)
		&& uu8h_is_hex_encoding(t, uu8h_argument(t, node, 0)) {
		mut input := uu8h_receiver(t, node)
		kind := c.unb_kind_of(t, input, uu8h_buffer_options(), mut ctx.types)
		if kind == .non_target || un_is_type(t, unb_unwrap_ts(t, input), .chain_expression) {
			return []
		}
		if uu8h_is_plain_call(t, input, 'from', 1)
			&& c.upsp_is_buffer_reference(mut ctx, uu8h_receiver(t, input))
			&& c.unb_kind_of(t, uu8h_argument(t, input, 0), uu8h_byte_array_options(), mut ctx.types) == .target {
			input = uu8h_argument(t, input, 0)
		}
		return c.uu8h_problem(ctx, node, input, autofix: kind == .target)
	}
	if options.check_buffer_decoding && uu8h_is_plain_call(t, node, 'from', 2)
		&& uu8h_is_hex_encoding(t, uu8h_argument(t, node, 1))
		&& c.upsp_is_buffer_reference(mut ctx, uu8h_receiver(t, node))
		&& !c.uu8h_is_known_non_string(t, uu8h_argument(t, node, 0), mut ctx.types) {
		return c.uu8h_problem(ctx, node, uu8h_argument(t, node, 0),
			decoding:       true
			no_suggestions: uu8h_is_immediately_accessed(t, node)
		)
	}
	decoding_input := uu8h_decoding_input(t, node)
	if decoding_input >= 0
		&& !un_is_type(t, unb_unwrap_ts(t, decoding_input), .chain_expression) {
		return c.uu8h_problem(ctx, node, decoding_input, decoding: true)
	}
	return []
}

fn (mut c Checker) lint_unicorn_prefer_uint8array_hex(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	options := uu8h_options(c.rule_options(unicorn_prefer_uint8array_hex))!
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) in [.call_expression, .new_expression] {
			stats.checked++
			findings << c.uu8h_node_problem(mut ctx, node, options)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
