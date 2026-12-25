module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-aggregate-error` rule of eslint-plugin-unicorn 81.0.2:
// `if (errors.length > 0) throw new Error(…)`, where the array is known (by an annotation of the file
// or by its type) to be one of errors.

const unpae_messages = {
	'prefer-aggregate-error': 'Use `AggregateError` when throwing collected errors.'
}

fn (mut c Checker) lint_unicorn_prefer_aggregate_error(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		statement := un_single_statement(t, unclasses_child(t, node, .consequent))
		if !un_is_type(t, statement, .throw_statement) {
			continue
		}
		error := unclasses_child(t, statement, .argument)
		if !un_is_new(t, error, names: ['Error'], maximum_arguments: 2) {
			continue
		}
		callee := unclasses_child(t, error, .callee)
		if !c.unb_is_global_identifier(root, t, callee) {
			continue
		}
		collection := c.unpae_guarded_collection(t, node, mut types)!
		if collection < 0 || !c.unc_is_global_name_available(root, t, 'AggregateError', error) {
			continue
		}
		arguments := unclasses_list(t, error, .arguments)
		has_fix := !c.unb_would_remove_comments(tokens, unb_node_range(t, error), arguments.map(c.unb_parenthesized_range(t,
			tokens, it)), false)
		mut fix := Fix{}
		if has_fix {
			mut texts := [c.un_text(t, collection)]
			texts << arguments.map(c.unb_call_argument_text(t, tokens, it))
			fix = fix_replace_range(t.nodes[error].start, t.nodes[error].end, 'new AggregateError(${texts.join(', ')})')
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, callee)
			message_id: 'prefer-aggregate-error'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpae_is_collection_name is `/[Ee]rrors$|[Ee]rror(?:List|Array|Collection)$/u`.
fn unpae_is_collection_name(name string) bool {
	for suffix in ['rrors', 'rrorList', 'rrorArray', 'rrorCollection'] {
		if name.ends_with('e${suffix}') || name.ends_with('E${suffix}') {
			return true
		}
	}
	return false
}

// unpae_guarded_collection ports getGuardedErrorCollection: the only array of errors the test of the
// `if` requires not to be empty, -1 for none.
fn (mut c Checker) unpae_guarded_collection(t &estree.EsTree, node int, mut types UnbTypeContext) !int {
	mut found := -1
	for operand in unb_logical_operands(t, un_unwrap_ts_expression(t, unclasses_child(t, node,
		.test)), '&&') {
		collection := c.unpae_length_check_object(t, operand, mut types)!
		if collection < 0 {
			continue
		}
		if found >= 0 {
			return -1
		}
		found = collection
	}
	return found
}

// unpae_length_check_object ports getPositiveLengthCheckObject.
fn (mut c Checker) unpae_length_check_object(t &estree.EsTree, from int, mut types UnbTypeContext) !int {
	node := un_unwrap_ts_expression(t, from)
	object := c.unpae_length_object(t, node, mut types)!
	if object >= 0 {
		return object
	}
	if !un_is_type(t, node, .binary_expression) {
		return -1
	}
	operator := unclasses_text(t, node, .operator)
	left := unclasses_child(t, node, .left)
	right := unclasses_child(t, node, .right)
	left_object := c.unpae_length_object(t, left, mut types)!
	if left_object >= 0 && unpae_is_positive_comparison(t, operator, right, true) {
		return left_object
	}
	right_object := c.unpae_length_object(t, right, mut types)!
	if right_object >= 0 && unpae_is_positive_comparison(t, operator, left, false) {
		return right_object
	}
	return -1
}

// unpae_length_object ports getLengthObject: the array of errors of `errors.length`.
fn (mut c Checker) unpae_length_object(t &estree.EsTree, from int, mut types UnbTypeContext) !int {
	node := un_unwrap_ts_expression(t, from)
	if !un_is_member(t, node, properties: ['length'], optional: false) {
		return -1
	}
	object := un_unwrap_ts_expression(t, unclasses_child(t, node, .object))
	if !un_is_type(t, object, .identifier)
		|| !unpae_is_collection_name(unclasses_text(t, object, .name))
		|| !c.unb_is_target(t, object, unb_array_options(), mut types)
		|| !c.unpae_has_evidence(t, object, mut types)! {
		return -1
	}
	return object
}

// unpae_is_positive_comparison ports isPositiveLengthComparison.
fn unpae_is_positive_comparison(t &estree.EsTree, operator string, value_node int, length_on_left bool) bool {
	node := un_unwrap_ts_expression(t, value_node)
	if !un_is_type(t, node, .literal) {
		return false
	}
	value := t.get(node, .value)
	if value is f64 {
		if operator in ['!==', '!='] {
			return value == 0
		}
		return if length_on_left {
			(operator == '>' && value >= 0) || (operator == '>=' && value >= 1)
		} else {
			(operator == '<' && value >= 0) || (operator == '<=' && value >= 1)
		}
	}
	return false
}

// unpae_has_evidence ports hasErrorCollectionEvidence.
fn (mut c Checker) unpae_has_evidence(t &estree.EsTree, node int, mut types UnbTypeContext) !bool {
	tree := c.scope_tree(types.root)
	v := tree.find_variable(c.unb_scope_of(types.root, t, node), unclasses_text(t, node, .name), -1)
	if v >= 0 && tree.variables[v].defs.len > 0 {
		definition := tree.variables[v].defs[0]
		if name := c.es_index_of(t, definition.name) {
			mut visited := map[int]bool{}
			if c.unpae_is_error_array_annotation(types.root, t, unclasses_child(t, name, .type_annotation),
				tree.get_scope(definition.name), mut visited) {
				return true
			}
		}
	}
	typ := c.unb_type_of(t, node, types.abs_path, mut types.stats) or { return false }
	return c.unpae_is_error_array_type(typ, [])!
}

// unpae_unwrap_annotation ports unwrapTypeAnnotation.
fn unpae_unwrap_annotation(t &estree.EsTree, from int) int {
	mut node := from
	if un_is_type(t, node, .ts_type_annotation) {
		node = unclasses_child(t, node, .type_annotation)
	}
	if un_is_type(t, node, .ts_type_operator) && unclasses_text(t, node, .operator) == 'readonly' {
		return unclasses_child(t, node, .type_annotation)
	}
	return if un_is_type(t, node, .ts_named_tuple_member) {
		unclasses_child(t, node, .element_type)
	} else {
		node
	}
}

// unpae_alias is the type of the alias a variable is, and the scope where it is written.
fn (mut c Checker) unpae_alias(root C.vt_node, t &estree.EsTree, v int) (int, int) {
	tree := c.scope_tree(root)
	if v < 0 || tree.variables[v].defs.len == 0
		|| tree.variables[v].defs[0].kind != .type_definition {
		return -1, 0
	}
	name := c.es_index_of(t, tree.variables[v].defs[0].name) or { return -1, 0 }
	declaration := t.nodes[name].parent
	if !un_is_type(t, declaration, .ts_type_alias_declaration) {
		return -1, 0
	}
	return unclasses_child(t, declaration, .type_annotation), tree.get_scope(tree.variables[v].defs[0].name)
}

// unpae_is_error_annotation ports isErrorTypeAnnotation.
fn (mut c Checker) unpae_is_error_annotation(root C.vt_node, t &estree.EsTree, from int, scope int, mut visited map[int]bool) bool {
	node := unpae_unwrap_annotation(t, from)
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_type_reference {
			name := unb_type_name(t, unclasses_child(t, node, .type_name)) or { return false }
			tree := c.scope_tree(root)
			v := tree.find_variable(scope, name, -1)
			if name in un_builtin_errors && (v < 0 || tree.variables[v].defs.len == 0) {
				return true
			}
			if v in visited {
				return false
			}
			alias, alias_scope := c.unpae_alias(root, t, v)
			if alias < 0 {
				return false
			}
			visited[v] = true
			is_error := c.unpae_is_error_annotation(root, t, alias, alias_scope, mut visited)
			visited.delete(v)
			return is_error
		}
		.ts_union_type {
			for member in unclasses_list(t, node, .types) {
				if !c.unpae_is_error_annotation(root, t, member, scope, mut visited) {
					return false
				}
			}
			return true
		}
		.ts_intersection_type {
			for member in unclasses_list(t, node, .types) {
				if c.unpae_is_error_annotation(root, t, member, scope, mut visited) {
					return true
				}
			}
			return false
		}
		else {
			return false
		}
	}
}

// unpae_is_error_array_annotation ports isErrorArrayTypeAnnotation.
fn (mut c Checker) unpae_is_error_array_annotation(root C.vt_node, t &estree.EsTree, from int, scope int, mut visited map[int]bool) bool {
	node := unpae_unwrap_annotation(t, from)
	if node < 0 {
		return false
	}
	match t.typ(node) {
		.ts_array_type {
			return c.unpae_is_error_annotation(root, t, unclasses_child(t, node, .element_type),
				scope, mut visited)
		}
		.ts_tuple_type {
			elements := unclasses_list(t, node, .element_types)
			for element in elements {
				is_error := if t.typ(element) == .ts_rest_type {
					c.unpae_is_error_array_annotation(root, t, unclasses_child(t, element, .type_annotation),
						scope, mut visited)
				} else {
					c.unpae_is_error_annotation(root, t, element, scope, mut visited)
				}
				if !is_error {
					return false
				}
			}
			return elements.len > 0
		}
		.ts_type_reference {
			return c.unpae_is_error_array_reference(root, t, node, scope, mut visited)
		}
		.ts_union_type {
			for member in unclasses_list(t, node, .types) {
				if !c.unpae_is_error_array_annotation(root, t, member, scope, mut visited) {
					return false
				}
			}
			return true
		}
		.ts_intersection_type {
			for member in unclasses_list(t, node, .types) {
				if c.unpae_is_error_array_annotation(root, t, member, scope, mut visited) {
					return true
				}
			}
			return false
		}
		else {
			return false
		}
	}
}

// unpae_is_error_array_reference ports isErrorArrayTypeReferenceAnnotation.
fn (mut c Checker) unpae_is_error_array_reference(root C.vt_node, t &estree.EsTree, node int, scope int, mut visited map[int]bool) bool {
	name := unb_type_name(t, unclasses_child(t, node, .type_name)) or { return false }
	arguments := unclasses_child(t, node, .type_arguments)
	if arguments >= 0 && name in ['Array', 'ReadonlyArray'] {
		params := unclasses_list(t, arguments, .params)
		if params.len == 1 {
			return c.unpae_is_error_annotation(root, t, params[0], scope, mut visited)
		}
	}
	v := c.scope_tree(root).find_variable(scope, name, -1)
	if v in visited {
		return false
	}
	alias, alias_scope := c.unpae_alias(root, t, v)
	if alias < 0 {
		return false
	}
	visited[v] = true
	is_error := c.unpae_is_error_array_annotation(root, t, alias, alias_scope, mut visited)
	visited.delete(v)
	return is_error
}

// unpae_is_error_type ports isErrorType.
fn (mut c Checker) unpae_is_error_type(typ TypeResponse, from []int) !bool {
	if typ.id in from {
		return false
	}
	mut visited := from.clone()
	visited << typ.id
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if !c.unpae_is_error_type(member, visited)! {
				return false
			}
		}
		return true
	}
	if typ.flags & type_flag_intersection != 0 {
		for member in c.members_of(typ)! {
			if c.unpae_is_error_type(member, visited)! {
				return true
			}
		}
		return false
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unpae_is_error_type(constraint, visited)!
	}
	symbol := c.unb_type_symbol(typ)!
	if symbol.name in un_builtin_errors && c.unc_is_default_library_symbol(symbol)! {
		return true
	}
	for base in c.unb_ts_base_types(typ)! {
		if c.unpae_is_error_type(base, visited)! {
			return true
		}
	}
	return false
}

// unpae_is_error_array_type ports isErrorArrayType.
fn (mut c Checker) unpae_is_error_array_type(typ TypeResponse, from []int) !bool {
	if typ.id in from {
		return false
	}
	mut visited := from.clone()
	visited << typ.id
	if typ.flags & type_flag_union != 0 {
		for member in c.members_of(typ)! {
			if !c.unpae_is_error_array_type(member, visited)! {
				return false
			}
		}
		return true
	}
	if typ.flags & type_flag_intersection != 0 {
		for member in c.members_of(typ)! {
			if c.unpae_is_error_array_type(member, visited)! {
				return true
			}
		}
		return false
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.unpae_is_error_array_type(constraint, visited)!
	}
	if !c.is_array(typ)! && !c.is_tuple(typ)! {
		return false
	}
	arguments := c.type_args(typ)!
	for argument in arguments {
		if !c.unpae_is_error_type(argument, [])! {
			return false
		}
	}
	return arguments.len > 0
}
