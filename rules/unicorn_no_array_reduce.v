module rules

import estree
import json2
import time

// Port of the `unicorn/no-array-reduce` rule of eslint-plugin-unicorn 81.0.2, with its option, its fix
// (a `for…of` loop) and its suggestion (`Math.sumPrecise()`).

const unared_messages = {
	'reduce':      '`Array#reduce()` is not allowed. Prefer other types of loop for readability.'
	'reduceRight': '`Array#reduceRight()` is not allowed. Prefer other types of loop for readability. You may want to call `Array#toReversed()` before looping it.'
	'sum-precise': 'Switch to `Math.sumPrecise()`.'
}

const unared_methods = ['reduce', 'reduceRight']

fn unared_options(options []json2.Any) !bool {
	o := option_object(unicorn_no_array_reduce, options, ['allowSimpleOperations'])!
	return o.bool_value('allowSimpleOperations')!
}

fn (mut c Checker) lint_unicorn_no_array_reduce(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	allow_simple_operations := unared_options(c.rule_options(unicorn_no_array_reduce))!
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
		// `[].{reduce,reduceRight}.{call,apply}()` and `Array.prototype.{reduce,reduceRight}.{call,apply}()`
		if unared_is_prototype_call(t, node) {
			method := unarrays1_object(t, node)
			property := t.node(method, .property) or { continue }
			findings << Finding{
				stmt:       c.es_tree_position(t, property)
				message_id: unarrays1_name(t, property)
			}
			continue
		}
		// `array.{reduce,reduceRight}()`
		if !un_is_method_call(t, node,
			methods:           unared_methods
			minimum_arguments: 1
			maximum_arguments: 2
			optional_call:     false
		) {
			continue
		}
		callback := unarrays1_arguments(t, node)[0]
		if un_is_node_value_not_function(t, callback) {
			continue
		}
		// isSimpleOperation
		if allow_simple_operations && unared_is_inline_callback(t, callback)
			&& un_is_type(t, un_function_return_expression(t, callback), .binary_expression) {
			continue
		}
		// Receivers known to be neither an array nor a typed array (a typed `Set`) are left.
		if c.un_should_skip_known_non_array_receiver(mut ctx, unarrays1_object(t, node)) {
			continue
		}
		property := unarrays1_property(t, node)
		mut finding := Finding{
			stmt:        c.es_tree_position(t, property)
			message_id:  unarrays1_name(t, property)
			suggestions: c.unared_sum_precise_suggestions(mut ctx, node)
		}
		if fix := c.unared_fix(mut ctx, node) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unared_is_prototype_call: `[].reduce.call(…)` without a second argument that is surely not a
// function, or `[].reduce.apply(…)`.
fn unared_is_prototype_call(t &estree.EsTree, node int) bool {
	if !un_is_method_call(t, node,
		methods:         ['call', 'apply']
		optional_call:   false
		optional_member: false
	) || !un_is_prototype_property(t, unarrays1_object(t, node), 'Array', unared_methods) {
		return false
	}
	arguments := unarrays1_arguments(t, node)
	return unarrays1_name(t, unarrays1_property(t, node)) == 'apply' || arguments.len < 2
		|| !un_is_node_value_not_function(t, arguments[1])
}

fn unared_is_inline_callback(t &estree.EsTree, node int) bool {
	return node >= 0 && t.typ(node) in [.arrow_function_expression, .function_expression]
}

// ---- Math.sumPrecise()

// unared_is_sum_callback ports isSumReduceCallback: `(accumulator, element) => accumulator + element`,
// also with a block body and with the operands in the other order.
fn unared_is_sum_callback(t &estree.EsTree, callback int) bool {
	if !unared_is_inline_callback(t, callback) {
		return false
	}
	params := t.list(callback, .params) or { return false }
	if params.len < 2 || t.typ(params[0]) != .identifier || t.typ(params[1]) != .identifier {
		return false
	}
	expression := un_function_return_expression(t, callback)
	if !un_is_type(t, expression, .binary_expression) || unarrays1_operator(t, expression) != '+' {
		return false
	}
	left := unarrays1_name(t, t.node(expression, .left) or { return false })
	right := unarrays1_name(t, t.node(expression, .right) or { return false })
	return left != '' && right != '' && left != right
		&& unarrays1_name(t, params[0]) in [left, right]
		&& unarrays1_name(t, params[1]) in [left, right]
}

// unared_sum_precise_suggestions ports getSumPreciseSuggestions.
fn (mut c Checker) unared_sum_precise_suggestions(mut ctx UnCtx, call int) []Suggestion {
	t := ctx.t
	arguments := unarrays1_arguments(t, call)
	callback := arguments[0]
	object := unarrays1_object(t, call)
	if !unared_is_sum_callback(t, callback) || unarrays1_flag(t, callback, .async)
		|| unarrays1_flag(t, callback, .generator) || un_has_optional_chain_element(t, object)
		|| unarrays1_flag(t, call, .optional)
		|| unarrays1_flag(t, t.node(call, .callee) or { return [] }, .optional)
		|| (arguments.len > 1 && !unb_is_number_literal_of(t, arguments[1], 0))
		|| ctx.tokens.comments_inside(t.nodes[call].start, t.nodes[call].end).len > 0 {
		return []
	}
	// `Math.sumPrecise()` throws on what is not a number: not for a sum that surely is not numeric.
	params := t.list(callback, .params) or { return [] }
	for parameter in params[..2] {
		if c.unb_is_known_non_target(t, parameter, unb_number_options(), mut ctx.types) {
			return []
		}
	}
	if c.unb_is_target(t, object, unb_bigint_typed_array_options(), mut ctx.types) {
		return []
	}
	return [
		Suggestion{
			message_id: 'sum-precise'
			fix:        fix_replace_range(t.nodes[call].start, t.nodes[call].end, 'Math.sumPrecise(${c.un_parenthesized_text(t, ctx.tokens, object)})')
		},
	]
}

// ---- the loop

// UnaredNames are the names the loop uses.
struct UnaredNames {
	result   string
	element  string
	index    string
	is_first string
	array    string
}

// unared_is_single_declarator_initializer ports isSingleDeclaratorVariableInitializer: the call is
// the value of `const name = …;` in a block or the program.
fn unared_is_single_declarator_initializer(t &estree.EsTree, call int) bool {
	declarator := t.nodes[call].parent
	if !un_is_type(t, declarator, .variable_declarator)
		|| t.node(declarator, .init) or { -1 } != call
		|| !un_is_type(t, t.node(declarator, .id) or { -1 }, .identifier) {
		return false
	}
	declaration := t.nodes[declarator].parent
	if !un_is_type(t, declaration, .variable_declaration)
		|| (t.string_of(declaration, .kind) or { '' }) != 'const'
		|| (t.list(declaration, .declarations) or { []int{} }).len != 1 {
		return false
	}
	parent := t.nodes[declaration].parent
	return un_is_type(t, parent, .program) || un_is_type(t, parent, .block_statement)
}

// unared_fix ports getFix.
fn (mut c Checker) unared_fix(mut ctx UnCtx, call int) ?Fix {
	t := ctx.t
	if unarrays1_name(t, unarrays1_property(t, call)) != 'reduce' || unarrays1_flag(t, call, .optional)
		|| unarrays1_flag(t, t.node(call, .callee)?, .optional)
		|| !unared_is_single_declarator_initializer(t, call) {
		return none
	}
	declaration := t.nodes[t.nodes[call].parent].parent
	if ctx.tokens.comments_inside(t.nodes[declaration].start, t.nodes[declaration].end).len > 0
		|| un_last_trailing_comment_on_same_line(t, ctx.tokens, t.nodes[declaration].end) != none {
		return none
	}
	return c.unared_loop(mut ctx, call, declaration)
}

// unared_has_reference_inside: a reference of the variable whose identifier is in the node reads it
// (hasReadReferenceInside) or writes it after its initialization (hasWriteReferenceInside).
fn (mut c Checker) unared_has_reference_inside(ctx &UnCtx, v int, node int, write bool) bool {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if write && (reference.init || !reference.write) {
			continue
		}
		if !write && !reference.read {
			continue
		}
		identifier := c.un_reference_node(t, reference.identifier) or { continue }
		if t.nodes[identifier].start >= t.nodes[node].start
			&& t.nodes[identifier].end <= t.nodes[node].end {
			return true
		}
	}
	return false
}

// unared_parameter_references ports getVariableReferences: the identifiers of the references of a
// parameter of the function whose scope is `scope`.
fn (mut c Checker) unared_parameter_references(ctx &UnCtx, scope int, parameter int) []int {
	t := ctx.t
	name := unarrays1_name(t, parameter)
	tree := c.scope_tree(ctx.root)
	v := if name == '' {
		-1
	} else {
		tree.find_variable(scope, name, t.nodes[parameter].start)
	}
	if v < 0 {
		return []
	}
	mut out := []int{}
	for r in tree.variables[v].references {
		out << c.un_reference_node(t, tree.references[r].identifier) or { continue }
	}
	return out
}

// UnaredMatch are the predicates given to hasParameterReferenceMatching.
enum UnaredMatch {
	any
	member_access
	member_access_or_argument
}

fn unared_is_member_object(t &estree.EsTree, identifier int) bool {
	parent := t.nodes[identifier].parent
	return un_is_type(t, parent, .member_expression)
		&& t.node(parent, .object) or { -1 } == identifier
}

fn unared_is_call_argument(t &estree.EsTree, identifier int) bool {
	parent := t.nodes[identifier].parent
	return un_is_type(t, parent, .call_expression) && identifier in unarrays1_arguments(t, parent)
}

// unared_has_parameter_reference ports hasParameterReferenceMatching: a reference of the parameter of
// the function in the expression, not in a function inside it, that matches.
fn (mut c Checker) unared_has_parameter_reference(ctx &UnCtx, function int, parameter_index int, expression int, wanted UnaredMatch) bool {
	t := ctx.t
	params := t.list(function, .params) or { return false }
	if params.len <= parameter_index {
		return false
	}
	scope := c.un_scope_of(ctx, function)
	for identifier in c.unared_parameter_references(ctx, scope, params[parameter_index]) {
		if t.nodes[identifier].start < t.nodes[expression].start
			|| t.nodes[identifier].end > t.nodes[expression].end
			|| c.un_scope_of(ctx, identifier) != scope {
			continue
		}
		matches := match wanted {
			.any {
				true
			}
			.member_access {
				unared_is_member_object(t, identifier)
			}
			.member_access_or_argument {
				unared_is_member_object(t, identifier) || unared_is_call_argument(t, identifier)
			}
		}
		if matches {
			return true
		}
	}
	return false
}

// unared_has_escaped_accumulator ports hasEscapedAccumulatorWithArrayInitialValue: the accumulator
// starts as the array itself, and the callback reads its members or gives it to a call.
fn (mut c Checker) unared_has_escaped_accumulator(ctx &UnCtx, call int, callback int, initial_value int) bool {
	t := ctx.t
	if !unared_is_inline_callback(t, callback) || initial_value < 0 {
		return false
	}
	expression := un_function_return_expression(t, callback)
	if expression < 0 {
		return false
	}
	// isArrayReference
	object := unarrays1_object(t, call)
	if !c.un_is_same_reference(t, initial_value, object) {
		initializer := c.un_const_initializer(ctx.root, t, initial_value) or { return false }
		if !c.un_is_same_reference(t, initializer, object) {
			return false
		}
	}
	return c.unared_has_parameter_reference(ctx, callback, 0, expression, .member_access_or_argument)
}

// unared_local_callback ports getLocalCallbackFunction: the function of a `const` declared before the
// identifier, -1 for none.
fn (mut c Checker) unared_local_callback(ctx &UnCtx, callback int) int {
	t := ctx.t
	def := c.upsp_first_definition(ctx, c.un_find_variable(ctx, callback)) or { return -1 }
	if def.kind != .variable || def.parent_kind != 'const' {
		return -1
	}
	declarator := c.unarrays1_declarator(ctx, def)
	if declarator < 0 || t.nodes[declarator].end > t.nodes[callback].start {
		return -1
	}
	init := t.node(declarator, .init) or { return -1 }
	return if unared_is_inline_callback(t, init) { init } else { -1 }
}

// unared_has_new_target is /new\s*\.\s*target\b/v.test(text).
fn unared_has_new_target(text string) bool {
	runes := text.runes()
	for i in 0 .. runes.len {
		if i + 3 > runes.len || runes[i..i + 3].string() != 'new' {
			continue
		}
		mut at := i + 3
		for at < runes.len && is_js_space(runes[at]) {
			at++
		}
		if at >= runes.len || runes[at] != `.` {
			continue
		}
		at++
		for at < runes.len && is_js_space(runes[at]) {
			at++
		}
		if at + 6 <= runes.len && runes[at..at + 6].string() == 'target' && (at + 6 == runes.len
			|| runes[at + 6] > 127 || !unarrays1_is_word_byte(u8(runes[at + 6]))) {
			return true
		}
	}
	return false
}

fn unared_is_method_property(t &estree.EsTree, node int) bool {
	return t.typ(node) == .property && unarrays1_flag(t, node, .method)
}

// unared_inline_text ports getInlineCallbackExpressionText: the expression the callback returns, with
// the names of the loop; none when it cannot be moved there.
fn (mut c Checker) unared_inline_text(ctx &UnCtx, callback int, loop UnaredNames) ?string {
	t := ctx.t
	params := t.list(callback, .params) or { return none }
	if unarrays1_flag(t, callback, .async) || unarrays1_flag(t, callback, .generator)
		|| params.len > 4 || params.any(t.typ(it) != .identifier)
		|| t.node(callback, .return_type) != none || t.node(callback, .type_parameters) != none
		|| params.any(t.node(it, .type_annotation) != none || unarrays1_flag(t, it, .optional)) {
		return none
	}
	// hasParameterWrite
	scope := c.un_scope_of(ctx, callback)
	tree := c.scope_tree(ctx.root)
	for parameter in params {
		if unb_has_write_after_initialization(tree, tree.find_variable(scope, unarrays1_name(t,
			parameter), t.nodes[parameter].start)) {
			return none
		}
	}
	callback_text := c.un_text(t, callback)
	if unarrays1_has_word(callback_text, 'arguments') || unarrays1_has_word(callback_text, 'this') {
		return none
	}
	expression := un_function_return_expression(t, callback)
	if expression < 0 || t.typ(expression) == .sequence_expression
		|| unc_contains_node(t, expression, unared_is_method_property)
		|| unc_has_direct_eval(t, expression) {
		return none
	}
	text := c.un_text(t, expression)
	if text.contains('=>') || unarrays1_has_word(text, 'class') || unarrays1_has_word(text, 'function')
		|| unared_has_new_target(text) {
		return none
	}
	if c.un_is_function_self_used_inside(ctx.root, t, callback)
		|| c.unared_has_parameter_reference(ctx, callback, 0, expression, .member_access) {
		return none
	}
	return c.unared_replaced_text(ctx, expression, params, scope, loop)
}

// unared_replaced_text ports getReplacedExpressionText.
fn (mut c Checker) unared_replaced_text(ctx &UnCtx, expression int, params []int, scope int, loop UnaredNames) ?string {
	t := ctx.t
	replacements := [loop.result, loop.element, loop.index, loop.array]
	mut fixes := []Fix{}
	for i, parameter in params {
		replacement := replacements[i]
		for identifier in c.unared_parameter_references(ctx, scope, parameter) {
			if c.un_scope_of(ctx, identifier) != scope {
				return none
			}
			parent := t.nodes[identifier].parent
			if replacement != unarrays1_name(t, identifier) && un_is_type(t, parent, .property)
				&& unarrays1_flag(t, parent, .shorthand) {
				return none
			}
			if replacement == loop.array && (unared_is_member_object(t, identifier)
				|| unared_is_call_argument(t, identifier)
				|| unared_is_inside_call(t, identifier, expression)) {
				return none
			}
			fixes << fix_replace_range(t.nodes[identifier].start, t.nodes[identifier].end, replacement)
		}
	}
	fixes.sort(a.start < b.start)
	mut text := ''
	mut last := t.nodes[expression].start
	for fix in fixes {
		// Two parameters of the same name.
		if fix.start < last {
			return none
		}
		text += c.src[last..fix.start] + fix.text
		last = fix.end
	}
	return text + c.src[last..t.nodes[expression].end]
}

// unared_is_inside_call ports isInsideCallExpression.
fn unared_is_inside_call(t &estree.EsTree, node int, boundary int) bool {
	mut parent := t.nodes[node].parent
	for parent >= 0 && parent != boundary {
		if t.typ(parent) == .call_expression {
			return true
		}
		parent = t.nodes[parent].parent
	}
	return false
}

// unared_loop_names ports getLoopVariableNames.
fn (mut c Checker) unared_loop_names(ctx &UnCtx, call int, result string, callback int) ?UnaredNames {
	t := ctx.t
	scope := c.un_scope_of(ctx, call)
	tree := c.scope_tree(ctx.root)
	params := if t.typ(callback) == .identifier {
		[]int{}
	} else {
		t.list(callback, .params) or { []int{} }
	}
	mut wanted := ['element', 'index', 'isFirst']
	for i in 1 .. 3 {
		if params.len > i && t.typ(params[i]) == .identifier {
			wanted[i - 1] = unarrays1_name(t, params[i])
		}
	}
	mut used := [result]
	for name in wanted {
		used << un_available_variable_name(tree, name, [scope], fn [used] (name string) bool {
			return name !in used
		})?
	}
	return UnaredNames{
		result:   result
		element:  used[1]
		index:    used[2]
		is_first: used[3]
		array:    c.un_parenthesized_text(t, ctx.tokens, unarrays1_object(t, call))
	}
}

// unared_is_safe_callback ports isSafeCallbackIdentifier: a named callback the loop can call.
fn (mut c Checker) unared_is_safe_callback(ctx &UnCtx, call int, callback int, initial_value int, array_variable int, result_variable int, loop UnaredNames) bool {
	t := ctx.t
	function := c.unared_local_callback(ctx, callback)
	if function < 0 || c.unared_has_reference_inside(ctx, array_variable, function, false)
		|| c.unared_has_reference_inside(ctx, result_variable, function, false)
		|| c.unared_has_escaped_accumulator(ctx, call, function, initial_value) {
		return false
	}
	expression := un_function_return_expression(t, function)
	if expression >= 0 && c.unared_has_parameter_reference(ctx, function, 3, expression, .any) {
		return false
	}
	return c.unared_inline_text(ctx, function, loop) or { '' } != ''
}

// unared_loop ports createFix.
fn (mut c Checker) unared_loop(mut ctx UnCtx, call int, declaration int) ?Fix {
	t := ctx.t
	arguments := unarrays1_arguments(t, call)
	callback := arguments[0]
	initial_value := if arguments.len > 1 { arguments[1] } else { -1 }
	object := unarrays1_object(t, call)
	id := t.node(t.nodes[call].parent, .id)?
	if t.typ(object) != .identifier
		|| !(unared_is_inline_callback(t, callback) || t.typ(callback) == .identifier)
		|| t.node(id, .type_annotation) != none || unb_has_type_arguments(t, call)
		|| (initial_value >= 0 && un_has_side_effect(t, initial_value)) {
		return none
	}
	tree := c.scope_tree(ctx.root)
	result_variable := c.un_find_variable(ctx, id)
	// hasUnsafeResultReference
	if result_variable < 0 || unb_has_write_after_initialization(tree, result_variable)
		|| c.unared_has_reference_inside(ctx, result_variable, call, false) {
		return none
	}
	// hasUnsupportedArrayReference
	array_variable := c.un_find_variable(ctx, object)
	array_definition := c.upsp_first_definition(ctx, array_variable)?
	if array_definition.kind != .variable || array_definition.parent_kind != 'const' {
		return none
	}
	array_declarator := c.unarrays1_declarator(ctx, array_definition)
	if array_declarator < 0 || t.nodes[array_declarator].end > t.nodes[declaration].start
		|| c.unared_has_reference_inside(ctx, array_variable, declaration, true)
		|| c.unared_has_reference_inside(ctx, array_variable, callback, false)
		|| c.unared_has_escaped_accumulator(ctx, call, callback, initial_value) {
		return none
	}
	// `reduce` without an initial value throws on an empty array, and no loop does that.
	if initial_value < 0 {
		array := c.un_const_initializer(ctx.root, t, object) or { -1 }
		if un_is_type(t, array, .array_expression)
			&& (t.list(array, .elements) or { []int{} }).all(it < 0) {
			return none
		}
	}
	loop := c.unared_loop_names(ctx, call, unarrays1_name(t, id), callback)?
	expression_text := if t.typ(callback) == .identifier {
		if !c.unared_is_safe_callback(ctx, call, callback, initial_value, array_variable, result_variable,
			loop) {
			return none
		}
		'${c.un_text(t, callback)}(${loop.result}, ${loop.element}, ${loop.index}, ${loop.array})'
	} else {
		c.unared_inline_text(ctx, callback, loop)?
	}
	if expression_text == '' {
		return none
	}
	indent := c.un_line_indent(t.nodes[declaration].start)
	unit := c.un_indent_unit(t, ctx.tokens)
	body_indent := indent + unit
	nested_indent := body_indent + unit
	mut lines := []string{}
	if initial_value >= 0 {
		lines << 'let ${loop.result} = ${c.un_parenthesized_text(t, ctx.tokens, initial_value)};'
	} else {
		// `reduce` starts with the first element that is present, which in a sparse array is not at
		// index 0: a flag tracks it.
		lines << 'let ${loop.result};'
		lines << '${indent}let ${loop.is_first} = true;'
	}
	lines << ''
	lines << '${indent}for (const [${loop.index}, ${loop.element}] of ${loop.array}.entries()) {'
	// `reduce` skips a hole, `entries()` gives `undefined` for it.
	lines << '${body_indent}if (!(${loop.index} in ${loop.array})) {'
	lines << '${nested_indent}continue;'
	lines << '${body_indent}}'
	lines << ''
	if initial_value < 0 {
		lines << '${body_indent}if (${loop.is_first}) {'
		lines << '${nested_indent}${loop.result} = ${loop.element};'
		lines << '${nested_indent}${loop.is_first} = false;'
		lines << '${nested_indent}continue;'
		lines << '${body_indent}}'
		lines << ''
	}
	lines << '${body_indent}${loop.result} = ${expression_text};'
	lines << '${indent}}'
	mut end := t.nodes[declaration].end
	if next := ctx.tokens.after(end, false) {
		if c.token_is(next, ';') {
			end = next.end
		}
	}
	return fix_replace_range(t.nodes[declaration].start, end, lines.join(un_linebreak(c.src)))
}
