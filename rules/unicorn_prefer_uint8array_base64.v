module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-uint8array-base64` rule of eslint-plugin-unicorn 81.0.2, with its option
// (`checkBufferDecoding`), fix and suggestion.

const uu8b_messages = {
	'prefer-uint8array-base64/options':         'Prefer native `toBase64()` options over manual base64 postprocessing.'
	'prefer-uint8array-base64/error':           'Prefer `{{replacement}}` over `{{value}}`.'
	'prefer-uint8array-base64/suggestion':      'Replace `{{value}}` with `{{replacement}}`.'
	'prefer-uint8array-base64/buffer-decoding': 'Prefer `Uint8Array.{{method}}()` over `Buffer.{{method}}()`, which returns a `Uint8Array`.'
}

// What stands for a search that is not a static text: nothing the rule looks for.
const uu8b_no_text = '?unknown'

struct Uu8bOptions {
	check_buffer_decoding bool
}

fn uu8b_options(options []json2.Any) !Uu8bOptions {
	o := option_object(unicorn_prefer_uint8array_base64, options, ['checkBufferDecoding'])!
	return Uu8bOptions{
		check_buffer_decoding: o.bool_value('checkBufferDecoding')!
	}
}

fn uu8b_static_type(value JsAny, t &estree.EsTree, node int) UnbKind {
	return if value.kind in [.undefined_, .null_] { UnbKind.nullish } else { UnbKind.non_target }
}

// uu8b_type_options are the options of getBufferType.
fn uu8b_type_options() UnbTypeOptions {
	return UnbTypeOptions{
		...unintl_buffer_options()
		allow_nullish_in_mixed_union:    true
		treat_mixed_union_as_non_target: true
		static_type_hook:                uu8b_static_type
	}
}

// uu8b_input_options are the options of getBufferType with bufferInputTypeCheckerOverrides.
fn uu8b_input_options() UnbTypeOptions {
	return UnbTypeOptions{
		...uu8b_type_options()
		non_target_node_hook: unintl_non_buffer_input_hook
	}
}

// uu8b_encoding ports getBase64Encoding, '' for none.
fn uu8b_encoding(t &estree.EsTree, node int) string {
	if node < 0 {
		return ''
	}
	encoding := unweb_js_lower(un_static_string_value(t, node) or { return '' })
	return if encoding in ['base64', 'base64url'] { encoding } else { '' }
}

// uu8b_transparent_operand is the operand of an `await` or an optional chain, -1 for another node.
fn uu8b_transparent_operand(t &estree.EsTree, node int) int {
	if un_is_type(t, node, .await_expression) {
		return unternary_node(t, node, .argument)
	}
	if un_is_type(t, node, .chain_expression) {
		return unternary_node(t, node, .expression)
	}
	return -1
}

// uu8b_unwrap_transparent ports unwrapTransparentExpression.
fn uu8b_unwrap_transparent(t &estree.EsTree, node int) int {
	mut current := unb_unwrap_ts(t, node)
	for {
		operand := uu8b_transparent_operand(t, current)
		if operand < 0 {
			break
		}
		current = unb_unwrap_ts(t, operand)
	}
	return current
}

fn uu8b_receiver(t &estree.EsTree, call int) int {
	return unternary_node(t, unternary_node(t, call, .callee), .object)
}

// uu8b_is_derived ports isDerivedFromBase64String.
fn (mut c Checker) uu8b_is_derived(t &estree.EsTree, from int) bool {
	mut node := uu8b_unwrap_transparent(t, from)
	for un_is_method_call(t, node) {
		if name := c.unitar_member_name(t, unternary_node(t, node, .callee)) {
			if name == 'toBase64' {
				return true
			}
		}
		node = uu8b_unwrap_transparent(t, uu8b_receiver(t, node))
	}
	return false
}

// uu8b_transformation ports getBase64Transformation: the character a `replace()` changes as base64url
// does, '' for none.
fn uu8b_transformation(t &estree.EsTree, node int) string {
	if !un_is_method_call(t, node,
		methods:          ['replace', 'replaceAll']
		arguments_length: 2
		computed:         false
		optional_call:    false
		optional_member:  false
	) {
		return ''
	}
	arguments := unternary_arguments(t, node)
	search := arguments[0]
	replacement := un_static_string_value(t, arguments[1]) or { return '' }
	property := unternary_node(t, unternary_node(t, node, .callee), .property)
	is_replace_all := unternary_name(t, property) == 'replaceAll'
	mut character := ''
	search_value := un_static_string_value(t, search) or { uu8b_no_text }
	if is_replace_all && search_value != uu8b_no_text {
		character = search_value
	} else {
		regex := t.get(search, .regex)
		if regex is estree.RegexInfo {
			is_global := regex.flags.contains('g')
			is_sticky := regex.flags.contains('y')
			if is_global && !is_sticky {
				if regex.pattern == '\\+' {
					character = '+'
				} else if regex.pattern == '\\/' {
					character = '/'
				}
			}
			if regex.pattern == '=+$' && !is_sticky && (is_global || !is_replace_all) {
				character = '='
			}
		}
	}
	is_known := (character == '+' && replacement == '-') || (character == '/' && replacement == '_')
		|| (character == '=' && replacement == '')
	return if is_known { character } else { '' }
}

// uu8b_is_base64_string ports isBase64StringExpression.
fn uu8b_is_base64_string(t &estree.EsTree, from int) bool {
	mut node := uu8b_unwrap_transparent(t, from)
	for uu8b_transformation(t, node) != '' {
		node = uu8b_unwrap_transparent(t, uu8b_receiver(t, node))
	}
	return un_is_method_call(t, node,
		methods:         ['toBase64']
		optional_call:   false
		optional_member: false
	)
}

// uu8b_is_known_string ports isKnownStringExpression.
fn (mut c Checker) uu8b_is_known_string(t &estree.EsTree, node int, mut types UnbTypeContext) bool {
	if c.unb_is_string(t, node, mut types) {
		return true
	}
	if unb_is_ts_wrapper(t, node) {
		return c.unb_kind_of(t, node, uu8b_type_options(), mut types) == .unknown
			&& c.uu8b_is_known_string(t, unternary_node(t, node, .expression), mut types)
	}
	operand := uu8b_transparent_operand(t, node)
	if operand >= 0 {
		return c.uu8b_is_known_string(t, operand, mut types)
	}
	return uu8b_is_base64_string(t, node) || (un_is_type(t, node, .logical_expression)
		&& c.uu8b_is_known_string(t, unternary_node(t, node, .left), mut types)
		&& c.uu8b_is_known_string(t, unternary_node(t, node, .right), mut types))
}

// uu8b_should_ignore_input ports shouldIgnoreBufferFromInput.
fn (mut c Checker) uu8b_should_ignore_input(t &estree.EsTree, node int, mut types UnbTypeContext) bool {
	if c.uu8b_is_known_string(t, node, mut types) {
		return false
	}
	if c.uu8b_is_derived(t, node) {
		return true
	}
	if unb_is_ts_wrapper(t, node) {
		return c.unb_kind_of(t, node, uu8b_input_options(), mut types) != .unknown
			|| c.uu8b_should_ignore_input(t, unternary_node(t, node, .expression), mut types)
	}
	operand := uu8b_transparent_operand(t, node)
	if operand >= 0 {
		return c.uu8b_should_ignore_input(t, operand, mut types)
	}
	if un_is_type(t, node, .logical_expression) {
		return c.uu8b_should_ignore_input(t, unternary_node(t, node, .left), mut types)
			|| c.uu8b_should_ignore_input(t, unternary_node(t, node, .right), mut types)
	}
	if un_is_type(t, node, .conditional_expression) {
		return c.uu8b_should_ignore_input(t, unternary_node(t, node, .consequent), mut types)
			|| c.uu8b_should_ignore_input(t, unternary_node(t, node, .alternate), mut types)
	}
	return c.unb_kind_of(t, node, uu8b_input_options(), mut types) != .unknown
}

// uu8b_is_possible_result ports isPossibleResultOf: the parent can give the value of the expression.
fn uu8b_is_possible_result(t &estree.EsTree, parent int, expression int) bool {
	if parent < 0 {
		return false
	}
	if unb_is_ts_wrapper(t, parent) {
		return unternary_node(t, parent, .expression) == expression
	}
	match t.typ(parent) {
		.chain_expression {
			return unternary_node(t, parent, .expression) == expression
		}
		.await_expression {
			return unternary_node(t, parent, .argument) == expression
		}
		.conditional_expression {
			return unternary_node(t, parent, .consequent) == expression
				|| unternary_node(t, parent, .alternate) == expression
		}
		.logical_expression {
			return unternary_node(t, parent, .left) == expression
				|| unternary_node(t, parent, .right) == expression
		}
		.sequence_expression {
			expressions := t.list(parent, .expressions) or { []int{} }
			return expressions.len > 0 && expressions[expressions.len - 1] == expression
		}
		.assignment_expression {
			return unternary_node(t, parent, .right) == expression
		}
		else {
			return false
		}
	}
}

// uu8b_is_chained ports isChainedExpression: the result is used through a member access.
fn uu8b_is_chained(t &estree.EsTree, node int) bool {
	mut expression := node
	for uu8b_is_possible_result(t, t.nodes[expression].parent, expression) {
		expression = t.nodes[expression].parent
	}
	parent := t.nodes[expression].parent
	return un_is_type(t, parent, .member_expression)
		&& unternary_node(t, parent, .object) == expression
}

// uu8b_options_problem ports getBase64OptionsProblem: `toBase64()` with replacements its options do.
fn (c &Checker) uu8b_options_problem(ctx &UnCtx, node int) ![]Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['toBase64']
		arguments_length: 0
		computed:         false
		optional_call:    false
		optional_member:  false
	) {
		return []
	}
	mut transformations := []string{}
	mut calls := []int{}
	mut outermost := node
	for {
		parent := t.nodes[outermost].parent
		if !un_is_type(t, parent, .member_expression)
			|| unternary_node(t, parent, .object) != outermost {
			break
		}
		call := t.nodes[parent].parent
		transformation := uu8b_transformation(t, call)
		if transformation == '' {
			break
		}
		if transformation in transformations {
			return []
		}
		transformations << transformation
		calls << call
		outermost = call
	}
	if calls.len == 0 || ('+' in transformations) != ('/' in transformations) {
		return []
	}
	mut settings := []string{}
	if '+' in transformations {
		settings << "alphabet: 'base64url'"
	}
	if '=' in transformations {
		settings << 'omitPadding: true'
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, outermost)
		message_id: 'prefer-uint8array-base64/options'
	}
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, outermost), [
		c.unb_parenthesized_range(t, ctx.tokens, node),
	], false) {
		return [finding]
	}
	last := un_last_token(t, ctx.tokens, node) or { return [finding] }
	mut fixes := [fix_insert_at(last.start, '{' + settings.join(', ') + '}')]
	for call in calls {
		fixes << c.un_remove_method_call(t, ctx.tokens, call)
	}
	has_fix, fix := c.merge_fixes(fixes)!
	return [Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	}]
}

// uu8b_from_problem is the problem of `Buffer.from(string, 'base64')`.
fn (mut c Checker) uu8b_from_problem(mut ctx UnCtx, node int) ![]Finding {
	t := ctx.t
	arguments := unternary_arguments(t, node)
	if !un_is_method_call(t, node, methods: ['from'], arguments_length: 2, computed: false) {
		return []
	}
	encoding := uu8b_encoding(t, arguments[1])
	callee := unternary_node(t, node, .callee)
	if encoding == '' || !c.upsp_is_buffer_reference(mut ctx, unternary_node(t, callee, .object))
		|| c.uu8b_should_ignore_input(t, arguments[0], mut ctx.types) {
		return []
	}
	written := un_static_string_value(t, arguments[1]) or { '' }
	mut suggestions := []Suggestion{}
	if !unternary_flag(t, node, .optional) && !unternary_flag(t, callee, .optional)
		&& !uu8b_is_chained(t, node)
		&& !c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, ctx.tokens, arguments[0]),
		], false) {
		mut fixes := c.unb_fix_space_around_keyword(t, ctx.tokens, callee)
		fixes << fix_replace_range(t.nodes[callee].start, t.nodes[callee].end, 'Uint8Array.fromBase64')
		if encoding == 'base64url' {
			fixes << fix_replace_range(t.nodes[arguments[1]].start, t.nodes[arguments[1]].end,
				"{alphabet: 'base64url'}")
		} else if fix := c.unb_remove_argument(t, ctx.tokens, arguments[1]) {
			fixes << fix
		}
		_, suggestion := c.suggestion('prefer-uint8array-base64/suggestion', {
			'value':       'Buffer.from()'
			'replacement': 'Uint8Array.fromBase64()'
		}, fixes)!
		suggestions << suggestion
	}
	return [
		Finding{
			stmt:        c.es_tree_position(t, callee)
			message_id:  'prefer-uint8array-base64/error'
			data:        {
				'value':       "Buffer.from(…, '${written}')"
				'replacement': 'Uint8Array.fromBase64()'
			}
			suggestions: suggestions
		},
	]
}

// uu8b_to_string_problem is the problem of `buffer.toString('base64')`.
fn (mut c Checker) uu8b_to_string_problem(mut ctx UnCtx, node int) []Finding {
	t := ctx.t
	if !un_is_method_call(t, node, methods: ['toString'], arguments_length: 1, computed: false) {
		return []
	}
	argument := unternary_arguments(t, node)[0]
	encoding := uu8b_encoding(t, argument)
	if encoding == '' {
		return []
	}
	callee := unternary_node(t, node, .callee)
	receiver := unternary_node(t, callee, .object)
	// isKnownNonBufferReceiver
	if c.unb_kind_of(t, receiver, uu8b_type_options(), mut ctx.types) == .non_target
		|| c.uu8b_is_known_string(t, receiver, mut ctx.types) || c.uu8b_is_derived(t, receiver) {
		return []
	}
	written := un_static_string_value(t, argument) or { '' }
	return [
		Finding{
			stmt:       c.es_tree_position(t, unternary_node(t, callee, .property))
			message_id: 'prefer-uint8array-base64/error'
			data:       {
				'value':       "toString('${written}')"
				'replacement': if encoding == 'base64url' {
					"Uint8Array#toBase64({alphabet: 'base64url', omitPadding: true})"
				} else {
					'Uint8Array#toBase64()'
				}
			}
		},
	]
}

// uu8b_call_problem is the listener of the calls: the first problem of the call.
fn (mut c Checker) uu8b_call_problem(mut ctx UnCtx, node int, options Uu8bOptions) ![]Finding {
	decoding := c.unintl_buffer_decoding_problem(mut ctx, node, 'fromBase64', 'prefer-uint8array-base64/buffer-decoding')!
	if decoding.len > 0 {
		return decoding
	}
	postprocessing := c.uu8b_options_problem(ctx, node)!
	if postprocessing.len > 0 {
		return postprocessing
	}
	if options.check_buffer_decoding {
		from := c.uu8b_from_problem(mut ctx, node)!
		if from.len > 0 {
			return from
		}
	}
	return c.uu8b_to_string_problem(mut ctx, node)
}

fn (mut c Checker) lint_unicorn_prefer_uint8array_base64(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	options := uu8b_options(c.rule_options(unicorn_prefer_uint8array_base64))!
	mut ctx := c.un_ctx(root, t, c.un_tokens(t), abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .call_expression {
			stats.checked++
			findings << c.uu8b_call_problem(mut ctx, node, options)!
		}
	}
	findings = undom_outer_first(findings)
	// The tracker reports on `Program:exit`.
	for reference in c.es_global_references(root, un_trace_map(['atob', 'btoa'], 'call')) {
		stats.checked++
		node := c.unintl_traced_node(t, reference) or { continue }
		callee := t.node(node, .callee) or { continue }
		name := reference.path.join('.')
		findings << Finding{
			stmt:       c.es_tree_position(t, callee)
			message_id: 'prefer-uint8array-base64/error'
			data:       {
				'value':       '${name}()'
				'replacement': if name == 'atob' {
					'Uint8Array.fromBase64()'
				} else {
					'Uint8Array#toBase64()'
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
