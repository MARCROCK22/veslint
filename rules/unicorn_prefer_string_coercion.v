module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-string-coercion` rule of eslint-plugin-unicorn 81.0.2, with its fix.

const untxco_messages = {
	'prefer-string-coercion': 'Prefer `String()` over `.toString()` for decimal string conversion.'
}

const untxco_numeric_builtins = ['BigInt', 'Date', 'Math', 'Number']

// untxco_target_node is the isTargetNode of the checker: a literal, an arithmetic operation, `NaN`,
// `Infinity`, or a member of a numeric builtin that is a number or a BigInt.
fn untxco_target_node(mut c Checker, t &estree.EsTree, node int, o &UnbTypeOptions, mut ctx UnbTypeContext, mut visited map[int]bool) bool {
	if unc_is_numeric_literal(t, node) || unb_is_bigint_literal(t, node) {
		return true
	}
	operator := unb_arithmetic_or_bitwise_operator(t, node)
	if operator != '' {
		return operator != '+'
			|| (c.unb_get_type(t, t.node(node, .left) or { -1 }, *o, mut ctx, mut visited) == .target
				&& c.unb_get_type(t, t.node(node, .right) or { -1 }, *o, mut ctx, mut visited) == .target)
	}
	typ := t.typ(node)
	if typ == .update_expression
		|| (typ == .unary_expression && (t.string_of(node, .operator) or { '' }) in [
			'+',
			'-',
			'~',
		]) {
		return true
	}
	if typ == .identifier {
		return (t.string_of(node, .name) or { '' }) in ['NaN', 'Infinity']
			&& c.unb_is_global_identifier(ctx.root, t, node)
	}
	member := if typ == .call_expression { t.node(node, .callee) or { return false } } else { node }
	if t.typ(member) != .member_expression {
		return false
	}
	object := t.node(member, .object) or { return false }
	return t.typ(object) == .identifier
		&& (t.string_of(object, .name) or { '' }) in untxco_numeric_builtins
		&& (c.unb_is_number(t, node, mut ctx)
			|| c.unb_is_bigint(t, node, unb_bigint_options(), mut ctx))
}

// untxco_target_annotation is the isTargetTypeAnnotation: `number`, `bigint` or a literal type of one.
fn untxco_target_annotation(t &estree.EsTree, node int) bool {
	if node < 0 {
		return false
	}
	if t.typ(node) in [.ts_number_keyword, .ts_big_int_keyword] {
		return true
	}
	if t.typ(node) != .ts_literal_type {
		return false
	}
	value := un_primitive_literal_value(t, t.node(node, .literal) or { return false }) or {
		return false
	}
	return value.kind in [.number_, .bigint_]
}

// untxco_target_type is the isTargetType: a type assignable to `number` or to `bigint`.
fn untxco_target_type(mut c Checker, typ TypeResponse) !bool {
	return typ.intrinsic_name != 'never'
		&& (c.assignable(typ.id, c.intrinsic('getNumberType')!.id)!
			|| c.assignable(typ.id, c.intrinsic('getBigIntType')!.id)!)
}

// untxco_options are the options of isNumeric: only the types of the program or, without one, the
// syntax (nothing is evaluated: that can erase the assertions of the receiver).
fn untxco_options(has_types bool) UnbTypeOptions {
	return UnbTypeOptions{
		family:                             .builtin
		check_class_heritage:               false
		target_type_names:                  if has_types {
			[]string{}
		} else {
			['number', 'bigint']
		}
		target_call_names:                  ['BigInt', 'Number', 'parseFloat', 'parseInt']
		require_stable_jsdoc_bindings:      true
		use_type_information_only:          has_types
		require_supported_type_annotations: !has_types
		treat_mixed_union_as_non_target:    !has_types
		no_static_type:                     true
		target_node_hook:                   untxco_target_node
		target_annotation_hook:             untxco_target_annotation
		target_type_hook:                   untxco_target_type
	}
}

// untxco_has_embedded_jsdoc_type ports hasEmbeddedJSDocumentType.
fn untxco_has_embedded_jsdoc_type(mut c Checker, root C.vt_node, t &estree.EsTree, node int) bool {
	tokens := c.un_tokens(t)
	return c.unb_has_jsdoc_expression_comment(t, tokens, node)
		|| (t.typ(node) == .property && c.unb_has_leading_jsdoc_type(tokens, t.nodes[node].start))
}

// untxco_is_to_string: the property of the callee is `toString`.
fn untxco_is_to_string(t &estree.EsTree, callee int) bool {
	property := t.node(callee, .property) or { return false }
	if t.flag(callee, .computed) or { false } {
		return (un_static_string_value(t, property) or { '' }) == 'toString'
	}
	return upsp_is_identifier_named(t, property, 'toString')
}

fn (mut c Checker) lint_unicorn_prefer_string_coercion(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	has_types := c.scope_setup.type_information
	options := untxco_options(has_types)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if unb_has_type_arguments(t, node) || !un_is_method_call(t, node, arguments_length: 0) {
			continue
		}
		callee := t.node(node, .callee) or { continue }
		value := t.node(callee, .object) or { continue }
		if !untxco_is_to_string(t, callee) || unb_has_optional_chain_element(t, node)
			|| !c.unb_is_target(t, value, options, mut ctx) {
			continue
		}
		if !has_types
			&& c.unb_has_jsdoc_type_reference_of(root, t, callee, untxco_has_embedded_jsdoc_type) {
			continue
		}
		if type_ := c.unb_type_of(t, node, abs_path, mut stats) {
			if type_.id != c.intrinsic('getStringType')!.id {
				continue
			}
		}
		tree := c.scope_tree(root)
		variable := tree.find_variable(c.unb_scope_of(root, t, node), 'String', -1)
		mut can_fix := variable < 0 || tree.variables[variable].defs.len == 0
		// The parentheses that carry a leading JSDoc cast stay.
		if can_fix && c.unb_has_leading_jsdoc_comment(tokens, t.nodes[node].start) {
			if first := un_first_token(t, tokens, node, 0) {
				can_fix = !c.token_is(first, '(')
			}
		}
		can_fix = can_fix && !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, tokens, value),
		], false)
		mut has_fix := false
		mut fix := Fix{}
		if can_fix {
			mut fixes := [
				fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'String(${c.unb_call_argument_text(t, tokens, value)})'),
			]
			fixes << c.unb_fix_space_around_keyword(t, tokens, node)
			has_fix, fix = c.merge_fixes(fixes)!
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-string-coercion'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
