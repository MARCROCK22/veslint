module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/no-array-splice` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its suggestion.

const unaspl_messages = {
	'error':      'Use `Array#toSpliced()` instead of `Array#splice()`.'
	'suggestion': 'Assign the `.toSpliced()` result back to the array.'
}

const unaspl_local_mutation_methods = ['copyWithin', 'fill', 'pop', 'push', 'reverse', 'shift',
	'sort', 'splice', 'unshift']

// The methods that always return a new array: a variable initialized with one of them owns it.
const unaspl_new_array_methods = ['filter', 'flat', 'flatMap', 'map', 'toReversed', 'toSorted',
	'toSpliced', 'with']

fn (mut c Checker) lint_unicorn_no_array_splice(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if !unc_is_value_not_usable(t, node) || !un_is_method_call(t, node,
			methods:         ['splice']
			optional_call:   false
			optional_member: false
			computed:        false
		) {
			continue
		}
		object := unarrays1_object(t, node)
		receiver := un_unwrap_ts_expression(t, object)
		if !un_is_type(t, receiver, .identifier)
			|| c.unarrays1_splice_replacement(t, node) != none
			|| c.un_should_skip_known_non_array_receiver(mut ctx, object) {
			continue
		}
		v := c.un_find_variable(ctx, receiver)
		if v < 0 || !c.unaspl_is_fresh_local_array(ctx, v)
			|| c.unaspl_should_skip_receiver(ctx, object, v)
			|| c.unaspl_has_unsafe_reference(mut ctx, v, receiver) {
			continue
		}
		property := unarrays1_property(t, node)
		_, fix := c.merge_fixes([
			fix_insert_at(t.nodes[node].start, '${c.un_text(t, receiver)} = '),
			fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'toSpliced'),
		])!
		findings << Finding{
			stmt:        c.es_tree_position(t, property)
			message_id:  'error'
			suggestions: [
				Suggestion{
					message_id: 'suggestion'
					fix:        fix
				},
			]
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unaspl_is_fresh_local_array ports isFreshLocalArrayInit: a `let` or `var` of its own scope,
// initialized with an array that nothing else refers to.
fn (mut c Checker) unaspl_is_fresh_local_array(ctx &UnCtx, v int) bool {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	// A redeclared `var` may be initialized again with an array that is not fresh.
	if tree.variables[v].defs.len != 1 || tree.scopes[tree.variables[v].scope].kind == .global {
		return false
	}
	def := tree.variables[v].defs[0]
	if def.kind != .variable || def.parent_kind !in ['let', 'var'] {
		return false
	}
	declarator := c.unarrays1_declarator(ctx, def)
	// The references outside of the scope to an exported binding see the mutation.
	if declarator < 0 || !un_is_type(t, t.node(declarator, .id) or { -1 }, .identifier)
		|| un_is_type(t, t.nodes[t.nodes[declarator].parent].parent, .export_named_declaration) {
		return false
	}
	init := un_unwrap_ts_expression(t, t.node(declarator, .init) or { return false })
	return t.typ(init) == .array_expression
		|| un_is_call_or_new(t, init, names: ['Array'], optional: false)
		|| un_is_method_call(t, init,
			objects:         ['Array']
			methods:         ['from', 'of']
			optional_call:   false
			optional_member: false
		) || un_is_method_call(t, init,
		methods:         unaspl_new_array_methods
		optional_call:   false
		optional_member: false
	)
}

// unaspl_is_plain_array_annotation ports isPlainArrayTypeAnnotation.
fn unaspl_is_plain_array_annotation(t &estree.EsTree, from int) bool {
	mut node := from
	for node >= 0 && t.typ(node) == .ts_type_annotation {
		node = t.node(node, .type_annotation) or { -1 }
	}
	if node < 0 {
		return false
	}
	return t.typ(node) == .ts_array_type || (t.typ(node) == .ts_type_reference
		&& unarrays1_name(t, t.node(node, .type_name) or { -1 }) == 'Array')
}

// unaspl_has_type_parameter_or_tuple ports hasTypeParameterOrTuple.
fn (mut c Checker) unaspl_has_type_parameter_or_tuple(typ TypeResponse) bool {
	if unc_is_type_parameter_type(typ) || typ.is_tuple_type {
		return true
	}
	if typ.flags & (type_flag_union | type_flag_intersection) == 0 {
		return false
	}
	for member in c.members_of(typ) or { return false } {
		if c.unaspl_has_type_parameter_or_tuple(member) {
			return true
		}
	}
	return false
}

// unaspl_should_skip_receiver ports shouldSkipReceiver: an annotation that is not a plain array (a
// tuple, a readonly array, an alias…) may not take the array of `toSpliced()`.
fn (mut c Checker) unaspl_should_skip_receiver(ctx &UnCtx, object int, v int) bool {
	if def := c.upsp_first_definition(ctx, v) {
		name := c.un_es_of(ctx, def.name)
		if name >= 0 {
			if annotation := ctx.t.node(name, .type_annotation) {
				if !unaspl_is_plain_array_annotation(ctx.t, annotation) {
					return true
				}
			}
		}
	}
	return c.unaspl_has_type_parameter_or_tuple(c.un_ts_type(ctx, object) or { return false })
}

// unaspl_is_index is /^(?:0|[1-9]\d*)$/.test(text).
fn unaspl_is_index(text string) bool {
	return text != '' && text.bytes().all(it.is_digit()) && (text == '0' || text[0] != `0`)
}

// unaspl_member_key is the key of a member when it is a string, a number or a BigInt, as a string.
fn (mut c Checker) unaspl_member_key(mut ctx UnCtx, member int) ?string {
	property := ctx.t.node(member, .property)?
	if !unarrays1_flag(ctx.t, member, .computed) {
		return ctx.t.string_of(property, .name)
	}
	result := c.un_static_value_for_control_flow(mut ctx, property)?
	if !result.found || result.value.kind !in [.string_, .number_, .bigint_] {
		return none
	}
	return js_any_string_value(result.value)
}

// unaspl_is_local_member_use ports isLocalArrayMemberUse.
fn (mut c Checker) unaspl_is_local_member_use(mut ctx UnCtx, member int) bool {
	t := ctx.t
	key := c.unaspl_member_key(mut ctx, member) or { return false }
	expression := un_outermost_chain_and_ts_expression(t, member)
	parent := t.nodes[expression].parent
	if un_is_type(t, parent, .call_expression) && t.node(parent, .callee) or { -1 } == expression {
		// A callback or an argument can splice the array while the call holds its receiver.
		arguments := unarrays1_arguments(t, parent)
		return key in unaspl_local_mutation_methods && (key != 'sort' || arguments.len == 0)
			&& arguments.all(!unb_has_possible_side_effect(t, it))
			&& unc_is_value_not_usable(t, un_outermost_chain_and_ts_expression(t, parent))
	}
	// The copy keeps the elements and the length: only the reads of these are allowed.
	return (key == 'length' || unaspl_is_index(key)) && !un_is_left_hand_side(t, expression)
		&& !unc_is_reference_context(t, expression)
}

// unaspl_has_unsafe_reference ports hasUnsafeArrayReference.
fn (mut c Checker) unaspl_has_unsafe_reference(mut ctx UnCtx, v int, receiver int) bool {
	t := ctx.t
	tree := c.scope_tree(ctx.root)
	for r in tree.variables[v].references {
		reference := tree.references[r]
		if reference.init {
			continue
		}
		identifier := c.un_reference_node(t, reference.identifier) or { return true }
		if identifier == receiver {
			continue
		}
		// After a later write the variable no longer has the fresh array.
		if reference.write {
			return true
		}
		parent := t.nodes[identifier].parent
		if (un_is_type(t, parent, .member_expression)
			&& t.node(parent, .object) or { -1 } == identifier
			&& c.unaspl_is_local_member_use(mut ctx, parent))
			|| (un_is_type(t, parent, .spread_element)
				&& t.node(parent, .argument) or { -1 } == identifier) {
			continue
		}
		return true
	}
	return false
}
