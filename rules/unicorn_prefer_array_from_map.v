module rules

import estree
import time

// Port of the `unicorn/prefer-array-from-map` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes and its suggestions. It reads types through the type checkers of
// utils/type-helpers.js (isArray).

const uamap_messages = {
	'prefer-array-from-map/error':      'Pass the mapping function to `Array.from()` directly.'
	'prefer-array-from-map/suggestion': 'Use the `Array.from()` mapping function argument.'
}

// uamap_is_followed_by_flat ports isFollowedByDefaultFlatCall: `node.flat()` or `node.flat(1)`.
fn uamap_is_followed_by_flat(t &estree.EsTree, node int) bool {
	member := t.nodes[node].parent
	if !un_is_type(t, member, .member_expression) || (t.node(member, .object) or { -1 }) != node {
		return false
	}
	call := t.nodes[member].parent
	if !un_is_type(t, call, .call_expression) || (t.node(call, .callee) or { -1 }) != member
		|| !un_is_method_call(t, call,
			methods:         ['flat']
			optional_call:   false
			optional_member: false
		) {
		return false
	}
	arguments := upsp_arguments(t, call)
	return arguments.len == 0 || (arguments.len == 1 && t.typ(arguments[0]) == .literal
		&& un_raw(t, arguments[0]) == '1')
}

// uamap_text ports getArrayFromText.
fn (c &Checker) uamap_text(ctx &UnCtx, iterable int, parameters string, body int) string {
	return 'Array.from(${c.un_parenthesized_text(ctx.t, ctx.tokens, iterable)}, ${parameters} => ${c.unc_concise_arrow_body_text(ctx.t, ctx.tokens, body)})'
}

// uamap_entries_receiver is `receiver` of `receiver.entries()`, -1 for anything else.
fn uamap_entries_receiver(t &estree.EsTree, node int) int {
	return if un_is_method_call(t, node,
		methods:          ['entries']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) {
		unarrays2_object(t, node)
	} else {
		-1
	}
}

// uamap_push_replacement ports getPushReplacement: `array.push(value)`.
fn (mut c Checker) uamap_push_replacement(mut ctx UnCtx, expression int, binding UpspForOfBinding, right int, array_name string, v int) ?string {
	t := ctx.t
	if !un_is_method_call(t, expression,
		methods:          ['push']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || !upsp_is_identifier_named(t, unarrays2_object(t, expression), array_name) {
		return none
	}
	pushed := upsp_arguments(t, expression)[0]
	if c.upofe_references_variable(ctx, v, pushed) || unc_contains_suspension_point(t, pushed) {
		return none
	}
	element := c.un_text(t, binding.element)
	if binding.index < 0 {
		if upsp_is_identifier_named(t, pushed, upsp_name(t, binding.element)) {
			return none
		}
		return c.uamap_text(ctx, right, element, pushed)
	}
	receiver := uamap_entries_receiver(t, right)
	if receiver < 0 {
		return none
	}
	index := c.un_text(t, binding.index)
	if c.un_is_array(mut ctx, receiver) {
		return c.uamap_text(ctx, receiver, '(${element}, ${index})', pushed)
	}
	return c.uamap_text(ctx, right, '([${index}, ${element}])', pushed)
}

// uamap_assignment_replacement ports getAssignmentReplacement: `array[index] = value`.
fn (mut c Checker) uamap_assignment_replacement(mut ctx UnCtx, expression int, binding UpspForOfBinding, right int, array_name string, v int) ?string {
	t := ctx.t
	receiver := uamap_entries_receiver(t, right)
	if binding.index < 0 || receiver < 0 || t.typ(expression) != .assignment_expression
		|| (t.string_of(expression, .operator) or { '' }) != '=' {
		return none
	}
	left := t.node(expression, .left)?
	value := t.node(expression, .right)?
	if t.typ(left) != .member_expression || !(t.flag(left, .computed) or { false })
		|| !upsp_is_identifier_named(t, t.node(left, .object)?, array_name)
		|| !upsp_is_identifier_named(t, t.node(left, .property)?, upsp_name(t, binding.index))
		|| !c.un_is_array(mut ctx, receiver) || c.upofe_references_variable(ctx, v, value)
		|| unc_contains_suspension_point(t, value) {
		return none
	}
	return c.uamap_text(ctx, receiver, '(${c.un_text(t, binding.element)}, ${c.un_text(t, binding.index)})',
		value)
}

// uamap_loop_problem ports getLoopProblem: `const array = []; for (const element of iterable)
// array.push(value);`.
fn (mut c Checker) uamap_loop_problem(mut ctx UnCtx, declaration int) ?Finding {
	t := ctx.t
	declarator := upsp_empty_array_declarator(t, declaration)
	if declarator < 0 || !c.unc_is_global_name_available(ctx.root, t, 'Array', declaration) {
		return none
	}
	loop := unc_next_statement(t, declaration)
	if !un_is_type(t, loop, .for_of_statement) || (t.flag(loop, .await_) or { false }) {
		return none
	}
	expression := upsp_only_expression(t, t.node(loop, .body)?)
	if expression < 0 {
		return none
	}
	binding := upsp_for_of_binding(t, loop)?
	left := t.node(loop, .left)?
	right := t.node(loop, .right)?
	id := t.node(declarator, .id)?
	array_name := upsp_name(t, id)
	v := c.unarrays2_declared_variable(ctx.root, t, id)
	if v < 0 || upsp_name(t, binding.element) == array_name
		|| (binding.index >= 0 && upsp_name(t, binding.index) == array_name)
		|| unc_contains_node(t, loop, unc_is_direct_eval_call)
		|| c.upofe_references_variable(ctx, v, right)
		|| c.unarrays2_writes_const_bindings(ctx.root, t, left) {
		return none
	}
	replacement := c.uamap_push_replacement(mut ctx, expression, binding, right, array_name, v) or {
		c.uamap_assignment_replacement(mut ctx, expression, binding, right, array_name, v)?
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, loop)
		message_id: 'prefer-array-from-map/error'
	}
	start := t.nodes[declaration].start
	end := t.nodes[loop].end
	if c.unb_would_remove_comments(ctx.tokens, UnbRange{start, end}, [], false) {
		return finding
	}
	kind := t.string_of(declaration, .kind) or { '' }
	fixes := [
		fix_replace_range(start, end, '${kind} ${c.unarrays2_variable_target_text(t, ctx.tokens, declarator)} = ${replacement};'),
	]
	// A function that reads the array during the loop would run before the array is initialized.
	return if c.unc_is_referenced_by_nested_function(ctx.root, t, v, loop) {
		c.unarrays2_with_suggestion(finding, 'prefer-array-from-map/suggestion', map[string]string{},
			fixes)
	} else {
		c.unarrays2_with_fixes(finding, fixes)
	}
}

// uamap_arguments_fixes ports getMapArgumentsFix: the mapper goes to the arguments of `Array.from()`;
// none where the parentheses of a call or a comment forbid it.
fn (c &Checker) uamap_arguments_fixes(t &estree.EsTree, tokens &SourceTokens, array_from int, map_call int) ?[]Fix {
	if c.un_is_parenthesized(t, tokens, array_from)
		|| c.un_is_parenthesized(t, tokens, t.node(map_call, .callee)?) {
		return none
	}
	from_closing := un_last_token(t, tokens, array_from)?
	before_from_closing := tokens.before(from_closing.start, false)?
	map_closing := un_last_token(t, tokens, map_call)?
	before_map_closing := tokens.before(map_closing.start, false)?
	arguments_start, _ := c.un_parenthesized_range(t, tokens, upsp_arguments(t, map_call)[0])
	insert_start := if c.token_is(before_from_closing, ',') {
		before_from_closing.start
	} else {
		from_closing.start
	}
	if c.unb_would_remove_comments(tokens, UnbRange{insert_start, arguments_start}, [], false) {
		return none
	}
	mut fixes := [fix_replace_range(insert_start, arguments_start, ', ')]
	if c.token_is(before_map_closing, ',') {
		fixes << fix_remove_range(before_map_closing.start, before_map_closing.end)
	}
	return fixes
}

// uamap_call_problem is the problem of `Array.from(iterable).map(mapper)`.
fn (mut c Checker) uamap_call_problem(ctx &UnCtx, map_call int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, map_call,
		methods:           ['map']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
		optional_member:   false
	) || unb_has_type_arguments(t, map_call) {
		return none
	}
	array_from := unarrays2_object(t, map_call)
	if !un_is_method_call(t, array_from,
		objects:          ['Array']
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || unb_has_type_arguments(t, array_from)
		|| !c.es_is_global_reference(ctx.root, t.ts_node(unarrays2_object(t, array_from))?)
		|| uamap_is_followed_by_flat(t, map_call) {
		return none
	}
	// isArrowFunctionWithSupportedParameters
	mapper := upsp_arguments(t, map_call)[0]
	if t.typ(mapper) != .arrow_function_expression {
		return none
	}
	parameters := t.list(mapper, .params) or { []int{} }
	if parameters.len > 2 || parameters.any(un_is_type(t, it, .rest_element)) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, unarrays2_property(t, map_call))
		message_id: 'prefer-array-from-map/error'
	}
	fixes := c.uamap_arguments_fixes(t, ctx.tokens, array_from, map_call) or { return finding }
	return c.unarrays2_with_suggestion(finding, 'prefer-array-from-map/suggestion', map[string]string{},
		fixes)
}

fn (mut c Checker) lint_unicorn_prefer_array_from_map(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.variable_declaration {
				stats.checked++
				findings << c.uamap_loop_problem(mut ctx, node) or { continue }
			}
			.call_expression {
				stats.checked++
				findings << c.uamap_call_problem(ctx, node) or { continue }
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
