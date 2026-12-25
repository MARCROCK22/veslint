module rules

import estree
import time
import treesitter { node_start }

// Port of the `unicorn/prefer-group-by` rule of eslint-plugin-unicorn 81.0.2, with its fixes and its
// suggestion (it has no options). It reads the type of the receiver of `.reduce()`.

const ugroup_messages = {
	'prefer-group-by':            'Prefer `{{method}}()` over `Array#reduce()`.'
	'prefer-group-by-loop':       'Prefer `{{method}}()` over a `for-of` loop.'
	'replace-loop-with-group-by': 'Replace the loop with `{{method}}()`.'
}

// UgroupParts are the names of the grouping code: the result, the element and, in a callback, the
// index and the array (-1 for none).
struct UgroupParts {
	accumulator int
	element     int
	index       int = -1
	array       int = -1
}

// UgroupKey is what getKeyBinding gives: the statements after `const key = …`, and that key.
struct UgroupKey {
	statements []int
	expression int = -1
	identifier int = -1
}

fn ugroup_operator(t &estree.EsTree, node int) string {
	return t.string_of(node, .operator) or { '' }
}

// ugroup_references ports referencesIdentifier: the node reads a name (false for -1).
fn ugroup_references(t &estree.EsTree, node int, identifier int) bool {
	return identifier >= 0 && ugroup_references_name(t, node, upsp_name(t, identifier))
}

fn ugroup_references_name(t &estree.EsTree, node int, name string) bool {
	return unc_contains_node(t, node, fn [name] (t &estree.EsTree, node int) bool {
		return upsp_is_identifier_named(t, node, name) && un_is_reference_identifier(t, node)
	})
}

// ugroup_has_write ports hasWriteReference: the variable is written by something else than the name
// that declares it.
fn ugroup_has_write(tree &ScopeTree, t &estree.EsTree, v int, identifier int) bool {
	return v >= 0
		&& tree.variables[v].references.any(tree.references[it].write
			&& node_start(tree.references[it].identifier) != t.nodes[identifier].start)
}

// ugroup_expression is the expression of an ExpressionStatement, -1 for another statement.
fn ugroup_expression(t &estree.EsTree, statement int) int {
	return if t.typ(statement) == .expression_statement {
		t.node(statement, .expression) or { -1 }
	} else {
		-1
	}
}

// ugroup_single_declaration ports getSingleDeclaration: the declarator of `const name = …`.
fn ugroup_single_declaration(t &estree.EsTree, statement int) ?int {
	if t.typ(statement) != .variable_declaration
		|| (t.string_of(statement, .kind) or { '' }) != 'const' {
		return none
	}
	declarators := t.list(statement, .declarations)?
	if declarators.len != 1 || t.typ(t.node(declarators[0], .id)?) != .identifier {
		return none
	}
	t.node(declarators[0], .init)?
	return declarators[0]
}

// ugroup_local_names are the names of getLocalIdentifiers.
fn (mut c Checker) ugroup_local_names(root C.vt_node, t &estree.EsTree, statements []int) []string {
	mut out := []string{}
	for statement in statements {
		if t.typ(statement) == .variable_declaration {
			out << c.ugroup_declared_names(root, t, statement)
		}
	}
	return out
}

fn (mut c Checker) ugroup_declared_names(root C.vt_node, t &estree.EsTree, declaration int) []string {
	mut out := []string{}
	tree := c.scope_tree(root)
	for declarator in t.list(declaration, .declarations) or { []int{} } {
		for v in c.unarrays2_pattern_variables(root, t, t.node(declarator, .id) or { -1 }) {
			out << tree.variables[v].name
		}
	}
	return out
}

fn ugroup_references_callback_parts(t &estree.EsTree, node int, parts UgroupParts) bool {
	return ugroup_references(t, node, parts.accumulator) || ugroup_references(t, node, parts.index)
		|| ugroup_references(t, node, parts.array)
}

// ugroup_key_binding ports getKeyBinding; none when the key reads the names it cannot.
fn ugroup_key_binding(t &estree.EsTree, statements []int, parts UgroupParts) ?UgroupKey {
	if statements.len > 0 {
		if declarator := ugroup_single_declaration(t, statements[0]) {
			init := t.node(declarator, .init)?
			if ugroup_references_callback_parts(t, init, parts) {
				return none
			}
			return UgroupKey{
				statements: statements[1..]
				expression: init
				identifier: t.node(declarator, .id)?
			}
		}
	}
	return UgroupKey{
		statements: statements
	}
}

// ugroup_is_expected_key ports isExpectedKey.
fn (mut c Checker) ugroup_is_expected_key(t &estree.EsTree, key int, expected int, identifier int) bool {
	if identifier >= 0 {
		return un_is_same_identifier(t, key, identifier)
	}
	return !unuu_contains_optional_chain(t, key) && !unuu_contains_optional_chain(t, expected)
		&& c.un_is_same_reference(t, key, expected)
}

// ugroup_is_valid_key ports isValidKeyExpression.
fn ugroup_is_valid_key(t &estree.EsTree, key int, parts UgroupParts) bool {
	return !unuu_contains_optional_chain(t, key) && !ugroup_references_callback_parts(t, key, parts)
}

// ---- Object.groupBy()

// ugroup_object_member ports getObjectGroupMember: the `key` of `result[key]`, -1 for none.
fn ugroup_object_member(t &estree.EsTree, node int, accumulator int) int {
	if !un_is_member(t, node, computed: true, optional: false)
		|| !un_is_same_identifier(t, t.node(node, .object) or { -1 }, accumulator) {
		return -1
	}
	return t.node(node, .property) or { -1 }
}

// ugroup_object_initializer_key ports getObjectInitializerKey: the key of `result[key] ??= []` or
// `result[key] = result[key] ?? []`, -1 for none.
fn (mut c Checker) ugroup_object_initializer_key(t &estree.EsTree, expression int, parts UgroupParts) int {
	if !un_is_type(t, expression, .assignment_expression) {
		return -1
	}
	left := t.node(expression, .left) or { return -1 }
	right := t.node(expression, .right) or { return -1 }
	operator := ugroup_operator(t, expression)
	if operator in ['??=', '||='] && un_is_empty_array(t, right) {
		return ugroup_object_member(t, left, parts.accumulator)
	}
	if operator != '=' || t.typ(right) != .logical_expression
		|| ugroup_operator(t, right) !in ['||', '??']
		|| !un_is_empty_array(t, t.node(right, .right) or { return -1 }) {
		return -1
	}
	key := ugroup_object_member(t, left, parts.accumulator)
	return if key >= 0 && c.un_is_same_reference(t, left, t.node(right, .left) or { return -1 }) {
		key
	} else {
		-1
	}
}

// ugroup_is_push tells whether it is `….push(element)`.
fn ugroup_is_push(t &estree.EsTree, expression int, element int, objects []string) bool {
	return un_is_method_call(t, expression,
		objects:          objects
		methods:          ['push']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) && un_is_same_identifier(t, upsp_arguments(t, expression)[0], element)
}

// ugroup_object_push_key ports getObjectPushKey: the key of `result[key].push(element)` or
// `(result[key] ??= []).push(element)`, -1 for none.
fn (mut c Checker) ugroup_object_push_key(t &estree.EsTree, expression int, parts UgroupParts, require_initializer bool) int {
	if !ugroup_is_push(t, expression, parts.element, []) {
		return -1
	}
	object := unarrays2_object(t, expression)
	if t.typ(object) == .assignment_expression {
		return c.ugroup_object_initializer_key(t, object, parts)
	}
	return if require_initializer {
		-1
	} else {
		ugroup_object_member(t, object, parts.accumulator)
	}
}

// ugroup_object_key ports getObjectGroupByKey: the key of the groups, -1 for none.
fn (mut c Checker) ugroup_object_key(t &estree.EsTree, all_statements []int, parts UgroupParts) int {
	binding := ugroup_key_binding(t, all_statements, parts) or { return -1 }
	statements := binding.statements
	if statements.len == 1 {
		push_key := c.ugroup_object_push_key(t, ugroup_expression(t, statements[0]), parts, true)
		if push_key < 0 {
			return -1
		}
		key := if binding.expression >= 0 { binding.expression } else { push_key }
		return if c.ugroup_is_expected_key(t, push_key, key, binding.identifier)
			&& ugroup_is_valid_key(t, key, parts) {
			key
		} else {
			-1
		}
	}
	if statements.len != 2 {
		return -1
	}
	initializer_key := c.ugroup_object_initializer_key(t, ugroup_expression(t, statements[0]), parts)
	push_key := c.ugroup_object_push_key(t, ugroup_expression(t, statements[1]), parts, false)
	if initializer_key < 0 || push_key < 0 {
		return -1
	}
	key := if binding.expression >= 0 { binding.expression } else { initializer_key }
	return if c.ugroup_is_expected_key(t, initializer_key, key, binding.identifier)
		&& c.ugroup_is_expected_key(t, push_key, key, binding.identifier)
		&& ugroup_is_valid_key(t, key, parts) {
		key
	} else {
		-1
	}
}

// ---- Map.groupBy()

// ugroup_map_call_key ports getMapCallKey: the key of `result.get(key)`, -1 for none.
fn ugroup_map_call_key(t &estree.EsTree, expression int, accumulator int, method string) int {
	return if un_is_method_call(t, expression,
		objects:          [upsp_name(t, accumulator)]
		methods:          [method]
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		upsp_arguments(t, expression)[0]
	} else {
		-1
	}
}

// ugroup_is_map_get_push ports isMapGetPushExpression: `result.get(key).push(element)`.
fn (mut c Checker) ugroup_is_map_get_push(t &estree.EsTree, expression int, parts UgroupParts, key int, identifier int) bool {
	if !ugroup_is_push(t, expression, parts.element, []) {
		return false
	}
	get_key := ugroup_map_call_key(t, unarrays2_object(t, expression), parts.accumulator, 'get')
	return get_key >= 0 && c.ugroup_is_expected_key(t, get_key, key, identifier)
}

// ugroup_map_set_value is the value of `result.set(key, value)`, -1 for anything else.
fn (mut c Checker) ugroup_map_set_value(t &estree.EsTree, expression int, parts UgroupParts, key int, identifier int) int {
	if !un_is_method_call(t, expression,
		objects:          [upsp_name(t, parts.accumulator)]
		methods:          ['set']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) {
		return -1
	}
	arguments := upsp_arguments(t, expression)
	return if c.ugroup_is_expected_key(t, arguments[0], key, identifier) {
		arguments[1]
	} else {
		-1
	}
}

// ugroup_is_map_set_array ports isMapSetArrayExpression: `result.set(key, [element])`.
fn (mut c Checker) ugroup_is_map_set_array(t &estree.EsTree, expression int, parts UgroupParts, key int, identifier int) bool {
	value := c.ugroup_map_set_value(t, expression, parts, key, identifier)
	if !un_is_type(t, value, .array_expression) {
		return false
	}
	elements := t.list(value, .elements) or { return false }
	return elements.len == 1 && un_is_same_identifier(t, elements[0], parts.element)
}

// ugroup_map_if_else_key ports getMapIfElseGroupByKey:
// `if (result.has(key)) { result.get(key).push(element); } else { result.set(key, [element]); }`.
fn (mut c Checker) ugroup_map_if_else_key(t &estree.EsTree, statement int, parts UgroupParts, binding UgroupKey) int {
	if t.typ(statement) != .if_statement {
		return -1
	}
	consequent := t.node(statement, .consequent) or { return -1 }
	alternate := t.node(statement, .alternate) or { return -1 }
	if t.typ(consequent) != .block_statement || t.typ(alternate) != .block_statement {
		return -1
	}
	test_key := ugroup_map_call_key(t, t.node(statement, .test) or { return -1 }, parts.accumulator, 'has')
	if test_key < 0 {
		return -1
	}
	key := if binding.expression >= 0 { binding.expression } else { test_key }
	return if c.ugroup_is_expected_key(t, test_key, key, binding.identifier)
		&& c.ugroup_is_map_get_push(t, upsp_only_expression(t, consequent), parts, key, binding.identifier)
		&& c.ugroup_is_map_set_array(t, upsp_only_expression(t, alternate), parts, key, binding.identifier) {
		key
	} else {
		-1
	}
}

// ugroup_map_get_set_key ports getMapGetSetGroupByKey:
// `const group = result.get(key) ?? []; group.push(element); result.set(key, group);`.
fn (mut c Checker) ugroup_map_get_set_key(t &estree.EsTree, statements []int, parts UgroupParts, binding UgroupKey) int {
	if statements.len != 3 {
		return -1
	}
	// getMapGroupVariableDeclaration
	declarator := ugroup_single_declaration(t, statements[0]) or { return -1 }
	group := t.node(declarator, .id) or { return -1 }
	init := t.node(declarator, .init) or { return -1 }
	if t.typ(init) != .logical_expression || ugroup_operator(t, init) !in ['||', '??']
		|| !un_is_empty_array(t, t.node(init, .right) or { return -1 }) {
		return -1
	}
	get_key := ugroup_map_call_key(t, t.node(init, .left) or { return -1 }, parts.accumulator, 'get')
	if get_key < 0 {
		return -1
	}
	key := if binding.expression >= 0 { binding.expression } else { get_key }
	return if c.ugroup_is_expected_key(t, get_key, key, binding.identifier)
		&& ugroup_is_push(t, ugroup_expression(t, statements[1]), parts.element, [
			upsp_name(t, group),
		])
		&& un_is_same_identifier(t, c.ugroup_map_set_value(t, ugroup_expression(t, statements[2]), parts, key, binding.identifier), group) {
		key
	} else {
		-1
	}
}

// ugroup_map_key ports getMapGroupByKey: the key of the groups, -1 for none.
fn (mut c Checker) ugroup_map_key(t &estree.EsTree, statements []int, parts UgroupParts) int {
	binding := ugroup_key_binding(t, statements, parts) or {
		UgroupKey{
			statements: statements
		}
	}
	key := if binding.statements.len == 1 {
		c.ugroup_map_if_else_key(t, binding.statements[0], parts, binding)
	} else {
		c.ugroup_map_get_set_key(t, binding.statements, parts, binding)
	}
	return if key >= 0 && ugroup_is_valid_key(t, key, parts) { key } else { -1 }
}

// ---- both

// ugroup_is_sparse_array ports isSparseArrayReceiver: an array that may have holes, which `reduce()`
// skips.
fn ugroup_is_sparse_array(t &estree.EsTree, wrapped int) bool {
	node := un_unwrap_ts_expression(t, wrapped)
	return match t.typ(node) {
		.array_expression {
			(t.list(node, .elements) or { []int{} }).any(it < 0)
		}
		.new_expression {
			ugroup_is_array_of_length(t, node)
		}
		.member_expression {
			ugroup_is_sparse_array(t, t.node(node, .object) or { return false })
		}
		.call_expression {
			ugroup_is_array_of_length(t, node) || (un_is_type(t, t.node(node, .callee) or { -1 }, .member_expression)
				&& ugroup_is_sparse_array(t, unarrays2_object(t, node)))
		}
		else {
			false
		}
	}
}

// ugroup_is_array_of_length ports isSingleArgumentArrayConstruction.
fn ugroup_is_array_of_length(t &estree.EsTree, node int) bool {
	return upsp_is_identifier_named(t, t.node(node, .callee) or { -1 }, 'Array')
		&& upsp_arguments(t, node).len == 1
}

// ugroup_method ports getGroupByMethodForBinding: the method for the initial value of the result
// ('' for none), unless `declaration` (-1 for none) declares its `Object` or `Map`.
fn (mut c Checker) ugroup_method(root C.vt_node, t &estree.EsTree, initial_value int, declaration int) string {
	is_object := un_is_empty_object(t, initial_value) || (un_is_method_call(t, initial_value,
		objects:          ['Object']
		methods:          ['create']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) && c.unb_is_null_literal(t, upsp_arguments(t, initial_value)[0]))
	global := if is_object {
		'Object'
	} else if t.typ(initial_value) == .new_expression
		&& upsp_is_identifier_named(t, t.node(initial_value, .callee) or { -1 }, 'Map')
		&& upsp_arguments(t, initial_value).len == 0 {
		'Map'
	} else {
		return ''
	}
	return if declaration >= 0 && global in c.ugroup_declared_names(root, t, declaration) {
		''
	} else {
		'${global}.groupBy'
	}
}

// ugroup_call_text is the call of the fix, `Object.groupBy(array, element => key)`.
fn (c &Checker) ugroup_call_text(t &estree.EsTree, tokens &SourceTokens, method string, array int, element int, key int) string {
	name := c.un_text(t, element)
	parameter := if t.node(element, .type_annotation) != none
		|| (t.flag(element, .optional) or { false }) {
		'(${name})'
	} else {
		name
	}
	return '${method}(${c.un_parenthesized_text(t, tokens, array)}, ${parameter} => ${c.unc_concise_arrow_body_text(t, tokens, key)})'
}

// ---- Array#reduce()

// ugroup_callback_parts ports isGroupingCallback, with the parameters of the callback.
fn ugroup_callback_parts(t &estree.EsTree, node int) ?UgroupParts {
	if t.typ(node) !in [.arrow_function_expression, .function_expression]
		|| (t.flag(node, .async) or { false }) || (t.flag(node, .generator) or { false })
		|| t.typ(t.node(node, .body)?) != .block_statement {
		return none
	}
	parameters := t.list(node, .params)?
	if parameters.len !in [2, 3, 4] || parameters.any(t.typ(it) != .identifier) {
		return none
	}
	for i, parameter in parameters {
		if parameters[..i].any(un_is_same_identifier(t, it, parameter)) {
			return none
		}
	}
	return UgroupParts{
		accumulator: parameters[0]
		element:     parameters[1]
		index:       if parameters.len > 2 { parameters[2] } else { -1 }
		array:       if parameters.len > 3 { parameters[3] } else { -1 }
	}
}

// ugroup_has_function_reference ports hasFunctionSpecificReference: `this`, `new.target`, `arguments`
// or the name of the function.
fn ugroup_has_function_reference(t &estree.EsTree, node int, function int) bool {
	name := upsp_name(t, t.node(function, .id) or { -1 })
	return ugroup_references_name(t, node, 'arguments')
		|| (name != '' && ugroup_references_name(t, node, name))
		|| unc_contains_node(t, node, fn (t &estree.EsTree, node int) bool {
			return t.typ(node) == .this_expression || (t.typ(node) == .meta_property
				&& upsp_is_identifier_named(t, t.node(node, .meta) or { -1 }, 'new')
				&& upsp_is_identifier_named(t, t.node(node, .property) or { -1 }, 'target'))
		})
}

// ugroup_reduce_problem ports getGroupByProblem.
fn (mut c Checker) ugroup_reduce_problem(mut ctx UnCtx, call int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, call,
		methods:          ['reduce']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	object := unarrays2_object(t, call)
	if unuu_contains_optional_chain(t, object) || ugroup_is_sparse_array(t, object)
		|| c.un_is_known_non_indexed_collection(mut ctx, object) {
		return none
	}
	arguments := upsp_arguments(t, call)
	callback := arguments[0]
	initial_value := arguments[1]
	parts := ugroup_callback_parts(t, callback)?
	element_variable := c.unarrays2_declared_variable(ctx.root, t, parts.element)
	if ugroup_has_write(c.scope_tree(ctx.root), t, element_variable, parts.element) {
		return none
	}
	declarator := unc_ancestor(t, call, [.variable_declarator])
	method := c.ugroup_method(ctx.root, t, initial_value, if declarator >= 0 {
		t.nodes[declarator].parent
	} else {
		-1
	})
	if method == '' {
		return none
	}
	body := t.list(t.node(callback, .body)?, .body)?
	// isReturnAccumulatorStatement
	if body.len == 0 || t.typ(body.last()) != .return_statement
		|| !un_is_same_identifier(t, t.node(body.last(), .argument) or { -1 }, parts.accumulator) {
		return none
	}
	statements := body[..body.len - 1]
	key := if method == 'Object.groupBy' {
		c.ugroup_object_key(t, statements, parts)
	} else {
		c.ugroup_map_key(t, statements, parts)
	}
	if key < 0
		|| c.ugroup_local_names(ctx.root, t, statements).any(ugroup_references_name(t, key, it)) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, unarrays2_property(t, call))
		message_id: 'prefer-group-by'
		data:       {
			'method': method
		}
	}
	// shouldSkipReduceFix
	is_function := t.typ(callback) == .function_expression
	if unb_has_type_arguments(t, call) || unb_has_type_arguments(t, initial_value)
		|| t.node(parts.accumulator, .type_annotation) != none
		|| t.node(callback, .return_type) != none || t.node(callback, .type_parameters) != none
		|| (is_function && upsp_name(t, parts.element) in ['await', 'yield'])
		|| (is_function && ugroup_has_function_reference(t, key, callback))
		|| un_has_side_effect(t, key)
		|| ctx.tokens.comments_inside(t.nodes[call].start, t.nodes[call].end).len > 0 {
		return finding
	}
	if declarator >= 0 {
		id := t.node(declarator, .id)?
		if t.node(id, .type_annotation) != none {
			return finding
		}
	}
	return c.unarrays2_with_fixes(finding, [
		unarrays2_replace(t, call, c.ugroup_call_text(t, ctx.tokens, method, object, parts.element,
			key)),
	])
}

// ---- for…of

// ugroup_for_of_element ports getForOfElement: the name of the element of a `for (const element of …)`
// that nothing writes and the iterated value does not read, -1 for none.
fn (mut c Checker) ugroup_for_of_element(root C.vt_node, t &estree.EsTree, loop int) int {
	if !un_is_type(t, loop, .for_of_statement) || (t.flag(loop, .await_) or { false }) {
		return -1
	}
	element := unarrays2_for_of_pattern(t, t.node(loop, .left) or { return -1 })
	if !un_is_type(t, element, .identifier) {
		return -1
	}
	v := c.unarrays2_declared_variable(root, t, element)
	tree := c.scope_tree(root)
	if v < 0 || ugroup_has_write(tree, t, v, element) {
		return -1
	}
	iterable := t.node(loop, .right) or { return -1 }
	if tree.variables[v].references.any(node_start(tree.references[it].identifier) >= t.nodes[iterable].start
		&& node_start(tree.references[it].identifier) < t.nodes[iterable].end) {
		return -1
	}
	return element
}

// ugroup_repeats_key ports the search of hasRepeatedSideEffectfulKey: the key again, outside itself.
fn (mut c Checker) ugroup_repeats_key(t &estree.EsTree, node int, key int) bool {
	if (t.nodes[node].end <= t.nodes[key].start || t.nodes[node].start >= t.nodes[key].end)
		&& c.un_is_same_reference(t, node, key) {
		return true
	}
	for child in t.children(node) {
		if c.ugroup_repeats_key(t, child, key) {
			return true
		}
	}
	return false
}

// ugroup_loop_fixes are the fixes of the loop, empty where the fixer aborts.
fn (mut c Checker) ugroup_loop_fixes(t &estree.EsTree, tokens &SourceTokens, declarator int, loop int, method string, parts UgroupParts, key int) []Fix {
	init := t.node(declarator, .init) or { return [] }
	iterable := t.node(loop, .right) or { return [] }
	end := if next := tokens.after(t.nodes[loop].end, false) { next.start } else { c.src.len }
	if un_has_comment_in_range(tokens, t.nodes[init].start, end)
		|| t.node(parts.accumulator, .type_annotation) != none || unb_has_type_arguments(t, init)
		|| unc_contains_node(t, key, fn (t &estree.EsTree, node int) bool {
			return t.typ(node) in [.await_expression, .yield_expression]
		}) {
		return []
	}
	if un_has_side_effect(t, key) {
		statements := t.list(t.node(loop, .body) or { return [] }, .body) or { return [] }
		for statement in statements {
			if c.ugroup_repeats_key(t, statement, key) {
				return []
			}
		}
	}
	return [
		unarrays2_replace(t, init, c.ugroup_call_text(t, tokens, method, iterable, parts.element, key)),
		// Without the loop the declaration is next to the statement that follows.
		c.unc_remove_statement(t, tokens, loop, loop, false),
	]
}

// ugroup_loop_problem ports getLoopGroupByProblem.
fn (mut c Checker) ugroup_loop_problem(ctx &UnCtx, declaration int) ?Finding {
	t := ctx.t
	if (t.string_of(declaration, .kind) or { '' }) !in ['const', 'let'] {
		return none
	}
	declarators := t.list(declaration, .declarations)?
	if declarators.len != 1 {
		return none
	}
	accumulator := t.node(declarators[0], .id)?
	init := t.node(declarators[0], .init)?
	if t.typ(accumulator) != .identifier {
		return none
	}
	method := c.ugroup_method(ctx.root, t, init, declaration)
	if method == '' {
		return none
	}
	loop := unc_next_node(t, declaration)
	element := c.ugroup_for_of_element(ctx.root, t, loop)
	if element < 0 {
		return none
	}
	body := t.node(loop, .body)?
	if t.typ(body) != .block_statement || un_is_same_identifier(t, accumulator, element)
		|| ugroup_references(t, t.node(loop, .right)?, accumulator) {
		return none
	}
	statements := t.list(body, .body)?
	local_names := c.ugroup_local_names(ctx.root, t, statements)
	if upsp_name(t, accumulator) in local_names || upsp_name(t, element) in local_names {
		return none
	}
	parts := UgroupParts{
		accumulator: accumulator
		element:     element
	}
	key := if method == 'Object.groupBy' {
		c.ugroup_object_key(t, statements, parts)
	} else {
		c.ugroup_map_key(t, statements, parts)
	}
	if key < 0 || local_names.any(ugroup_references_name(t, key, it)) {
		return none
	}
	data := {
		'method': method
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, loop)
		message_id: 'prefer-group-by-loop'
		data:       data
	}
	fixes := c.ugroup_loop_fixes(t, ctx.tokens, declarators[0], loop, method, parts, key)
	// A function that can run during the loop and reads the result would read it before it has a value.
	v := c.unarrays2_declared_variable(ctx.root, t, accumulator)
	return if v >= 0 && c.unc_is_referenced_by_nested_function(ctx.root, t, v, loop) {
		c.unarrays2_with_suggestion(finding, 'replace-loop-with-group-by', data, fixes)
	} else {
		c.unarrays2_with_fixes(finding, fixes)
	}
}

fn (mut c Checker) lint_unicorn_prefer_group_by(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.call_expression {
				stats.checked++
				findings << c.ugroup_reduce_problem(mut ctx, node) or { continue }
			}
			.variable_declaration {
				stats.checked++
				findings << c.ugroup_loop_problem(ctx, node) or { continue }
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}
