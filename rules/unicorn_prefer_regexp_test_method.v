module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-regexp-test` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix and its suggestion. It also runs on the expressions of Vue templates (checkVueTemplate).
// The file is not `unicorn_prefer_regexp_test.v`: V takes `*_test.v` as a test.

const upretest_messages = {
	'regexp-exec':   'Prefer `.test(…)` over `.exec(…)`.'
	'string-match':  'Prefer `RegExp#test(…)` over `String#match(…)`.'
	'string-search': 'Prefer `RegExp#test(…)` over `String#search(…)` when checking for existence.'
	'suggestion':    'Switch to `RegExp#test(…)`.'
}

// UpretestType is what the rule knows of the type of an expression.
enum UpretestType {
	string_
	regexp_
	other
	string_or_other
	regexp_or_other
	unknown
}

// UpretestCheck is a comparison around the call: `search(…) !== -1`, or the length of a match.
struct UpretestCheck {
	node   int = -1 // the comparison, or the length itself
	negate bool
	// length_node is the `.length` member, and comparison_left the left side of `length > 0`.
	length_node     int = -1
	comparison_left int = -1
}

// upretest_combine_union ports combineKnownTypes.
fn upretest_combine_union(types []UpretestType) UpretestType {
	if UpretestType.unknown in types {
		return .unknown
	}
	has_string := types.any(it in [.string_, .string_or_other])
	has_regexp := types.any(it in [.regexp_, .regexp_or_other])
	has_other := types.any(it in [.other, .string_or_other, .regexp_or_other])
	if has_string {
		return if has_regexp || has_other {
			UpretestType.string_or_other
		} else {
			UpretestType.string_
		}
	}
	if has_regexp {
		return if has_other { UpretestType.regexp_or_other } else { UpretestType.regexp_ }
	}
	return .other
}

// upretest_combine_intersection ports combineIntersectionTypes.
fn upretest_combine_intersection(types []UpretestType) UpretestType {
	for typ in [UpretestType.unknown, .regexp_, .string_] {
		if typ in types {
			return typ
		}
	}
	return .other
}

// upretest_static_type ports getStaticValueType.
fn (mut c Checker) upretest_static_type(mut ctx UnCtx, node int) UpretestType {
	t := ctx.t
	value := c.un_static_value_if_no_side_effects(mut ctx, node) or {
		mut visited := map[int]bool{}
		if c.un_has_potentially_mutable_member_access(mut ctx, node, mut visited) {
			static_value := c.un_static_value(t, node)
			if static_value.found && static_value.value.kind != .undefined_ {
				return .other
			}
		}
		return .unknown
	}
	return match value.value.kind {
		.string_ {
			.string_
		}
		.regexp_ {
			.regexp_
		}
		.undefined_ {
			if un_is_undefined(t, node) || (un_is_type(t, node, .unary_expression)
				&& (t.string_of(node, .operator) or { '' }) == 'void') {
				.other
			} else {
				.unknown
			}
		}
		.null_, .bigint_, .boolean_, .number_, .symbol_ {
			.other
		}
		else {
			.unknown
		}
	}
}

// upretest_annotation_type ports getTypeFromTypeAnnotation.
fn upretest_annotation_type(t &estree.EsTree, node int) UpretestType {
	if node < 0 {
		return .unknown
	}
	match t.typ(node) {
		.ts_type_annotation {
			return upretest_annotation_type(t, t.node(node, .type_annotation) or { -1 })
		}
		.ts_string_keyword {
			return .string_
		}
		.ts_literal_type {
			literal := t.node(node, .literal) or { return .other }
			return if un_static_string_value(t, literal) == none {
				UpretestType.other
			} else {
				UpretestType.string_
			}
		}
		.ts_type_reference {
			name := t.node(node, .type_name) or { return .unknown }
			if t.typ(name) != .identifier {
				return .unknown
			}
			return match t.string_of(name, .name) or { '' } {
				'String' { .string_ }
				'RegExp' { .regexp_ }
				'Array', 'ReadonlyArray' { .other }
				else { .unknown }
			}
		}
		.ts_union_type {
			types := t.list(node, .types) or { []int{} }
			return upretest_combine_union(types.map(upretest_annotation_type(t, it)))
		}
		.ts_intersection_type {
			types := t.list(node, .types) or { []int{} }
			return upretest_combine_intersection(types.map(upretest_annotation_type(t, it)))
		}
		.ts_big_int_keyword, .ts_boolean_keyword, .ts_never_keyword, .ts_null_keyword,
		.ts_number_keyword, .ts_object_keyword, .ts_symbol_keyword, .ts_undefined_keyword,
		.ts_void_keyword, .ts_array_type, .ts_type_literal, .ts_tuple_type, .ts_function_type,
		.ts_constructor_type {
			return .other
		}
		else {
			return .unknown
		}
	}
}

// upretest_ts_type ports getTypeFromTypeScriptType.
fn (mut c Checker) upretest_ts_type(typ TypeResponse, depth int) !UpretestType {
	if depth > 50 {
		return error('a type that is too deep')
	}
	if unc_is_unknown_type(typ) {
		return .unknown
	}
	if typ.flags & type_flag_type_parameter != 0 {
		constraint := c.base_constraint(typ)!
		return if constraint.is_null() {
			UpretestType.unknown
		} else {
			c.upretest_ts_type(constraint, depth + 1)!
		}
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		mut types := []UpretestType{}
		for member in c.members_of(typ)! {
			types << c.upretest_ts_type(member, depth + 1)!
		}
		return if typ.flags & type_flag_union != 0 {
			upretest_combine_union(types)
		} else {
			upretest_combine_intersection(types)
		}
	}
	if typ.intrinsic_name == 'string' || typ.flags & type_flag_string_literal != 0 {
		return .string_
	}
	symbol := c.unb_type_symbol(typ)!
	if !symbol.is_null() && symbol.name == 'RegExp' {
		return .regexp_
	}
	for base in c.unb_ts_base_types(typ)! {
		if c.upretest_ts_type(base, depth + 1)! == .regexp_ {
			return .regexp_
		}
	}
	return .other
}

// upretest_variable_type ports getTypeFromVariable.
fn (mut c Checker) upretest_variable_type(mut ctx UnCtx, node int, mut visited map[int]bool) UpretestType {
	t := ctx.t
	v := c.un_find_variable(ctx, node)
	if v < 0 || visited[v] {
		return .unknown
	}
	def := c.un_only_definition(ctx, v) or { return .unknown }
	name := c.es_index_of(t, def.name) or { -1 }
	if name >= 0 {
		annotation := upretest_annotation_type(t, t.node(name, .type_annotation) or { -1 })
		if annotation != .unknown {
			return annotation
		}
	}
	if def.kind != .variable || def.parent_kind != 'const' {
		return .unknown
	}
	init := c.es_index_of(t, def.init or { return .unknown }) or { return .unknown }
	visited[v] = true
	typ := c.upretest_type(mut ctx, init, mut visited)
	visited.delete(v)
	return typ
}

// upretest_type ports getExpressionType.
fn (mut c Checker) upretest_type(mut ctx UnCtx, node int, mut visited map[int]bool) UpretestType {
	t := ctx.t
	if un_is_regex_literal(t, node) || un_is_new(t, node, names: ['RegExp']) {
		return .regexp_
	}
	if c.un_is_string(mut ctx, node) {
		return .string_
	}
	match t.typ(node) {
		.identifier {
			typ := c.upretest_variable_type(mut ctx, node, mut visited)
			if typ != .unknown {
				return typ
			}
		}
		.ts_as_expression, .ts_satisfies_expression, .ts_type_assertion {
			annotation := upretest_annotation_type(t, t.node(node, .type_annotation) or { -1 })
			if annotation != .unknown {
				return annotation
			}
			return c.upretest_type(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
		}
		.ts_non_null_expression {
			return c.upretest_type(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return .unknown }
			return c.upretest_type(mut ctx, expressions.last(), mut visited)
		}
		.conditional_expression {
			consequent := c.upretest_type(mut ctx, t.node(node, .consequent) or { return .unknown }, mut
				visited)
			alternate := c.upretest_type(mut ctx, t.node(node, .alternate) or { return .unknown }, mut
				visited)
			return upretest_combine_union([consequent, alternate])
		}
		else {}
	}
	static_type := c.upretest_static_type(mut ctx, node)
	if static_type != .unknown {
		return static_type
	}
	if t.typ(node) in [.array_expression, .arrow_function_expression, .class_expression,
		.function_expression, .object_expression] {
		return .other
	}
	typ := c.un_ts_type(ctx, node) or { return .unknown }
	return c.upretest_ts_type(typ, 0) or { UpretestType.unknown }
}

// upretest_is_negated_boolean ports isNegatedBooleanValue: `!` is before the node, or before the
// logical expressions and Boolean() calls around it.
fn (mut c Checker) upretest_is_negated_boolean(ctx &UnCtx, start int) bool {
	t := ctx.t
	mut node := start
	for unb_is_logical_expression(t, t.nodes[node].parent) || c.un_is_boolean_call_argument(ctx, node) {
		node = t.nodes[node].parent
	}
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .unary_expression)
		&& (t.string_of(parent, .operator) or { '' }) == '!'
}

// upretest_length_check ports getLengthCheck: the length of the match is a condition.
fn (mut c Checker) upretest_length_check(ctx &UnCtx, node int) ?UpretestCheck {
	t := ctx.t
	length_node := t.nodes[node].parent
	if !un_is_member(t, length_node, properties: ['length'])
		|| t.node(length_node, .object)? != node {
		return none
	}
	mut check := length_node
	if un_is_type(t, t.nodes[length_node].parent, .chain_expression) {
		check = t.nodes[length_node].parent
	}
	if c.upretest_is_negated_boolean(ctx, check) {
		return none
	}
	if c.un_is_boolean_context(ctx, check) {
		return UpretestCheck{
			node:        check
			length_node: length_node
		}
	}
	parent := t.nodes[check].parent
	if un_is_type(t, parent, .binary_expression) && t.node(parent, .left)? == check
		&& t.string_of(parent, .operator)? == '>'
		&& unb_is_number_literal_of(t, t.node(parent, .right)?, 0)
		&& !c.upretest_is_negated_boolean(ctx, parent) && c.un_is_boolean_context(ctx, parent) {
		return UpretestCheck{
			node:            parent
			length_node:     length_node
			comparison_left: check
		}
	}
	return none
}

// upretest_search_check ports getSearchCheck: the index of the search is compared as an existence.
fn upretest_search_check(t &estree.EsTree, node int) ?UpretestCheck {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .binary_expression) || t.node(parent, .left)? != node {
		return none
	}
	operator := t.string_of(parent, .operator)?
	right := t.node(parent, .right)?
	is_zero := unb_is_number_literal_of(t, right, 0)
	is_negative_one := unc_is_negative_one(t, right)
	if (operator in ['!==', '!=', '>'] && is_negative_one) || (operator == '>=' && is_zero) {
		return UpretestCheck{
			node: parent
		}
	}
	if (operator in ['===', '=='] && is_negative_one) || (operator == '<' && is_zero) {
		return UpretestCheck{
			node:   parent
			negate: true
		}
	}
	return none
}

fn (mut c Checker) upretest_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	search_check := upretest_search_check(t, node) or { UpretestCheck{} }
	has_search := search_check.node >= 0
	// Which method it is goes before the context of the call: it is the cheap check.
	if !un_is_method_call(t, node,
		methods:          if has_search { ['search'] } else { ['exec', 'match'] }
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	length_check := c.upretest_length_check(ctx, node) or { UpretestCheck{} }
	has_length := length_check.node >= 0
	if !has_length && !has_search && !c.un_is_boolean_context(ctx, node) {
		return none
	}
	callee := t.node(node, .callee)?
	method_node := t.node(callee, .property)?
	object := t.node(callee, .object)?
	argument := un_argument_at(t, node, 0)
	method := t.string_of(method_node, .name)?
	is_exec := method == 'exec'
	string_node, regexp_node := if is_exec { argument, object } else { object, argument }
	// Moving the string into the argument would lose the short circuit of its optional chain.
	if method == 'match' && c.unb_has_unparenthesized_optional_chain_element(t, tokens, string_node) {
		return none
	}
	mut visited := map[int]bool{}
	string_type := c.upretest_type(mut ctx, string_node, mut visited)
	mut regexp_visited := map[int]bool{}
	regexp_type := c.upretest_type(mut ctx, regexp_node, mut regexp_visited)
	if string_type in [.regexp_, .regexp_or_other, .other]
		|| regexp_type in [.string_, .string_or_other, .other] {
		return none
	}
	message_id := match method {
		'exec' { 'regexp-exec' }
		'match' { 'string-match' }
		else { 'string-search' }
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, if is_exec { method_node } else { node })
		message_id: message_id
	}
	if !is_exec && c.unb_is_in_vue_template_statement(t, node) {
		return finding
	}
	mut fixes := [unarrays2_replace(t, method_node, 'test')]
	if !is_exec {
		// An inserted `!` already protects the start of the expression.
		fixes << c.unc_swap_object_and_argument(t, tokens, node, if search_check.negate {
			regexp_node
		} else {
			-1
		})
	}
	if has_length {
		// getLengthWrapperRemovalRanges
		_, object_end := c.un_parenthesized_range(t, tokens, node)
		mut ranges := [UnbRange{object_end, t.nodes[length_check.length_node].end}]
		if length_check.comparison_left >= 0 {
			_, left_end := c.un_parenthesized_range(t, tokens, length_check.comparison_left)
			ranges << UnbRange{left_end, t.nodes[length_check.node].end}
		}
		if ranges.any(un_has_comment_in_range(tokens, it.start, it.end)) {
			return finding
		}
		fixes << ranges.map(fix_remove_range(it.start, it.end))
		return c.unarrays2_with_suggestion(finding, 'suggestion', map[string]string{}, fixes)
	}
	if has_search {
		_, call_end := c.un_parenthesized_range(t, tokens, node)
		check_end := t.nodes[search_check.node].end
		if un_has_comment_in_range(tokens, call_end, check_end) {
			return finding
		}
		if search_check.negate {
			fixes << fix_insert_at(t.nodes[search_check.node].start, '!')
		}
		fixes << fix_remove_range(call_end, check_end)
	}
	// canAutofix. A parenthesized optional chain can be undefined, which only test() takes as a string.
	mut can_fix := false
	if un_is_regex_literal(t, regexp_node) {
		info := t.get(regexp_node, .regex)
		can_fix = info is estree.RegexInfo && !info.flags.contains('g') && !info.flags.contains('y')
	}
	if !can_fix {
		if value := c.unb_static_regexp(ctx.root, t, regexp_node) {
			can_fix = !value.flags.contains('g') && (!has_search || !value.flags.contains('y'))
		}
	}
	if can_fix && (is_exec || t.typ(unb_unwrap_ts(t, string_node)) != .chain_expression) {
		return c.unarrays2_with_fixes(finding, fixes)
	}
	return c.unarrays2_with_suggestion(finding, 'suggestion', map[string]string{}, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_regexp_test(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	mut findings := c.vue_wrap_template(unicorn_prefer_regexp_test, abs_path, mut stats)!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		if finding := c.upretest_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
