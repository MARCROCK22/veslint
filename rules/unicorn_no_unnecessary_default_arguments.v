module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-unnecessary-default-arguments` rule of eslint-plugin-unicorn 81.0.2. In a
// TypeScript file a fix that could change the types of the call is a suggestion (needsTypeReview).

const unuda_messages = {
	'arguments':        'Omit trailing arguments that match their parameter defaults.'
	'property':         'Property `{{name}}` matches its destructuring default.'
	'jsx-prop':         'Prop `{{name}}` matches the component’s destructuring default.'
	'remove-arguments': 'Remove these arguments (requires type review).'
	'remove-property':  'Remove this property (requires type review).'
	'remove-jsx-prop':  'Remove this prop (requires runtime review).'
}

const unuda_jsx_reserved_props = ['key', 'ref', '__self', '__source']

// The SyntaxKinds of TypeScript 7.1.2 the implementation of an imported function is read with.
const unuda_kind_numeric = u32(8)
const unuda_kind_bigint = u32(9)
const unuda_kind_string = u32(10)
const unuda_kind_template = u32(14)
const unuda_kind_false = u32(96)
const unuda_kind_null = u32(105)
const unuda_kind_true = u32(111)
const unuda_kind_type_query = u32(187)
const unuda_kind_object_pattern = u32(207)
const unuda_kind_type_assertion = u32(217)
const unuda_kind_parenthesized = u32(218)
const unuda_kind_arrow_function = u32(220)
const unuda_kind_prefix_unary = u32(225)
const unuda_kind_as = u32(235)
const unuda_kind_non_null = u32(236)
const unuda_kind_satisfies = u32(239)
const unuda_kind_variable_declaration = u32(261)
const unuda_kind_export_assignment = u32(278)

// NodeBuilderFlags.NoTruncation.
const unuda_no_truncation = 1

// UnudaParameter is what a call can leave out of a parameter: its default value, or those of the
// properties of its object pattern.
struct UnudaParameter {
	value      ?JsValue
	properties map[string]JsValue
}

struct UnudaCtx {
	root     C.vt_node
	t        &estree.EsTree
	tokens   &SourceTokens
	tree     &ScopeTree
	abs_path string
mut:
	stats    &Stats
	local    map[int][]UnudaParameter
	imported map[string][]UnudaParameter
}

fn (mut c Checker) lint_unicorn_no_unnecessary_default_arguments(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	mut calls := []int{}
	mut elements := []int{}
	for step in t.steps() {
		if step.leave {
			continue
		}
		if t.typ(step.node) == .call_expression {
			if unuda_is_candidate(t, step.node) {
				calls << step.node
			}
		} else if t.typ(step.node) == .jsx_opening_element {
			name := t.node(step.node, .name) or { continue }
			text := t.string_of(name, .name) or { '' }
			if t.typ(name) == .jsx_identifier && text != '' && !text.contains('-')
				&& !(text[0] >= `a` && text[0] <= `z`)
				&& (t.list(step.node, .attributes) or { []int{} }).len > 0 {
				elements << step.node
			}
		}
	}
	if (calls.len == 0 && elements.len == 0) || c.unfunctions_has_dynamic_scope(root, t) {
		return findings
	}
	mut x := &UnudaCtx{
		root:     root
		t:        t
		tokens:   c.un_tokens(t)
		tree:     c.scope_tree(root)
		abs_path: abs_path
		stats:    stats
	}
	for call in calls {
		stats.checked++
		callee := un_unwrap_ts_expression(t, t.node(call, .callee) or { continue })
		parameters := c.unuda_parameters(mut x, callee)!
		if parameters.len == 0 {
			continue
		}
		arguments := t.list(call, .arguments) or { []int{} }
		mut spread := arguments.len
		for i, argument in arguments {
			if t.typ(argument) == .spread_element {
				spread = i
				break
			}
		}
		if spread == arguments.len {
			findings << c.unuda_trailing(mut x, call, arguments, parameters)!
		}
		for index, argument in arguments[..spread] {
			if index >= parameters.len {
				break
			}
			defaults := parameters[index].properties
			object := un_unwrap_ts_expression(t, argument)
			if defaults.len == 0 || t.typ(object) != .object_expression {
				continue
			}
			properties := c.unuda_properties(t, object) or { continue }
			for name, property in properties {
				value := defaults[name] or { continue }
				given := un_primitive_literal_value(t, t.node(property, .value) or { -1 }) or {
					continue
				}
				if !unfunctions_object_is(value, given) {
					continue
				}
				mut fixes := []Fix{}
				if !c.unb_would_remove_comments(x.tokens, UnbRange{t.nodes[property].start, t.nodes[property].end},
					[], false) {
					fixes = c.unc_remove_object_property(t, x.tokens, property)
				}
				findings << c.unuda_problem(mut x, call, property, Finding{
					stmt:       c.es_tree_position(t, property)
					message_id: 'property'
					data:       {
						'name': name
					}
				}, fixes, 'remove-property')!
			}
		}
	}
	for element in elements {
		stats.checked++
		findings << c.unuda_jsx(mut x, element)!
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unuda_is_candidate says if the call names a function and gives something a default can have.
fn unuda_is_candidate(t &estree.EsTree, call int) bool {
	original := t.node(call, .callee) or { return false }
	if t.typ(un_unwrap_ts_expression(t, original)) != .identifier {
		return false
	}
	arguments := t.list(call, .arguments) or { return false }
	if arguments.len == 0 || unc_contains_node(t, original, unb_is_type_assertion) {
		return false
	}
	return un_primitive_literal_value(t, arguments.last()) != none
		|| arguments.any(t.typ(un_unwrap_ts_expression(t, it)) == .object_expression)
}

// unuda_problem ports getProblem: the fix is a suggestion when it could change the types.
fn (mut c Checker) unuda_problem(mut x UnudaCtx, call int, node int, finding Finding, fixes []Fix, suggestion string) !Finding {
	if fixes.len == 0 {
		return finding
	}
	has_fix, fix := c.merge_fixes(fixes)!
	if !has_fix {
		return finding
	}
	if c.unuda_is_type_safe(mut x, call, node)! {
		return Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: suggestion
				fix:        fix
			},
		]
	}
}

// unuda_trailing ports getTrailingArgumentsProblem.
fn (mut c Checker) unuda_trailing(mut x UnudaCtx, call int, arguments []int, parameters []UnudaParameter) ![]Finding {
	t := x.t
	mut first := arguments.len
	for first > 0 && first <= parameters.len {
		value := parameters[first - 1].value or { break }
		given := un_primitive_literal_value(t, arguments[first - 1]) or { break }
		if !unfunctions_object_is(value, given) {
			break
		}
		first--
	}
	if first == arguments.len {
		return []
	}
	node := arguments[first]
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'arguments'
	}
	range := c.un_argument_removal_range(t, x.tokens, node) or { return [finding] }
	_, last_end := c.un_parenthesized_range(t, x.tokens, arguments.last())
	mut end := last_end
	if token := x.tokens.before(t.nodes[call].end - 1, false) {
		if c.token_is(token, ',') {
			end = token.end
		}
	}
	if c.unb_would_remove_comments(x.tokens, UnbRange{range.start, end}, [], false) {
		return [finding]
	}
	return [
		c.unuda_problem(mut x, call, node, finding, [fix_remove_range(range.start, end)],
			'remove-arguments')!,
	]
}

// unuda_properties ports getProperties: the properties of an object or of its pattern by their
// names, none if one is not plain.
fn (mut c Checker) unuda_properties(t &estree.EsTree, node int) ?map[string]int {
	mut properties := map[string]int{}
	for property in t.list(node, .properties) or { []int{} } {
		if t.typ(node) == .object_pattern && t.typ(property) == .rest_element {
			continue
		}
		if t.typ(property) != .property || (t.flag(property, .computed) or { false })
			|| (t.flag(property, .method) or { false })
			|| (t.string_of(property, .kind) or { '' }) != 'init' {
			return none
		}
		name := c.un_property_name_in(t, property)?
		if name == '__proto__' || name in properties {
			return none
		}
		properties[name] = property
	}
	return properties
}

// unuda_parameters ports getParameters, empty for a function without known parameters.
fn (mut c Checker) unuda_parameters(mut x UnudaCtx, callee int) ![]UnudaParameter {
	t := x.t
	tree := x.tree
	ts := t.ts_node(callee) or { return [] }
	r := unc_identifier_reference(tree, ts, c.unb_scope_of(x.root, t, callee))
	if r < 0 || tree.references[r].resolved < 0 {
		return []
	}
	variable := tree.variables[tree.references[r].resolved]
	if unb_has_write_after_initialization(tree, tree.references[r].resolved) {
		return []
	}
	definitions := variable.defs.filter(!c.unc_is_type_only_definition(t, it))
	if definitions.len != 1 {
		return []
	}
	if t.typ(callee) == .jsx_identifier {
		// A static property of a component can change the props that reach it.
		for reference in variable.references {
			identifier := c.es_index_of(t, tree.references[reference].identifier) or { continue }
			receiver := un_outermost_ts_expression(t, identifier)
			member := t.nodes[receiver].parent
			if un_is_type(t, member, .member_expression)
				&& t.node(member, .object) or { -1 } == receiver && un_is_left_hand_side(t, member) {
				return []
			}
		}
	}
	definition := definitions[0]
	if definition.kind == .function_name && tree.scopes[variable.scope].kind == .global {
		return []
	}
	if definition.kind == .import_binding {
		return c.unuda_imported_parameters(mut x, callee)!
	}
	function := c.unc_function_of_definition(t, definition)
	if function < 0 || t.node(function, .body) == none {
		return []
	}
	if definition.kind == .variable {
		if definition.parent_kind != 'const' {
			return []
		}
		if unuda_type_parameters(t, function).len > 0 {
			owner := c.es_index_of(t, definition.node) or { return [] }
			id := t.node(owner, .id) or { return [] }
			if t.node(id, .type_annotation) != none || t.node(owner, .init) or { -1 } != function {
				return []
			}
		}
	}
	if function !in x.local {
		x.local[function] = c.unuda_local_parameters(mut x, function)!
	}
	return x.local[function]
}

// unuda_type_parameters are the names of the type parameters of a function.
fn unuda_type_parameters(t &estree.EsTree, function int) []string {
	declaration := t.node(function, .type_parameters) or { return [] }
	mut found := []string{}
	for parameter in t.list(declaration, .params) or { []int{} } {
		found << t.string_of(t.node(parameter, .name) or { continue }, .name) or { continue }
	}
	return found
}

// unuda_is_type_dependent ports isTypeDependent.
fn unuda_is_type_dependent(t &estree.EsTree, node int, type_parameters []string) bool {
	if node < 0 || type_parameters.len == 0 {
		return false
	}
	if t.typ(node) == .ts_type_query
		|| (t.typ(node) == .identifier && (t.string_of(node, .name) or { '' }) in type_parameters) {
		return true
	}
	return t.children(node).any(unuda_is_type_dependent(t, it, type_parameters))
}

// unuda_local_parameters ports getLocalParameters.
fn (mut c Checker) unuda_local_parameters(mut x UnudaCtx, function int) ![]UnudaParameter {
	t := x.t
	tree := x.tree
	scope := c.unfunctions_scope(x.root, t, function)
	if c.unfunctions_uses_arguments(x.root, t, function, true)
		|| tree.scopes[scope].through.any(tree.references[it].name == 'arguments') {
		return []
	}
	type_parameters := unuda_type_parameters(t, function)
	mut parameters := []UnudaParameter{}
	for parameter in t.list(function, .params) or { []int{} } {
		if upsp_is_identifier_named(t, parameter, 'this') {
			continue
		}
		has_default := t.typ(parameter) == .assignment_pattern
		pattern := if has_default { t.node(parameter, .left) or { parameter } } else { parameter }
		if t.typ(pattern) == .identifier {
			initializer := if has_default { t.node(parameter, .right) or { -1 } } else { -1 }
			if initializer < 0 || unuda_is_type_dependent(t, t.node(pattern, .type_annotation) or { -1 }, type_parameters)
				|| unuda_is_type_dependent(t, initializer, type_parameters) {
				parameters << UnudaParameter{}
			} else {
				parameters << UnudaParameter{
					value: un_primitive_literal_value(t, initializer)
				}
			}
			continue
		}
		mut defaults := map[string]JsValue{}
		if t.typ(pattern) == .object_pattern && (type_parameters.len == 0 || !has_default) {
			properties := c.unuda_properties(t, pattern) or {
				map[string]int{}
			}
			for name, property in properties {
				value := t.node(property, .value) or { continue }
				if t.typ(value) != .assignment_pattern || stv_in_object_prototype(name)
					|| !un_is_type(t, t.node(value, .left) or { -1 }, .identifier) {
					continue
				}
				right := t.node(value, .right) or { continue }
				default_value := un_primitive_literal_value(t, right) or { continue }
				if !unuda_is_type_dependent(t, right, type_parameters)
					&& c.unuda_is_property_independent(mut x, pattern, name, type_parameters)! {
					defaults[name] = default_value
				}
			}
		}
		parameters << UnudaParameter{
			properties: defaults
		}
	}
	return parameters
}

// unuda_is_property_independent ports isLocalPropertyTypeIndependent.
fn (mut c Checker) unuda_is_property_independent(mut x UnudaCtx, pattern int, name string, type_parameters []string) !bool {
	t := x.t
	if type_parameters.len == 0 {
		return true
	}
	written := t.node(pattern, .type_annotation) or { return true }
	annotation := t.node(written, .type_annotation) or { return true }
	if t.typ(annotation) == .ts_type_literal {
		members := t.list(annotation, .members) or { []int{} }
		if members.any(t.typ(it) == .ts_index_signature) {
			return false
		}
		for member in members {
			if t.typ(member) != .ts_property_signature || (t.flag(member, .computed) or { false }) {
				continue
			}
			key := t.node(member, .key) or { continue }
			mut text := t.string_of(key, .name) or { '' }
			if t.typ(key) == .literal {
				value := t.get(key, .value)
				text = match value {
					string { value }
					f64 { js_number_to_string(value) }
					else { '' }
				}
			}
			if text == name {
				return !unuda_is_type_dependent(t, t.node(member, .type_annotation) or { -1 },
					type_parameters)
			}
		}
		return false
	}
	if !unuda_is_type_dependent(t, annotation, type_parameters) {
		return true
	}
	mut stats := x.stats
	typ := c.unb_type_of(t, pattern, x.abs_path, mut stats) or { return false }
	handle := c.nodes.handle(node_key(t.ts_node(pattern) or { return false })) or { return false }
	return c.unuda_is_resolved_independent(typ, handle, name, type_parameters)!
}

// unuda_is_resolved_independent ports isResolvedPropertyTypeIndependent, with the type's text in the
// place of its node.
fn (mut c Checker) unuda_is_resolved_independent(typ TypeResponse, handle string, name string, type_parameters []string) !bool {
	if typ.flags != type_flag_object || typ.object_flags & object_flag_mapped != 0
		|| c.index_infos(typ.id)!.len > 0 {
		return false
	}
	property := c.property(typ, name)!
	if property.is_null() {
		return false
	}
	resolved := c.client.type_of_symbol_at_location(c.snapshot, c.project, property.id, handle)!
	if resolved.is_null() {
		return false
	}
	text := c.client.type_to_string_at(c.snapshot, c.project, resolved.id, handle, unuda_no_truncation)!
	return !unuda_text_depends(text, type_parameters)
}

// unuda_text_depends says if the text of a type has one of the names or a `typeof` query.
fn unuda_text_depends(text string, type_parameters []string) bool {
	mut i := 0
	for i < text.len {
		b := text[i]
		if b in [`"`, `'`] {
			i++
			for i < text.len && text[i] != b {
				i += if text[i] == `\\` { 2 } else { 1 }
			}
			i++
			continue
		}
		if !(b.is_alnum() || b in [`_`, `$`] || b >= 0x80) {
			i++
			continue
		}
		start := i
		for i < text.len && (text[i].is_alnum() || text[i] in [`_`, `$`] || text[i] >= 0x80) {
			i++
		}
		word := text[start..i]
		if word in type_parameters || (word == 'typeof' && !text[i..].starts_with(' import(')) {
			return true
		}
	}
	return false
}

// unuda_imported_parameters ports getImportedParameters.
fn (mut c Checker) unuda_imported_parameters(mut x UnudaCtx, callee int) ![]UnudaParameter {
	mut stats := x.stats
	c.unb_type_of(x.t, callee, x.abs_path, mut stats) or { return [] }
	key := node_key(x.t.ts_node(callee) or { return [] })
	symbol := c.name_symbols([c.nodes.handle(key) or { return [] }])!
	if symbol.len == 0 || symbol[0].is_null() {
		return []
	}
	mut target := symbol[0]
	if unc_is_alias_symbol(target) {
		target = c.aliased_symbol(target.id)!
	}
	declarations := target.declarations.filter(tsgo.handle_kind(it) !in [
		syntax_kind_type_alias_declaration,
		syntax_kind_interface_declaration,
	])
	if declarations.len != 1 {
		return []
	}
	declaration := declarations[0]
	if declaration !in x.imported {
		x.imported[declaration] = []UnudaParameter{}
		x.imported[declaration] = c.unuda_declared_parameters(declaration)!
	}
	return x.imported[declaration]
}

// unuda_declared_parameters are the parameters of the implementation of a declaration.
fn (mut c Checker) unuda_declared_parameters(declaration string) ![]UnudaParameter {
	tree := c.declaration_ast(tsgo.handle_path(declaration))!
	function := unuda_imported_function(tree, tsgo.handle_index(declaration))
	if function == 0 {
		return []
	}
	type_parameters := tree.node_children(tree.node_child(function, 'typeParameters')).map(tree.node_text(tree.node_child(it,
		'name')))
	mut parameters := []UnudaParameter{}
	for parameter in tree.node_children(tree.node_child(function, 'parameters')) {
		name := tree.node_child(parameter, 'name')
		is_identifier := tree.node_kind(name) == syntax_kind_identifier
		if is_identifier && tree.node_text(name) == 'this' {
			continue
		}
		initializer := tree.node_child(parameter, 'initializer')
		if is_identifier {
			if initializer == 0
				|| unuda_ast_type_dependent(tree, tree.node_child(parameter, 'type'), type_parameters)
				|| unuda_ast_type_dependent(tree, initializer, type_parameters) {
				parameters << UnudaParameter{}
			} else {
				parameters << UnudaParameter{
					value: unuda_ast_primitive(tree, initializer)
				}
			}
			continue
		}
		parameters << UnudaParameter{
			properties: c.unuda_declared_defaults(tree, parameter, type_parameters)!
		}
	}
	return parameters
}

// unuda_imported_function ports getImportedFunction, 0 without an implementation to read.
fn unuda_imported_function(tree tsgo.AstTree, declaration int) int {
	kind := tree.node_kind(declaration)
	mut function := 0
	mut expression := 0
	if kind == syntax_kind_function_declaration {
		function = declaration
	} else if kind == unuda_kind_variable_declaration {
		list := tree.node_source_text(tree.node_parent(declaration))
		if list.starts_with('const') && list.len > 5 && list[5] in [` `, `\t`, `\n`, `\r`, `/`,
			`{`, `[`] {
			expression = tree.node_child(declaration, 'initializer')
		}
	} else if kind == unuda_kind_export_assignment && !tree.node_is_export_equals(declaration) {
		expression = tree.node_child(declaration, 'expression')
	}
	for expression != 0 && tree.node_kind(expression) == unuda_kind_parenthesized {
		expression = tree.node_child(expression, 'expression')
	}
	initializer := unuda_ast_unwrap(tree, expression)
	if tree.node_kind(initializer) in [unuda_kind_arrow_function, syntax_kind_function_expression] {
		function = initializer
	}
	if function == 0 || tree.node_child(function, 'body') == 0 {
		return 0
	}
	if tree.node_children(tree.node_child(function, 'typeParameters')).len > 0 && expression != 0
		&& (tree.node_child(declaration, 'type') != 0 || expression != function) {
		return 0
	}
	return if unuda_ast_has_arguments_or_eval(tree, function) { 0 } else { function }
}

// unuda_ast_unwrap ports unwrapTypeScriptNode.
fn unuda_ast_unwrap(tree tsgo.AstTree, from int) int {
	mut node := from
	for node != 0 && tree.node_kind(node) in [unuda_kind_parenthesized, unuda_kind_as,
		unuda_kind_type_assertion, unuda_kind_satisfies, unuda_kind_non_null,
		syntax_kind_expression_with_type_arguments] {
		node = tree.node_child(node, 'expression')
	}
	return node
}

// unuda_ast_primitive ports getTypeScriptPrimitiveValue.
fn unuda_ast_primitive(tree tsgo.AstTree, from int) ?JsValue {
	node := unuda_ast_unwrap(tree, from)
	if node == 0 {
		return none
	}
	match tree.node_kind(node) {
		unuda_kind_string, unuda_kind_template {
			return JsValue{
				kind: .string_
				text: tree.node_literal_text(node)
			}
		}
		unuda_kind_numeric {
			return JsValue{
				kind:   .number_
				number: number_literal_value(tree.node_literal_text(node))?
			}
		}
		unuda_kind_bigint {
			return JsValue{
				kind: .bigint_
				text: tree.node_literal_text(node).trim_string_right('n')
			}
		}
		unuda_kind_true, unuda_kind_false {
			return JsValue{
				kind:    .boolean_
				boolean: tree.node_kind(node) == unuda_kind_true
			}
		}
		unuda_kind_null {
			return JsValue{
				kind: .null_
			}
		}
		unuda_kind_prefix_unary {}
		else {
			return none
		}
	}
	operand := unuda_ast_unwrap(tree, tree.node_child(node, 'operand'))
	operator := tree.node_source_text(node)
	if tree.node_kind(operand) == unuda_kind_numeric && (operator.starts_with('-')
		|| operator.starts_with('+')) {
		number := number_literal_value(tree.node_literal_text(operand))?
		return JsValue{
			kind:   .number_
			number: if operator[0] == `-` { -number } else { number }
		}
	}
	if tree.node_kind(operand) == unuda_kind_bigint && operator.starts_with('-') {
		text := tree.node_literal_text(operand).trim_string_right('n')
		return JsValue{
			kind: .bigint_
			text: if text == '0' { '0' } else { '-${text}' }
		}
	}
	return none
}

// unuda_ast_has_arguments_or_eval ports hasArgumentsOrEval.
fn unuda_ast_has_arguments_or_eval(tree tsgo.AstTree, node int) bool {
	if tree.node_kind(node) == syntax_kind_identifier && tree.node_text(node) in [
		'arguments',
		'eval',
	] {
		return true
	}
	return tree.node_children(node).any(unuda_ast_has_arguments_or_eval(tree, it))
}

// unuda_ast_type_dependent ports isTypeScriptTypeDependent.
fn unuda_ast_type_dependent(tree tsgo.AstTree, node int, type_parameters []string) bool {
	if node == 0 || type_parameters.len == 0 {
		return false
	}
	kind := tree.node_kind(node)
	if kind == unuda_kind_type_query
		|| (kind == syntax_kind_identifier && tree.node_text(node) in type_parameters) {
		return true
	}
	return tree.node_children(node).any(unuda_ast_type_dependent(tree, it, type_parameters))
}

// unuda_declared_defaults ports getTypeScriptPropertyDefaults.
fn (mut c Checker) unuda_declared_defaults(tree tsgo.AstTree, parameter int, type_parameters []string) !map[string]JsValue {
	pattern := tree.node_child(parameter, 'name')
	mut defaults := map[string]JsValue{}
	if tree.node_kind(pattern) != unuda_kind_object_pattern
		|| (type_parameters.len > 0 && tree.node_child(parameter, 'initializer') != 0) {
		return defaults
	}
	mut seen := []string{}
	typ := tree.node_child(parameter, 'type')
	depends := unuda_ast_type_dependent(tree, typ, type_parameters)
	for element in tree.node_children(tree.node_child(pattern, 'elements')) {
		if tree.node_child(element, 'dotDotDotToken') != 0 {
			continue
		}
		own := tree.node_child(element, 'name')
		property := tree.node_child(element, 'propertyName')
		key := if property != 0 { property } else { own }
		kind := tree.node_kind(key)
		if kind !in [syntax_kind_identifier, unuda_kind_string, unuda_kind_numeric] {
			return map[string]JsValue{}
		}
		name := if kind == syntax_kind_identifier {
			tree.node_text(key)
		} else {
			tree.node_literal_text(key)
		}
		if name == '__proto__' || name in seen {
			return map[string]JsValue{}
		}
		seen << name
		initializer := tree.node_child(element, 'initializer')
		if tree.node_kind(own) != syntax_kind_identifier || stv_in_object_prototype(name)
			|| unuda_ast_type_dependent(tree, initializer, type_parameters) {
			continue
		}
		value := unuda_ast_primitive(tree, initializer) or { continue }
		if depends {
			handle := tree.node_handle(parameter)
			if !c.unuda_is_resolved_independent(c.nutp_type_at(handle)!, handle, name, type_parameters)! {
				continue
			}
		}
		defaults[name] = value
	}
	return defaults
}

// unuda_has_single_signature ports hasSingleCallSignature.
fn (mut c Checker) unuda_has_single_signature(typ TypeResponse, type_arguments int) !bool {
	signatures := c.signatures_of(typ, signature_kind_call)!
	return signatures.len == 1 && signatures[0].type_parameters.len == type_arguments
}

// unuda_is_type_safe ports isTypeSafeToRemove.
fn (mut c Checker) unuda_is_type_safe(mut x UnudaCtx, call int, node int) !bool {
	t := x.t
	mut stats := x.stats
	typ := c.unb_type_of(t, t.node(call, .callee) or { return false }, x.abs_path, mut stats) or {
		return false
	}
	if typ.is_null()
		|| !c.unuda_has_single_signature(c.client.non_nullable_type(c.snapshot, c.project, typ.id)!, 0)! {
		return false
	}
	call_ts := t.ts_node(call) or { return false }
	if t.typ(node) != .property {
		c.unb_type_of(t, call, x.abs_path, mut stats) or { return false }
		signature := c.resolved_signature(call_ts)!
		if signature.id == 0 {
			return false
		}
		parameters := c.signature_parameters(signature)!
		arguments := t.list(call, .arguments) or { []int{} }
		for index in arguments.index(node) .. arguments.len {
			if index >= parameters.len || parameters[index].value_declaration == ''
				|| !c.unuda_is_optional_parameter(parameters[index].value_declaration)! {
				return false
			}
		}
		return true
	}
	object := t.nodes[node].parent
	if t.nodes[object].parent != call || c.un_parentheses(t, x.tokens, object).len > 0 {
		return false
	}
	c.unb_type_of(t, object, x.abs_path, mut stats) or { return false }
	contextual := c.contextual_type(t.ts_node(object) or { return false })!
	if contextual.is_null() {
		return false
	}
	object_type := c.client.non_nullable_type(c.snapshot, c.project, contextual.id)!
	if object_type.flags != type_flag_object {
		return false
	}
	name := c.un_property_name_in(t, node) or { return false }
	property := c.property(object_type, name)!
	return !property.is_null() && unc_is_optional_symbol(property)
}

// unuda_is_optional_parameter ports isOptionalParameter of TypeScript's checker, for a function that
// is not called where it is written.
fn (mut c Checker) unuda_is_optional_parameter(handle string) !bool {
	if tsgo.handle_kind(handle) != syntax_kind_parameter {
		return false
	}
	tree := c.declaration_ast(tsgo.handle_path(handle))!
	index := tsgo.handle_index(handle)
	if tree.node_child(index, 'questionToken') != 0 {
		return true
	}
	if tree.node_child(index, 'initializer') == 0 {
		return false
	}
	// The parameters after it must be optional too.
	siblings := tree.node_children(tree.node_child(tree.node_parent(index), 'parameters'))
	return siblings[siblings.index(index) + 1..].all(tree.node_child(it, 'questionToken') != 0
		|| tree.node_child(it, 'initializer') != 0 || tree.node_child(it, 'dotDotDotToken') != 0)
}

// unuda_attributes ports getJsxAttributes.
fn unuda_attributes(t &estree.EsTree, element int) ?map[string]int {
	mut attributes := map[string]int{}
	for attribute in t.list(element, .attributes) or { []int{} } {
		if t.typ(attribute) != .jsx_attribute {
			return none
		}
		written := t.node(attribute, .name)?
		if t.typ(written) != .jsx_identifier {
			return none
		}
		name := t.string_of(written, .name)?
		// The JSX directives of Vue can make or override props.
		if name == '__proto__' || name in attributes || (name.len > 1 && name[0] == `v`
			&& (name[1] == `-` || (name[1] >= `A` && name[1] <= `Z`))) {
			return none
		}
		attributes[name] = attribute
	}
	return attributes
}

// unuda_attribute_value ports getJsxAttributeValue.
fn (c &Checker) unuda_attribute_value(t &estree.EsTree, attribute int) ?JsValue {
	value := t.node(attribute, .value) or {
		return JsValue{
			kind:    .boolean_
			boolean: true
		}
	}
	if t.typ(value) == .jsx_expression_container {
		return un_primitive_literal_value(t, t.node(value, .expression)?)
	}
	if t.typ(value) != .literal {
		return none
	}
	text := t.string_of(value, .value)?
	// A JSX transform can change the tabs and the line breaks.
	if text.contains_any('\t\r\n') || text.contains('\u2028') || text.contains('\u2029') {
		return none
	}
	raw := c.un_text(t, value)
	mut references := 0
	for reference in unc_numeric_character_references(raw) {
		code := reference.code_point
		if code <= 0xffff && !(code >= 0xd800 && code <= 0xdfff) {
			references++
		}
	}
	if raw.count('&#') > references {
		return none
	}
	for part in raw.split('&')[1..] {
		name := part.all_before(';')
		if name.len < part.len && stv_in_object_prototype(name) {
			return none
		}
	}
	return JsValue{
		kind: .string_
		text: text
	}
}

// unuda_jsx ports getJsxProblems.
fn (mut c Checker) unuda_jsx(mut x UnudaCtx, element int) ![]Finding {
	t := x.t
	mut findings := []Finding{}
	attributes := unuda_attributes(t, element) or { return findings }
	component := t.node(element, .name) or { return findings }
	parameters := c.unuda_parameters(mut x, component)!
	if parameters.len == 0 || parameters[0].properties.len == 0 {
		return findings
	}
	has_children := (t.list(t.nodes[element].parent, .children) or { []int{} }).len > 0
	mut types_read := false
	mut attribute_type := TypeResponse{}
	for name, attribute in attributes {
		if name in unuda_jsx_reserved_props || (name == 'children' && has_children) {
			continue
		}
		value := parameters[0].properties[name] or { continue }
		given := c.unuda_attribute_value(t, attribute) or { continue }
		if !unfunctions_object_is(value, given) {
			continue
		}
		// Its types are only asked for a prop that matches.
		if !types_read {
			types_read = true
			has_static, typ := c.unuda_jsx_types(mut x, element, component)!
			if has_static {
				return findings
			}
			attribute_type = typ
		}
		mut suggestions := []Suggestion{}
		start := t.nodes[attribute].start
		end := t.nodes[attribute].end
		if !attribute_type.is_null()
			&& !c.unb_would_remove_comments(x.tokens, UnbRange{start, end}, [], false) {
			property := c.property(attribute_type, name)!
			if !property.is_null() && unc_is_optional_symbol(property) {
				suggestions << Suggestion{
					message_id: 'remove-jsx-prop'
					fix:        fix_remove_range(start, end)
				}
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, attribute)
			message_id:  'jsx-prop'
			data:        {
				'name': name
			}
			suggestions: suggestions
		}
	}
	return findings
}

// unuda_jsx_types ports getJsxTypeInformation: if the component has static properties, and the type
// of its props when it is known.
fn (mut c Checker) unuda_jsx_types(mut x UnudaCtx, element int, component int) !(bool, TypeResponse) {
	t := x.t
	mut stats := x.stats
	unknown := TypeResponse{}
	typ := c.unb_type_of(t, component, x.abs_path, mut stats) or { return false, unknown }
	if typ.is_null() {
		return false, unknown
	}
	if c.properties(typ)!.len > 0 {
		return true, unknown
	}
	handle := c.nodes.handle(node_key(t.ts_node(component) or { return false, unknown })) or {
		return false, unknown
	}
	tree := c.file_ast_tree()!
	opening := tree.node_parent(tsgo.handle_index(handle))
	type_arguments := tree.node_children(tree.node_child(opening, 'typeArguments')).len
	if !c.unuda_has_single_signature(typ, type_arguments)!
		|| c.signatures_of(typ, signature_kind_construct)!.len > 0 {
		return false, unknown
	}
	attributes := tree.node_child(opening, 'attributes')
	if attributes == 0 {
		return false, unknown
	}
	attribute_type := c.client.contextual_type(c.snapshot, c.project, tree.node_handle(attributes))!
	if attribute_type.is_null() {
		return false, unknown
	}
	parts := if attribute_type.flags & type_flag_intersection != 0 {
		c.members_of(attribute_type)!
	} else {
		[attribute_type]
	}
	if parts.any(it.flags != type_flag_object) {
		return false, unknown
	}
	return false, attribute_type
}
