module rules

import estree
import time
import treesitter { node_end, node_start }
import tsgo { SignatureResponse, TypeResponse }

// Port of the `unicorn/no-for-loop` rule of eslint-plugin-unicorn 81.0.2, with its fixes (it has no
// options). It reads the type of the array to know whether it has an `entries()` that a `for…of` can
// destructure.

const unfl_messages = {
	'no-for-loop': 'Use a `for-of` loop instead of this `for` loop.'
}

// UnflEntries tells whether a value has an `entries()` that gives `[index, element]`.
enum UnflEntries {
	unknown
	supported
	unsupported
}

const unfl_no_entries_type_names = ['HTMLAllCollection', 'HTMLCollection', 'HTMLCollectionOf',
	'HTMLFormControlsCollection', 'HTMLFormElement', 'HTMLOptionsCollection', 'HTMLSelectElement',
	'String']
// These return an `HTMLCollection`, which has no `entries()`.
const unfl_no_entries_methods = ['getElementsByClassName', 'getElementsByTagName',
	'getElementsByTagNameNS']

// UnflLoop is `for (let index = 0; index < array.length; …)`; `cached_length` is the name of the
// variable that keeps the length, -1 for none.
struct UnflLoop {
	array         int
	cached_length int = -1
	index_name    string
}

fn unfl_union(supports []UnflEntries) UnflEntries {
	if supports.all(it == .supported) {
		return .supported
	}
	return if UnflEntries.unsupported in supports { .unsupported } else { .unknown }
}

fn unfl_intersection(supports []UnflEntries) UnflEntries {
	if UnflEntries.supported in supports {
		return .supported
	}
	return if supports.all(it == .unsupported) { .unsupported } else { .unknown }
}

// ---- entries() by the type annotations

// unfl_reference_entries ports getTypeReferenceEntriesSupport.
fn (mut c Checker) unfl_reference_entries(mut ctx UnCtx, node int, scope int, mut visited []int) UnflEntries {
	t := ctx.t
	type_name := t.node(node, .type_name) or { return .unknown }
	if t.typ(type_name) != .identifier {
		return .unknown
	}
	name := upsp_name(t, type_name)
	if name in ['Array', 'ReadonlyArray'] {
		return .supported
	}
	if name in unfl_no_entries_type_names {
		return .unsupported
	}
	v := c.scope_tree(ctx.root).find_variable(scope, name, -1)
	if v in visited {
		return .unknown
	}
	def := c.upsp_first_definition(ctx, v) or { return .unknown }
	if def.kind != .type_definition {
		return .unknown
	}
	definition := c.upsp_definition_node(ctx, def)
	if definition < 0 {
		return .unknown
	}
	annotation := match t.typ(definition) {
		.ts_type_alias_declaration { t.node(definition, .type_annotation) or { -1 } }
		.ts_type_parameter { t.node(definition, .constraint) or { -1 } }
		else { -1 }
	}
	visited << v
	support := c.unfl_annotation_entries(mut ctx, annotation, c.scope_tree(ctx.root).variables[v].scope, mut
		visited)
	visited.pop()
	return support
}

// unfl_annotation_entries ports getTypeAnnotationEntriesSupport.
fn (mut c Checker) unfl_annotation_entries(mut ctx UnCtx, node int, scope int, mut visited []int) UnflEntries {
	t := ctx.t
	if node < 0 {
		return .unknown
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.unfl_annotation_entries(mut ctx, t.node(node, .type_annotation) or { -1 }, scope, mut
				visited)
		}
		.ts_array_type, .ts_tuple_type {
			return .supported
		}
		.ts_type_operator {
			if (t.string_of(node, .operator) or { '' }) != 'readonly' {
				return .unknown
			}
			return c.unfl_annotation_entries(mut ctx, t.node(node, .type_annotation) or { -1 }, scope, mut
				visited)
		}
		.ts_type_reference {
			return c.unfl_reference_entries(mut ctx, node, scope, mut visited)
		}
		.ts_union_type, .ts_intersection_type {
			mut supports := []UnflEntries{}
			for member in t.list(node, .types) or { []int{} } {
				supports << c.unfl_annotation_entries(mut ctx, member, scope, mut visited)
			}
			return if t.typ(node) == .ts_union_type {
				unfl_union(supports)
			} else {
				unfl_intersection(supports)
			}
		}
		.ts_big_int_keyword, .ts_boolean_keyword, .ts_never_keyword, .ts_null_keyword,
		.ts_number_keyword, .ts_string_keyword, .ts_symbol_keyword, .ts_undefined_keyword,
		.ts_void_keyword, .ts_literal_type {
			return .unsupported
		}
		else {
			return .unknown
		}
	}
}

// ---- entries() by the types

fn unfl_is_unknown_type(typ TypeResponse) bool {
	return typ.intrinsic_name in ['any', 'error', 'unknown']
}

// unfl_property_type is checker.getTypeOfPropertyOfType, with whether there is such a property.
fn (mut c Checker) unfl_property_type(typ TypeResponse, name string) !(bool, TypeResponse) {
	symbol := c.property(typ, name)!
	if symbol.is_null() {
		return false, TypeResponse{}
	}
	return true, c.symbol_type(symbol.id)!
}

// unfl_entry_type ports getEntryTypeSupport.
fn (mut c Checker) unfl_entry_type(typ TypeResponse) !UnflEntries {
	if unfl_is_unknown_type(typ) {
		return .unknown
	}
	if typ.flags & type_flag_union != 0 {
		mut supports := []UnflEntries{}
		for member in c.members_of(typ)! {
			if member.intrinsic_name !in ['null', 'undefined'] {
				supports << c.unfl_entry_type(member)!
			}
		}
		return if supports.len == 0 { .unknown } else { unfl_union(supports) }
	}
	return if c.is_array(typ)! || c.is_tuple(typ)! { .supported } else { .unsupported }
}

// unfl_entries_return ports getEntriesReturnSupport.
fn (mut c Checker) unfl_entries_return(typ TypeResponse) !UnflEntries {
	if unfl_is_unknown_type(typ) {
		return .unknown
	}
	if typ.flags & type_flag_union != 0 {
		mut supports := []UnflEntries{}
		for member in c.members_of(typ)! {
			supports << c.unfl_entries_return(member)!
		}
		return unfl_union(supports)
	}
	has_next, next := c.unfl_property_type(typ, 'next')!
	mut next_signatures := []SignatureResponse{}
	if has_next {
		next_signatures = c.signatures_of(next, signature_kind_call)!
	}
	if !c.is_array(typ)! && next_signatures.len == 0 {
		return .unsupported
	}
	arguments := c.nuea_type_arguments(typ)!
	if arguments.len > 0 {
		return c.unfl_entry_type(arguments[0])!
	}
	if next_signatures.len == 0 {
		return .unknown
	}
	// getIteratorResultValueType
	has_value, value := c.unfl_property_type(c.return_type(next_signatures[0].id)!, 'value')!
	return if has_value { c.unfl_entry_type(value)! } else { .unknown }
}

// unfl_type_entries ports getTypeEntriesSupport.
fn (mut c Checker) unfl_type_entries(typ TypeResponse) !UnflEntries {
	if unfl_is_unknown_type(typ) {
		return .unknown
	}
	if typ.flags & type_flag_type_parameter != 0 {
		constraint := c.base_constraint(typ)!
		return if constraint.is_null() { .unknown } else { c.unfl_type_entries(constraint)! }
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		mut supports := []UnflEntries{}
		for member in c.members_of(typ)! {
			supports << c.unfl_type_entries(member)!
		}
		return if typ.flags & type_flag_union != 0 {
			unfl_union(supports)
		} else {
			unfl_intersection(supports)
		}
	}
	if c.is_array(typ)! || c.is_tuple(typ)! {
		return .supported
	}
	has_constraint, constraint := c.unarrays2_other_constraint(typ)!
	if has_constraint {
		return c.unfl_type_entries(constraint)!
	}
	// getCallableEntriesSupport
	has_entries, entries := c.unfl_property_type(typ, 'entries')!
	if !has_entries {
		return .unsupported
	}
	mut supports := []UnflEntries{}
	for signature in c.signatures_of(entries, signature_kind_call)! {
		if signature.parameters.len == 0 {
			supports << c.unfl_entries_return(c.return_type(signature.id)!)!
		}
	}
	return if supports.len == 0 { .unsupported } else { unfl_intersection(supports) }
}

// ---- entries() by the syntax

// unfl_variable_entries ports getEntriesSupportFromVariable.
fn (mut c Checker) unfl_variable_entries(mut ctx UnCtx, node int, mut visited []int) UnflEntries {
	t := ctx.t
	v := c.un_find_variable(ctx, node)
	if v in visited {
		return .unknown
	}
	def := c.un_only_definition(ctx, v) or { return .unknown }
	name := c.un_es_of(ctx, def.name)
	if name >= 0 {
		mut visited_types := []int{}
		support := c.unfl_annotation_entries(mut ctx, t.node(name, .type_annotation) or { -1 }, c.un_scope_of(ctx,
			name), mut visited_types)
		if support != .unknown {
			return support
		}
	}
	initializer := c.unb_definition_initializer_of(t, def, '') or { return .unknown }
	visited << v
	support := c.unfl_entries(mut ctx, initializer, mut visited)
	visited.pop()
	return support
}

// unfl_entries ports getEntriesSupport and getEntriesSupportFromSyntax.
fn (mut c Checker) unfl_entries(mut ctx UnCtx, node int, mut visited []int) UnflEntries {
	t := ctx.t
	if c.un_is_array(mut ctx, node) {
		return .supported
	}
	if typ := c.un_ts_type(ctx, node) {
		support := c.unfl_type_entries(typ) or { UnflEntries.unknown }
		if support != .unknown {
			return support
		}
	}
	match t.typ(node) {
		.identifier {
			return c.unfl_variable_entries(mut ctx, node, mut visited)
		}
		.ts_as_expression, .ts_type_assertion {
			mut visited_types := []int{}
			support := c.unfl_annotation_entries(mut ctx, t.node(node, .type_annotation) or { -1 }, c.un_scope_of(ctx,
				node), mut visited_types)
			if support != .unknown {
				return support
			}
			return c.unfl_entries(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
		}
		.ts_satisfies_expression, .ts_non_null_expression {
			return c.unfl_entries(mut ctx, t.node(node, .expression) or { return .unknown }, mut
				visited)
		}
		.sequence_expression {
			expressions := t.list(node, .expressions) or { return .unknown }
			return if expressions.len > 0 {
				c.unfl_entries(mut ctx, expressions.last(), mut visited)
			} else {
				.unknown
			}
		}
		.conditional_expression {
			return unfl_union([
				c.unfl_entries(mut ctx, t.node(node, .consequent) or { return .unknown }, mut visited),
				c.unfl_entries(mut ctx, t.node(node, .alternate) or { return .unknown }, mut visited),
			])
		}
		else {
			return if c.unfl_is_no_entries_dom_collection(ctx, node) {
				.unsupported
			} else {
				.unknown
			}
		}
	}
}

// unfl_is_no_entries_dom_collection ports isNoEntriesDomCollection.
fn (mut c Checker) unfl_is_no_entries_dom_collection(ctx &UnCtx, node int) bool {
	t := ctx.t
	return un_is_method_call(t, node,
		objects:       ['document']
		methods:       unfl_no_entries_methods
		optional_call: false
	) && c.es_is_global_reference(ctx.root, t.ts_node(unarrays2_object(t, node)) or { return false })
}

// ---- the loop

fn unfl_operator(t &estree.EsTree, node int) string {
	return t.string_of(node, .operator) or { '' }
}

// unfl_length_object ports getArrayIdentifierFromLengthMemberExpression: `array` of `array.length`,
// -1 for none.
fn unfl_length_object(t &estree.EsTree, node int) int {
	if !un_is_member(t, node, properties: ['length']) {
		return -1
	}
	object := t.node(node, .object) or { return -1 }
	return if t.typ(object) == .identifier { object } else { -1 }
}

// unfl_strict_comparison ports getStrictComparisonOperands: the lesser and the greater operands of
// `<` or `>`.
fn unfl_strict_comparison(t &estree.EsTree, node int) ?(int, int) {
	if !un_is_type(t, node, .binary_expression) {
		return none
	}
	left := t.node(node, .left)?
	right := t.node(node, .right)?
	operator := unfl_operator(t, node)
	if operator == '<' {
		return left, right
	}
	if operator == '>' {
		return right, left
	}
	return none
}

// unfl_loop_info ports getLoopInfo.
fn unfl_loop_info(t &estree.EsTree, node int) ?UnflLoop {
	declaration := t.node(node, .init)?
	if t.typ(declaration) != .variable_declaration {
		return none
	}
	declarators := t.list(declaration, .declarations)?
	if declarators.len !in [1, 2] {
		return none
	}
	index := t.node(declarators[0], .id)?
	if t.typ(index) != .identifier
		|| !unb_is_number_literal_of(t, t.node(declarators[0], .init) or { -1 }, 0) {
		return none
	}
	index_name := upsp_name(t, index)
	lesser, greater := unfl_strict_comparison(t, t.node(node, .test)?)?
	if !upsp_is_identifier_named(t, lesser, index_name) {
		return none
	}
	if declarators.len == 1 {
		array := unfl_length_object(t, greater)
		return if array >= 0 {
			UnflLoop{
				array:      array
				index_name: index_name
			}
		} else {
			none
		}
	}
	cached_length := t.node(declarators[1], .id)?
	if t.typ(cached_length) != .identifier
		|| !upsp_is_identifier_named(t, greater, upsp_name(t, cached_length)) {
		return none
	}
	array := unfl_length_object(t, t.node(declarators[1], .init) or { -1 })
	return if array >= 0 {
		UnflLoop{
			array:         array
			cached_length: cached_length
			index_name:    index_name
		}
	} else {
		none
	}
}

// unfl_is_increment ports isUpdateExpressionIncrementingIndex: `index++`, `index += 1` or
// `index = index + 1`.
fn unfl_is_increment(t &estree.EsTree, update int, index_name string) bool {
	if update < 0 {
		return false
	}
	if t.typ(update) == .update_expression {
		return unfl_operator(t, update) == '++'
			&& upsp_is_identifier_named(t, t.node(update, .argument) or { -1 }, index_name)
	}
	if t.typ(update) != .assignment_expression
		|| !upsp_is_identifier_named(t, t.node(update, .left) or { -1 }, index_name) {
		return false
	}
	right := t.node(update, .right) or { return false }
	match unfl_operator(t, update) {
		'+=' {
			return unb_is_number_literal_of(t, right, 1)
		}
		'=' {
			if t.typ(right) != .binary_expression || unfl_operator(t, right) != '+' {
				return false
			}
			a := t.node(right, .left) or { return false }
			b := t.node(right, .right) or { return false }
			return (upsp_is_identifier_named(t, a, index_name) && unb_is_number_literal_of(t, b, 1))
				|| (upsp_is_identifier_named(t, b, index_name)
					&& unb_is_number_literal_of(t, a, 1))
		}
		else {
			return false
		}
	}
}

// unfl_is_increment_with_length ports isSequenceUpdateExpressionIncrementingIndexAndReadingCachedLength:
// `index++, length`.
fn unfl_is_increment_with_length(t &estree.EsTree, update int, index_name string, length_name string) bool {
	if !un_is_type(t, update, .sequence_expression) {
		return false
	}
	expressions := t.list(update, .expressions) or { return false }
	return expressions.len == 2 && ((unfl_is_increment(t, expressions[0], index_name)
		&& upsp_is_identifier_named(t, expressions[1], length_name))
		|| (unfl_is_increment(t, expressions[1], index_name)
			&& upsp_is_identifier_named(t, expressions[0], length_name)))
}

// unfl_is_static_non_array ports isStaticNonArray: a value that is known not to be an array.
fn (mut c Checker) unfl_is_static_non_array(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if initializer := c.un_const_initializer(ctx.root, t, node) {
		is_boolean := c.unb_is_boolean(t, initializer, mut ctx.types) or { false }
		if is_boolean || c.un_is_number(mut ctx, initializer) {
			return true
		}
	}
	if result := c.un_static_value_if_no_side_effects(mut ctx, node) {
		return result.value.kind != .array_
	}
	fallback := c.un_static_value(t, node)
	if !fallback.found {
		return false
	}
	mut visited := map[int]bool{}
	if c.un_has_potentially_mutable_member_access(mut ctx, node, mut visited) {
		return fallback.value.kind == .string_
	}
	return fallback.value.kind != .array_
}

// unfl_is_destructuring_element ports isDestructuringElement: a write to the parent passes through
// to the node.
fn unfl_is_destructuring_element(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return match t.typ(parent) {
		.array_expression, .array_pattern { node in (t.list(parent, .elements) or { []int{} }) }
		.object_expression, .object_pattern { node in (t.list(parent, .properties) or { []int{} }) }
		.property { (t.node(parent, .value) or { -1 }) == node }
		.rest_element { (t.node(parent, .argument) or { -1 }) == node }
		else { false }
	}
}

// unfl_is_member_changed ports isMemberExpressionChanged.
fn unfl_is_member_changed(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if t.typ(parent) == .update_expression
		|| (t.typ(parent) == .unary_expression && unfl_operator(t, parent) == 'delete') {
		return true
	}
	// isWriteTarget
	mut current := node
	for unfl_is_destructuring_element(t, current) {
		current = t.nodes[current].parent
	}
	target := t.nodes[current].parent
	return t.typ(target) in [.assignment_expression, .assignment_pattern, .for_of_statement,
		.for_in_statement]
		&& (t.node(target, .left) or { -1 }) == current
}

fn unfl_scope_contains(tree &ScopeTree, ancestor int, descendant int) bool {
	for scope := descendant; scope >= 0; scope = tree.scopes[scope].upper {
		if scope == ancestor {
			return true
		}
	}
	return false
}

fn unfl_node_contains(t &estree.EsTree, node int, identifier C.vt_node) bool {
	return node >= 0 && node_start(identifier) >= t.nodes[node].start
		&& node_end(identifier) <= t.nodes[node].end
}

// unfl_block_scope is scopeManager.acquire(node) of a node that creates one scope, -1 when it has
// none.
fn unfl_block_scope(tree &ScopeTree, t &estree.EsTree, node int) int {
	scopes := tree.scopes_of_block(t.ts_node(node) or { return -1 }) or { return -1 }
	return if scopes.len > 0 { scopes[0] } else { -1 }
}

// unfl_reference_parent is `reference.identifier.parent`, -1 for none.
fn (mut c Checker) unfl_reference_parent(t &estree.EsTree, tree &ScopeTree, reference int) int {
	node := c.un_reference_node(t, tree.references[reference].identifier) or { return -1 }
	return t.nodes[node].parent
}

// unfl_problem is the check of a `for` statement, with its fixes (none when it is only reported).
fn (mut c Checker) unfl_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	info := unfl_loop_info(t, node)?
	array := info.array
	// The characters of a constant string, for example.
	if c.unfl_is_static_non_array(mut ctx, array) {
		return none
	}
	tree := c.scope_tree(ctx.root)
	update := t.node(node, .update) or { -1 }
	is_standard_update := unfl_is_increment(t, update, info.index_name)
	if !is_standard_update && (info.cached_length < 0
		|| !unfl_is_increment_with_length(t, update, info.index_name, upsp_name(t, info.cached_length))) {
		return none
	}
	body := t.node(node, .body)?
	if t.typ(body) != .block_statement {
		return none
	}
	scope := c.un_scope_of(ctx, node)
	body_scope := unfl_block_scope(tree, t, body)
	if body_scope < 0 {
		return none
	}
	array_name := upsp_name(t, array)
	array_variable := tree.find_variable(scope, array_name, -1)
	index_variable := tree.find_variable(body_scope, info.index_name, -1)
	if index_variable < 0 {
		return none
	}
	index_references := tree.variables[index_variable].references.filter(unfl_scope_contains(tree, body_scope,
		tree.references[it].from))
	if index_references.any(tree.references[it].write) {
		return none
	}

	// isOnlyArrayOfIndexVariableRead
	array_references := unc_references(tree, body_scope).filter(tree.references[it].name == array_name)
	if array_references.len == 0 {
		return none
	}
	mut members := []int{} // `array[index]` of each reference
	for reference in array_references {
		from := tree.references[reference].from
		member := c.unfl_reference_parent(t, tree, reference)
		if !un_is_member(t, member, computed: true)
			|| tree.find_variable(from, array_name, -1) != array_variable {
			return none
		}
		property := t.node(member, .property)?
		if t.typ(property) != .identifier
			|| tree.find_variable(from, upsp_name(t, property), -1) != index_variable
			|| unfl_is_member_changed(t, member) {
			return none
		}
		members << member
	}

	for_scope := unfl_block_scope(tree, t, node)
	test := t.node(node, .test) or { -1 }
	mut length_variable := -1
	mut length_references := []int{} // but the declaration
	if info.cached_length >= 0 {
		length_name := upsp_name(t, info.cached_length)
		if for_scope >= 0 {
			length_variable = tree.find_variable(for_scope, length_name, -1)
		}
		if length_variable < 0 {
			length_variable = tree.find_variable(scope, length_name, -1)
		}
		if length_variable >= 0 {
			length_start := t.nodes[info.cached_length].start
			length_references = tree.variables[length_variable].references.filter(node_start(tree.references[it].identifier) != length_start)
		}
		// isCachedLengthVariableWrittenInsideLoopOutsideTest
		for reference in length_references {
			identifier := tree.references[reference].identifier
			if tree.references[reference].write && unfl_node_contains(t, node, identifier)
				&& !unfl_node_contains(t, test, identifier) {
				return none
			}
		}
	}

	closing := tokens.before(t.nodes[body].start, false)?
	finding := Finding{
		stmt:       c.position_range(t.nodes[node].start, closing.end)
		message_id: 'no-for-loop'
		text_loc:   true
	}

	// The declaration of the element (`const element = array[index]`).
	mut element_index := -1 // of the reference
	mut element_node := -1 // the declarator
	for i, member in members {
		if t.typ(t.nodes[member].parent) == .variable_declarator {
			element_index = i
			element_node = t.nodes[member].parent
			break
		}
	}
	element_id := if element_node >= 0 { t.node(element_node, .id) or { -1 } } else { -1 }
	element_name := upsp_name(t, element_id)
	mut element_variable := -1
	body_scopes := un_scopes(tree, body_scope)
	if element_name != '' {
		element_variable = tree.find_variable(body_scope, element_name, -1)
		// isElementNameShadowed
		if body_scopes.any(it != body_scope && tree.find_variable(it, element_name, -1) != element_variable) {
			return finding
		}
		// isElementReassignedWhileArrayIsRead
		if array_references.len > 1 && element_variable >= 0 {
			element_start := t.nodes[element_id].start
			if tree.variables[element_variable].references.any(tree.references[it].write
				&& node_start(tree.references[it].identifier) != element_start) {
				return finding
			}
		}
	}

	// shouldFixProblem
	if !is_standard_update
		|| members.any(unc_is_reference_context(t, un_outermost_chain_and_ts_expression(t, it)))
		|| (element_id >= 0 && t.node(element_id, .type_annotation) != none)
		|| length_references.any(!unfl_node_contains(t, test, tree.references[it].identifier)) {
		return finding
	}
	opening := tokens.after(t.nodes[node].start + 'for'.len, false)?
	if un_has_comment_in_range(tokens, opening.start, closing.end) {
		return finding
	}
	for v in [index_variable, element_variable, length_variable] {
		// someVariablesLeakOutOfTheLoop
		if v >= 0 && tree.variables[v].references.any(!(for_scope >= 0
			&& unfl_scope_contains(tree, for_scope, tree.references[it].from))
			&& !unfl_node_contains(t, node, tree.references[it].identifier)) {
			return finding
		}
	}

	// isIndexVariableUsedElsewhereInTheLoopBody
	mut should_generate_index := false
	for reference in index_references {
		parent := c.unfl_reference_parent(t, tree, reference)
		if !un_is_type(t, parent, .member_expression)
			|| upsp_name(t, t.node(parent, .object) or { -1 }) != array_name {
			should_generate_index = true
			break
		}
	}
	if should_generate_index {
		mut visited := []int{}
		if c.unfl_entries(mut ctx, array, mut visited) == .unsupported {
			return finding
		}
	}

	// The fix.
	element := if element_name != '' {
		element_name
	} else {
		un_available_variable_name(tree, unb_singular(array_name) or { 'element' }, body_scopes, fn (_ string) bool {
			return true
		}) or { return finding }
	}
	mut declaration_kind := 'const'
	mut declaration_element := element
	mut removes_declaration := true
	mut declaration := -1
	mut declarators := []int{}
	if element_node >= 0 {
		declaration = t.nodes[element_node].parent
		declarators = t.list(declaration, .declarations) or { return finding }
		if t.typ(element_id) in [.object_pattern, .array_pattern] {
			removes_declaration = array_references.len == 1
		}
		if removes_declaration {
			declaration_kind = t.string_of(declaration, .kind) or { 'const' }
			declaration_element = c.un_text(t, element_id)
		}
	}
	head := if should_generate_index {
		'${declaration_kind} [${info.index_name}, ${declaration_element}] of ${array_name}.entries()'
	} else {
		'${declaration_kind} ${declaration_element} of ${array_name}'
	}
	init := t.node(node, .init)?
	// The parentheses around the update are not part of its range.
	mut fixes := [
		fix_replace_range(t.nodes[init].start, c.unb_parenthesized_range(t, tokens, update).end, head),
	]
	for i, member in members {
		if i == element_index {
			continue
		}
		// `array[/* comment */ index]` is replaced as a whole.
		if tokens.comments_inside(t.nodes[member].start, t.nodes[member].end).len > 0 {
			return finding
		}
		fixes << unarrays2_replace(t, member, element)
	}
	if element_node >= 0 {
		element_init := t.node(element_node, .init) or { return finding }
		// getRemovalRange
		mut start := t.nodes[element_init].start
		mut end := t.nodes[element_init].end
		if removes_declaration {
			position := declarators.index(element_node)
			if declarators.len == 1 {
				start = t.nodes[declaration].start
				end = t.nodes[declaration].end
			} else if position == 0 {
				start = t.nodes[element_node].start
				end = t.nodes[declarators[1]].start
			} else {
				start = t.nodes[declarators[position - 1]].end
				end = t.nodes[element_node].end
			}
		}
		// A comment inside the rewritten range would be lost.
		if un_has_comment_in_range(tokens, start, end) {
			return finding
		}
		fixes << if !removes_declaration {
			unarrays2_replace(t, element_init, element)
		} else if declarators.len == 1 {
			c.unc_remove_statement(t, tokens, declaration, declaration, false)
		} else {
			fix_remove_range(start, end)
		}
	}
	return c.unarrays2_with_fixes(finding, fixes)
}

fn (mut c Checker) lint_unicorn_no_for_loop(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .for_statement {
			continue
		}
		stats.checked++
		findings << c.unfl_problem(mut ctx, node) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
