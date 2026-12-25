module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-array-from-async` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes and its suggestions. It reads types to know that a `for…of` without
// `await` walks a string or an array of primitive values.

const uaasync_messages = {
	'prefer-array-from-async':            'Prefer `Array.fromAsync()` over array accumulation loops.'
	'prefer-array-from-async/suggestion': 'Replace the loop with `Array.fromAsync()`.'
}

// The types whose intrinsicName is one of primitiveTypeNames.
const uaasync_primitive_flags = type_flag_undefined | type_flag_null | type_flag_string | type_flag_number | type_flag_bigint | type_flag_boolean_like | u32(512)

fn (mut c Checker) uaasync_is_primitive_type(typ TypeResponse) !bool {
	is_other, constraint := c.unarrays2_other_constraint(typ)!
	if is_other {
		return c.uaasync_is_primitive_type(constraint)!
	}
	if typ.flags & type_flag_union != 0 {
		for part in c.members_of(typ)! {
			if !c.uaasync_is_primitive_type(part)! {
				return false
			}
		}
		return true
	}
	if typ.flags & type_flag_intersection != 0 {
		for part in c.members_of(typ)! {
			if c.uaasync_is_primitive_type(part)! {
				return true
			}
		}
		return false
	}
	return unarrays2_is_literal_type(typ) || typ.flags & uaasync_primitive_flags != 0
		|| unc_is_template_literal_type(typ) || unc_is_string_mapping_type(typ)
		|| unc_is_unique_symbol_type(typ)
}

fn (mut c Checker) uaasync_is_primitive_iterable_type(typ TypeResponse) !bool {
	is_other, constraint := c.unarrays2_other_constraint(typ)!
	if is_other {
		// An array that constrains a type may be a subtype with an async iterator of its own.
		return c.uaasync_is_primitive_type(constraint)!
			&& c.uaasync_is_primitive_iterable_type(constraint)!
	}
	if typ.flags & type_flag_union != 0 {
		for part in c.members_of(typ)! {
			if !c.uaasync_is_primitive_iterable_type(part)! {
				return false
			}
		}
		return true
	}
	// The base type of a literal of an enum is the enum, not `string`.
	if typ.flags & type_flag_string != 0
		|| (typ.flags & type_flag_string_literal != 0 && typ.flags & u32(32768) == 0)
		|| unc_is_template_literal_type(typ) || unc_is_string_mapping_type(typ) {
		return true
	}
	if !c.is_array(typ)! && !c.is_tuple(typ)! {
		return false
	}
	element := c.number_index_type(typ)!
	return !element.is_null() && c.uaasync_is_primitive_type(element)!
}

// uaasync_is_known_primitive_iterable ports isKnownPrimitiveIterable.
fn (mut c Checker) uaasync_is_known_primitive_iterable(mut ctx UnCtx, type_node int) bool {
	t := ctx.t
	mut node := un_unwrap_ts_expression(t, type_node)
	tree := c.scope_tree(ctx.root)
	// getVariableDeclarationVariable
	mut variable := c.un_find_variable(ctx, node)
	if variable >= 0 && !tree.variables[variable].defs.any(it.kind == .variable) {
		variable = -1
	}
	if value := c.un_static_value_for_control_flow(mut ctx, node) {
		if value.value.kind == .string_ {
			return true
		}
	}
	if typ := c.un_ts_type(ctx, type_node) {
		if (c.uaasync_is_primitive_iterable_type(typ) or { false })
			&& (variable < 0 || (c.uaasync_is_primitive_type(typ) or { false })) {
			return true
		}
	}
	if t.typ(node) == .identifier {
		initializer := c.un_const_initializer(ctx.root, t, node) or { return false }
		// Another reference could change the array or let it out.
		if variable >= 0 {
			for r in tree.variables[variable].references {
				if !tree.references[r].init
					&& c.un_reference_node(t, tree.references[r].identifier) or { -1 } != node {
					return false
				}
			}
		}
		node = un_unwrap_ts_expression(t, initializer)
	}
	if t.typ(node) != .array_expression {
		return false
	}
	for element in upsp_elements(t, node) {
		if element < 0 {
			continue
		}
		if t.typ(element) == .spread_element {
			return false
		}
		result := c.un_static_value_for_control_flow(mut ctx, element) or { return false }
		if result.value.kind !in [.undefined_, .null_, .boolean_, .number_, .string_, .bigint_,
			.symbol_] {
			return false
		}
	}
	return true
}

// uaasync_is_exported is `export {name}`, not of a type.
fn uaasync_is_exported(t &estree.EsTree, identifier int) bool {
	specifier := t.nodes[identifier].parent
	return un_is_type(t, specifier, .export_specifier)
		&& (t.string_of(specifier, .export_kind) or { '' }) != 'type'
		&& (t.string_of(t.nodes[specifier].parent, .export_kind) or { '' }) != 'type'
}

// uaasync_is_observable ports isAccumulatorObservable: another module or a function may see the array
// while the loop is suspended.
fn (mut c Checker) uaasync_is_observable(ctx &UnCtx, declaration int, v int, loop int) bool {
	t := ctx.t
	if un_is_type(t, t.nodes[declaration].parent, .export_named_declaration) {
		return true
	}
	tree := c.scope_tree(ctx.root)
	for r in tree.variables[v].references {
		identifier := c.un_reference_node(t, tree.references[r].identifier) or { continue }
		if uaasync_is_exported(t, identifier) {
			return true
		}
	}
	return c.upofe_references_variable(ctx, v, t.node(loop, .right) or { return true })
		|| c.unc_is_referenced_by_nested_function(ctx.root, t, v, loop)
}

// uaasync_problem ports getLoopProblem: `const array = []; for await (const element of iterable)
// array.push(element);`.
fn (mut c Checker) uaasync_problem(mut ctx UnCtx, declaration int) ?Finding {
	t := ctx.t
	declarator := upsp_empty_array_declarator(t, declaration)
	if declarator < 0 || !c.unc_is_global_name_available(ctx.root, t, 'Array', declaration) {
		return none
	}
	loop := unc_next_statement(t, declaration)
	if !un_is_type(t, loop, .for_of_statement) {
		return none
	}
	expression := upsp_only_expression(t, t.node(loop, .body)?)
	if expression < 0 {
		return none
	}
	left := t.node(loop, .left)?
	right := t.node(loop, .right)?
	binding := unarrays2_for_of_pattern(t, left)
	if !un_is_type(t, binding, .identifier) {
		return none
	}
	id := t.node(declarator, .id)?
	array_name := upsp_name(t, id)
	v := c.unarrays2_declared_variable(ctx.root, t, id)
	if v < 0 || upsp_name(t, binding) == array_name
		|| c.uaasync_is_observable(ctx, declaration, v, loop)
		|| unc_contains_node(t, loop, unc_is_direct_eval_call) || !un_is_method_call(t, expression,
		methods:          ['push']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
		computed:         false
	) || !upsp_is_identifier_named(t, unarrays2_object(t, expression), array_name) {
		return none
	}
	push_argument := upsp_arguments(t, expression)[0]
	mut body := -1
	if !upsp_is_identifier_named(t, push_argument, upsp_name(t, binding)) {
		// getMapperBody
		if t.typ(push_argument) != .await_expression {
			return none
		}
		body = t.node(push_argument, .argument)?
		if c.upofe_references_variable(ctx, v, body) || unc_contains_suspension_point(t, body)
			|| c.unarrays2_writes_const_bindings(ctx.root, t, left) {
			return none
		}
	}
	is_await := t.flag(loop, .await_) or { false }
	if !is_await && (body < 0 || !c.uaasync_is_known_primitive_iterable(mut ctx, right)) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, loop)
		message_id: 'prefer-array-from-async'
	}
	start := t.nodes[declaration].start
	end := t.nodes[loop].end
	if c.unb_would_remove_comments(ctx.tokens, UnbRange{start, end}, [], false) {
		return finding
	}
	mapper := if body >= 0 {
		', ${c.un_text(t, binding)} => ${c.unc_concise_arrow_body_text(t, ctx.tokens, body)}'
	} else {
		''
	}
	kind := t.string_of(declaration, .kind) or { '' }
	fixes := [
		fix_replace_range(start, end, '${kind} ${c.unarrays2_variable_target_text(t, ctx.tokens, declarator)} = await Array.fromAsync(${c.un_parenthesized_text(t, ctx.tokens, right)}${mapper});'),
	]
	return if is_await {
		c.unarrays2_with_fixes(finding, fixes)
	} else {
		c.unarrays2_with_suggestion(finding, 'prefer-array-from-async/suggestion', map[string]string{},
			fixes)
	}
}

fn (mut c Checker) lint_unicorn_prefer_array_from_async(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .variable_declaration {
			continue
		}
		stats.checked++
		findings << c.uaasync_problem(mut ctx, node) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
