module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-has-check` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its fix.

const uphascheck_messages = {
	'prefer-has-check': 'Prefer `.has(…)` when checking existence.'
}

const uphascheck_map_types = ['Map', 'ReadonlyMap', 'WeakMap']

// The collections whose `get()` gives null for a missing entry.
const uphascheck_null_types = ['FormData', 'Headers', 'URLSearchParams']

// UphascheckSafety is the `kind` of the value types that make a comparison the same as `has()`.
enum UphascheckSafety {
	truthy
	not_undefined
	not_nullish
}

// UphascheckCollection is a collection: a map with the type of its values (the members of a union,
// from the types, or a node of the syntax), or one of the others.
struct UphascheckCollection {
	is_map      bool
	type_name   string
	value_types []TypeResponse
	value_node  int = -1
}

fn (mut c Checker) lint_unicorn_prefer_has_check(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['get']
			arguments_length: 1
			computed:         false
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		stats.checked++
		if finding := c.uphascheck_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

fn (mut c Checker) uphascheck_problem(mut ctx UnCtx, call int) ?Finding {
	t := ctx.t
	callee := t.node(call, .callee)?
	property := t.node(callee, .property)?
	receiver := t.node(callee, .object)?
	finding := Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-has-check'
	}
	// getComparison
	target := unb_outermost_ts(t, call)
	comparison := t.nodes[target].parent
	operator := if un_is_type(t, comparison, .binary_expression) {
		t.string_of(comparison, .operator) or { '' }
	} else {
		''
	}
	if operator in ['!==', '===', '!=', '=='] {
		left := t.node(comparison, .left)?
		value := if left == target { t.node(comparison, .right)? } else { left }
		if !c.uphascheck_is_missing_check(mut ctx, receiver, operator, value) {
			return none
		}
		return c.uncollections_comment_safe(ctx.tokens, c.uncollections_add_fix(finding, [
			c.uphascheck_fix(ctx, call, receiver, comparison, operator),
		]), unb_node_range(t, comparison), [])
	}
	if !c.un_is_boolean_context(ctx, call) {
		return none
	}
	collection := c.uphascheck_collection(mut ctx, receiver)?
	if !collection.is_map || !c.uphascheck_is_safe_map(mut ctx, receiver, .truthy) {
		return none
	}
	return c.uncollections_add_fix(finding, [
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'has'),
	])
}

// uphascheck_fix ports getComparisonFix.
fn (c &Checker) uphascheck_fix(ctx &UnCtx, call int, receiver int, comparison int, operator string) Fix {
	t := ctx.t
	is_positive := operator in ['!==', '!=']
	object := c.unb_member_object_text(t, ctx.tokens, receiver, if is_positive {
		comparison
	} else {
		receiver
	})
	argument := c.un_parenthesized_text(t, ctx.tokens, un_argument_at(t, call, 0))
	mut text := '${if is_positive { '' } else { '!' }}${object}.has(${argument})'
	start := t.nodes[comparison].start
	if c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(start, false), text) {
		text = ';${text}'
	}
	return fix_replace_range(start, t.nodes[comparison].end, text)
}

// uphascheck_is_missing_check ports getCallKind and isMatchingMissingValue: the comparison tells
// whether the entry is missing, whatever its value is.
fn (mut c Checker) uphascheck_is_missing_check(mut ctx UnCtx, receiver int, operator string, value int) bool {
	collection := c.uphascheck_collection(mut ctx, receiver) or { return false }
	is_loose := operator in ['!=', '==']
	is_undefined := c.unc_is_undefined_sentinel(ctx.root, ctx.t, value)
	is_null := c.unb_is_null_literal(ctx.t, value)
	if !collection.is_map {
		return is_null || (is_loose && is_undefined)
	}
	if is_undefined {
		return c.uphascheck_is_safe_map(mut ctx, receiver, if is_loose {
			UphascheckSafety.not_nullish
		} else {
			UphascheckSafety.not_undefined
		})
	}
	return is_null && is_loose && c.uphascheck_is_safe_map(mut ctx, receiver, .not_nullish)
}

// uphascheck_collection ports getCollectionInfo.
fn (mut c Checker) uphascheck_collection(mut ctx UnCtx, node int) ?UphascheckCollection {
	if collection := c.uphascheck_collection_from_types(ctx, node) {
		return collection
	}
	mut visited := map[int]bool{}
	return c.uphascheck_collection_from_syntax(ctx, node, mut visited)
}

// uphascheck_collection_from_types ports getCollectionInfoFromTypeInformation.
fn (mut c Checker) uphascheck_collection_from_types(ctx &UnCtx, node int) ?UphascheckCollection {
	typ := c.un_ts_type(ctx, node)?
	return c.uphascheck_collection_of_type(typ) or { return none }
}

// uphascheck_collection_of_type ports getCollectionInfoFromType: none for a type that is not one.
fn (mut c Checker) uphascheck_collection_of_type(typ TypeResponse) !UphascheckCollection {
	none_of_them := error('not a collection')
	if unc_is_unknown_type(typ) || unc_is_nullish_type(typ) {
		return none_of_them
	}
	if typ.flags & type_flag_union != 0 {
		mut collections := []UphascheckCollection{}
		for member in c.members_of(typ)! {
			collections << c.uphascheck_collection_of_type(member)!
		}
		if collections.len == 0 {
			return none_of_them
		}
		first := collections[0]
		if collections.any(it.is_map != first.is_map) {
			return none_of_them
		}
		if !first.is_map {
			return first
		}
		mut value_types := []TypeResponse{}
		for collection in collections {
			value_types << collection.value_types
		}
		return UphascheckCollection{
			...first
			value_types: value_types
		}
	}
	if typ.flags & type_flag_intersection != 0 {
		for member in c.members_of(typ)! {
			collection := c.uphascheck_collection_of_type(member) or { continue }
			if collection.is_map {
				return collection
			}
		}
		return none_of_them
	}
	name := c.uphascheck_builtin_name(typ)!
	if name in uphascheck_null_types {
		return UphascheckCollection{
			type_name: name
		}
	}
	if name !in uphascheck_map_types {
		return none_of_them
	}
	arguments := c.type_args(typ)!
	return UphascheckCollection{
		is_map:      true
		type_name:   name
		value_types: if arguments.len > 0 { [arguments.last()] } else { [] }
	}
}

// uphascheck_builtin_name ports getBuiltinTypeName: the name of a type of the default libraries, ''
// for another one.
fn (mut c Checker) uphascheck_builtin_name(typ TypeResponse) !string {
	symbol := c.unb_type_symbol(typ)!
	return if c.unc_is_default_library_symbol(symbol)! { symbol.name } else { '' }
}

// uphascheck_alias_annotation ports getNonGenericTypeAliasAnnotation: the type of an alias without type
// parameters, -1 for another definition.
fn uphascheck_alias_annotation(t &estree.EsTree, d UnbDefinition) int {
	if d.def.kind != .type_definition || !un_is_type(t, d.node, .ts_type_alias_declaration) {
		return -1
	}
	if parameters := t.node(d.node, .type_parameters) {
		if (t.list(parameters, .params) or { []int{} }).len > 0 {
			return -1
		}
	}
	return t.node(d.node, .type_annotation) or { -1 }
}

// uphascheck_last_type_argument is `getTypeReferenceArguments(node).at(-1)`, -1 for none.
fn uphascheck_last_type_argument(t &estree.EsTree, node int) int {
	arguments := t.node(node, .type_arguments) or { return -1 }
	params := t.list(arguments, .params) or { return -1 }
	return if params.len > 0 { params.last() } else { -1 }
}

// uphascheck_collection_from_annotation ports getCollectionInfoFromTypeAnnotation.
fn (mut c Checker) uphascheck_collection_from_annotation(ctx &UnCtx, node int, mut visited map[int]bool) ?UphascheckCollection {
	t := ctx.t
	if node < 0 {
		return none
	}
	match t.typ(node) {
		.ts_type_annotation {
			return c.uphascheck_collection_from_annotation(ctx, t.node(node, .type_annotation)?, mut
				visited)
		}
		.ts_type_operator {
			if (t.string_of(node, .operator) or { '' }) != 'readonly' {
				return none
			}
			return c.uphascheck_collection_from_annotation(ctx, t.node(node, .type_annotation)?, mut
				visited)
		}
		.ts_type_reference {
			type_name := t.node(node, .type_name)?
			if t.typ(type_name) != .identifier {
				return none
			}
			name := t.string_of(type_name, .name)?
			d := c.unb_type_reference_definition(ctx.root, t, name, c.un_scope_of(ctx, node)) or {
				if name in uphascheck_map_types {
					return UphascheckCollection{
						is_map:     true
						type_name:  name
						value_node: uphascheck_last_type_argument(t, node)
					}
				}
				if name in uphascheck_null_types {
					return UphascheckCollection{
						type_name: name
					}
				}
				return none
			}
			if visited[d.name] {
				return none
			}
			visited[d.name] = true
			return c.uphascheck_collection_from_annotation(ctx, uphascheck_alias_annotation(t, d), mut
				visited)
		}
		else {
			return none
		}
	}
}

// uphascheck_annotated_collection is getCollectionInfoFromTypeAnnotation of a node's own annotation.
fn (mut c Checker) uphascheck_annotated_collection(ctx &UnCtx, node int) ?UphascheckCollection {
	mut visited := map[int]bool{}
	return c.uphascheck_collection_from_annotation(ctx, ctx.t.node(node, .type_annotation)?, mut
		visited)
}

// uphascheck_is_new: `new Map(…)` of the global one, for one of the names.
fn (mut c Checker) uphascheck_is_new(ctx &UnCtx, node int, names []string) bool {
	return un_is_new(ctx.t, node, names: names)
		&& c.un_is_global_identifier(ctx, ctx.t.node(node, .callee) or { -1 })
}

// uphascheck_collection_from_syntax ports getCollectionInfoFromSyntax.
fn (mut c Checker) uphascheck_collection_from_syntax(ctx &UnCtx, from int, mut visited map[int]bool) ?UphascheckCollection {
	t := ctx.t
	if collection := c.uphascheck_annotated_collection(ctx, from) {
		return collection
	}
	node := unb_unwrap_ts(t, from)
	if c.uphascheck_is_new(ctx, node, ['Map', 'WeakMap', 'FormData', 'Headers', 'URLSearchParams']) {
		name := t.string_of(t.node(node, .callee)?, .name)?
		return UphascheckCollection{
			is_map:    name in uphascheck_map_types
			type_name: name
		}
	}
	if t.typ(node) != .identifier {
		return none
	}
	v := c.un_find_variable(ctx, node)
	if v < 0 || visited[v] {
		return none
	}
	def := c.un_only_definition(ctx, v)?
	visited[v] = true
	if name := c.es_index_of(t, def.name) {
		if collection := c.uphascheck_annotated_collection(ctx, name) {
			return collection
		}
	}
	initializer := c.unb_definition_initializer_of(t, def, 'const')?
	return c.uphascheck_collection_from_syntax(ctx, initializer, mut visited)
}

// uphascheck_is_safe_map ports hasSafeMapValueType: no value of the map is what a missing entry gives.
fn (mut c Checker) uphascheck_is_safe_map(mut ctx UnCtx, node int, safety UphascheckSafety) bool {
	if is_safe := c.uphascheck_constructor_safety(mut ctx, unb_unwrap_ts(ctx.t, node), safety) {
		return is_safe
	}
	if collection := c.uphascheck_collection_from_types(ctx, node) {
		if collection.value_types.len > 0
			&& c.uphascheck_are_safe_types(collection.value_types, safety) or { false } {
			return true
		}
	}
	mut visited := map[int]bool{}
	return c.uphascheck_is_safe_syntax(ctx, node, safety, mut visited)
}

// uphascheck_constructor_safety ports getMapConstructorValueSafety: none when the entries are not
// written there.
fn (mut c Checker) uphascheck_constructor_safety(mut ctx UnCtx, node int, safety UphascheckSafety) ?bool {
	t := ctx.t
	if !c.uphascheck_is_new(ctx, node, ['Map', 'WeakMap']) {
		return none
	}
	arguments := t.list(node, .arguments)?
	if arguments.len == 0 {
		return true
	}
	if arguments.len != 1 || t.typ(arguments[0]) != .array_expression {
		return none
	}
	for entry in t.list(arguments[0], .elements)? {
		if !un_is_type(t, entry, .array_expression) {
			return false
		}
		parts := t.list(entry, .elements)?
		if parts.len < 2 || parts[1] < 0 || t.typ(parts[1]) == .spread_element
			|| !c.uphascheck_is_safe_expression(mut ctx, parts[1], safety) {
			return false
		}
	}
	return true
}

// uphascheck_is_safe_expression ports isDefinitelySafeExpression.
fn (mut c Checker) uphascheck_is_safe_expression(mut ctx UnCtx, node int, safety UphascheckSafety) bool {
	if result := c.un_static_value_if_no_side_effects(mut ctx, node) {
		value := result.value
		return match safety {
			.truthy { stv_to_boolean(value) }
			.not_undefined { value.kind != .undefined_ }
			.not_nullish { value.kind !in [.undefined_, .null_] }
		}
	}
	return ctx.t.typ(node) in [.array_expression, .arrow_function_expression, .class_expression,
		.function_expression, .new_expression, .object_expression]
}

// uphascheck_is_safe_syntax ports hasSafeMapValueTypeFromSyntax.
fn (mut c Checker) uphascheck_is_safe_syntax(ctx &UnCtx, from int, safety UphascheckSafety, mut visited map[int]bool) bool {
	t := ctx.t
	if collection := c.uphascheck_annotated_collection(ctx, from) {
		if collection.is_map {
			return c.uphascheck_is_safe_value_annotation(ctx, collection.value_node, safety)
		}
	}
	node := unb_unwrap_ts(t, from)
	// getMapNewExpressionValueSafety
	if c.uphascheck_is_new(ctx, node, ['Map', 'WeakMap']) {
		return c.uphascheck_is_safe_value_annotation(ctx, uphascheck_last_type_argument(t, node),
			safety)
	}
	if t.typ(node) != .identifier {
		return false
	}
	v := c.un_find_variable(ctx, node)
	if v < 0 || visited[v] {
		return false
	}
	def := c.un_only_definition(ctx, v) or { return false }
	// hasSafeMapValueTypeFromDefinition
	if name := c.es_index_of(t, def.name) {
		if collection := c.uphascheck_annotated_collection(ctx, name) {
			if collection.is_map {
				return c.uphascheck_is_safe_value_annotation(ctx, collection.value_node, safety)
			}
		}
	}
	initializer := c.unb_definition_initializer_of(t, def, 'const') or { return false }
	visited[v] = true
	is_safe := c.uphascheck_is_safe_syntax(ctx, initializer, safety, mut visited)
	visited.delete(v)
	return is_safe
}

fn (mut c Checker) uphascheck_is_safe_value_annotation(ctx &UnCtx, node int, safety UphascheckSafety) bool {
	mut visited := map[int]bool{}
	return c.uphascheck_is_safe_annotation(ctx, node, safety, mut visited)
}

// uphascheck_is_safe_annotation ports hasSafeValueTypeAnnotation.
fn (mut c Checker) uphascheck_is_safe_annotation(ctx &UnCtx, node int, safety UphascheckSafety, mut visited map[int]bool) bool {
	t := ctx.t
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_operator {
			return (t.string_of(node, .operator) or { '' }) == 'readonly'
				&& c.uphascheck_is_safe_annotation(ctx, t.node(node, .type_annotation) or { -1 }, safety, mut
					visited)
		}
		.ts_union_type, .ts_intersection_type {
			for member in t.list(node, .types) or { return true } {
				if !c.uphascheck_is_safe_annotation(ctx, member, safety, mut visited) {
					return false
				}
			}
			return true
		}
		.ts_null_keyword {
			return safety == .not_undefined
		}
		.ts_big_int_keyword, .ts_boolean_keyword, .ts_number_keyword, .ts_string_keyword,
		.ts_type_literal {
			return safety != .truthy
		}
		.ts_array_type, .ts_constructor_type, .ts_function_type, .ts_object_keyword,
		.ts_symbol_keyword, .ts_tuple_type {
			return true
		}
		.ts_literal_type {
			// The value of a literal type is not null nor undefined.
			return safety != .truthy
				|| uphascheck_is_truthy_literal(t, t.node(node, .literal) or { return false })
		}
		.ts_type_reference {
			return c.uphascheck_is_safe_reference(ctx, node, safety, mut visited)
		}
		else {
			return false
		}
	}
}

// uphascheck_is_truthy_literal is Boolean(getLiteralTypeValue(node)): a literal, a template without
// expressions, or a negative number.
fn uphascheck_is_truthy_literal(t &estree.EsTree, node int) bool {
	if t.typ(node) == .template_literal {
		return un_static_string_value(t, node) or { '' } != ''
	}
	literal := if t.typ(node) == .unary_expression {
		t.node(node, .argument) or { return false }
	} else {
		node
	}
	value := un_literal_js_value(t, literal) or { return false }
	return match value.kind {
		.boolean_ { value.boolean }
		.number_ { value.number != 0 }
		.string_ { value.text != '' }
		.bigint_ { value.text != '0' }
		else { false }
	}
}

// uphascheck_is_safe_reference ports isSafeTypeReferenceAnnotation.
fn (mut c Checker) uphascheck_is_safe_reference(ctx &UnCtx, node int, safety UphascheckSafety, mut visited map[int]bool) bool {
	t := ctx.t
	type_name := t.node(node, .type_name) or { return false }
	if t.typ(type_name) != .identifier {
		return false
	}
	name := t.string_of(type_name, .name) or { return false }
	d := c.unb_type_reference_definition(ctx.root, t, name, c.un_scope_of(ctx, type_name)) or {
		return false
	}
	if visited[d.name] {
		return false
	}
	alias := uphascheck_alias_annotation(t, d)
	if alias >= 0 {
		visited[d.name] = true
		is_safe := c.uphascheck_is_safe_annotation(ctx, alias, safety, mut visited)
		visited.delete(d.name)
		return is_safe
	}
	return safety != .truthy && (d.def.kind == .class_name
		|| (d.def.kind == .type_definition && un_is_type(t, d.node, .ts_interface_declaration)))
}

// uphascheck_are_safe_types: every member of the union of the types is safe. The API of a TypeScript in
// a process of its own has no getUnionType: the members it would leave out of the union are left out
// here.
fn (mut c Checker) uphascheck_are_safe_types(types []TypeResponse, safety UphascheckSafety) !bool {
	mut members := types.clone()
	if types.len > 1 && c.client.linked() {
		members = [c.client.union_type(c.snapshot, c.project, types.map(it.id))!]
	} else if types.len > 1 {
		members = types.filter(it.flags & type_flag_never == 0)
		if !c.strict_null_checks && members.any(!unc_is_nullish_type(it)) {
			members = members.filter(!unc_is_nullish_type(it))
		}
		if members.len == 0 {
			members = [types[0]]
		}
	}
	for member in members {
		is_safe := match safety {
			.truthy { c.uphascheck_is_truthy_type(member)! }
			.not_undefined { c.uphascheck_is_not_type(member, ['undefined', 'void'])! }
			.not_nullish { c.uphascheck_is_not_type(member, ['undefined', 'void', 'null'])! }
		}
		if !is_safe {
			return false
		}
	}
	return true
}

// uphascheck_constraint is the other type getConstrainedType gives, the null one for the same type.
fn (mut c Checker) uphascheck_constraint(typ TypeResponse) !TypeResponse {
	if typ.flags & type_flag_type_parameter == 0 {
		return TypeResponse{}
	}
	constraint := c.base_constraint(typ)!
	return if constraint.id == typ.id { TypeResponse{} } else { constraint }
}

// uphascheck_is_not_type ports isDefinitelyNotType.
fn (mut c Checker) uphascheck_is_not_type(typ TypeResponse, names []string) !bool {
	if unc_is_unknown_type(typ) {
		return false
	}
	if typ.flags & type_flag_type_parameter != 0 {
		constraint := c.uphascheck_constraint(typ)!
		return !constraint.is_null() && c.uphascheck_is_not_type(constraint, names)!
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		for member in c.members_of(typ)! {
			if !c.uphascheck_is_not_type(member, names)! {
				return false
			}
		}
		return true
	}
	return typ.intrinsic_name !in names
}

// uphascheck_is_truthy_type ports isDefinitelyTruthyType.
fn (mut c Checker) uphascheck_is_truthy_type(typ TypeResponse) !bool {
	if unc_is_unknown_type(typ) || unc_is_nullish_type(typ) {
		return false
	}
	constraint := c.uphascheck_constraint(typ)!
	if !constraint.is_null() {
		return c.uphascheck_is_truthy_type(constraint)
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		for member in c.members_of(typ)! {
			if !c.uphascheck_is_truthy_type(member)! {
				return false
			}
		}
		return true
	}
	if typ.intrinsic_name in ['bigint', 'boolean', 'false', 'number', 'string', 'void'] {
		return false
	}
	// `object` is what typeToString gives for its type.
	if typ.intrinsic_name in ['true', 'symbol', 'object'] {
		return true
	}
	if typ.flags & type_flag_string_literal != 0 {
		return sbe_is_truthy_string(typ)
	}
	if typ.flags & type_flag_number_literal != 0 {
		return typ.value.f64() != 0
	}
	if typ.flags & type_flag_bigint_literal != 0 {
		return typ.value.str() !in ['0', '-0']
	}
	return c.uphascheck_builtin_name(typ)! in ['Array', 'ReadonlyArray']
		|| c.signatures_of(typ, signature_kind_call)!.len > 0
		|| c.signatures_of(typ, signature_kind_construct)!.len > 0
}
