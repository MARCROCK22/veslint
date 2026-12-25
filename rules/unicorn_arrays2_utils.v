module rules

import estree
import tsgo { TypeResponse }

// Helpers of eslint-plugin-unicorn 81.0.2 that the rules about arrays and loops share
// (shared/for-of-collection-loop.js, array-range.js, iterator-helpers.js, array-iteration-call.js and
// negative-index.js), besides those of unicorn_utils*.v. A node is an index of the ESTree, -1 for
// none.

// unarrays2_object and unarrays2_property are `call.callee.object` and `call.callee.property`.
fn unarrays2_object(t &estree.EsTree, call int) int {
	return t.node(t.node(call, .callee) or { return -1 }, .object) or { -1 }
}

fn unarrays2_property(t &estree.EsTree, call int) int {
	return t.node(t.node(call, .callee) or { return -1 }, .property) or { -1 }
}

// unarrays2_replace is fixer.replaceText(node, text).
fn unarrays2_replace(t &estree.EsTree, node int, text string) Fix {
	return fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
}

// unarrays2_with_fixes is the finding with the fixes of a generator joined, or without them when
// there are none.
fn (c &Checker) unarrays2_with_fixes(finding Finding, fixes []Fix) Finding {
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return if has_fix {
		Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	} else {
		finding
	}
}

// unarrays2_with_suggestion is the finding with one suggestion, or without it when it has no fixes.
fn (c &Checker) unarrays2_with_suggestion(finding Finding, message_id string, data map[string]string, fixes []Fix) Finding {
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	return if has_fix {
		Finding{
			...finding
			suggestions: [Suggestion{
				message_id: message_id
				data:       data
				fix:        fix
			}]
		}
	} else {
		finding
	}
}

// ---- shared/for-of-collection-loop.js

// unarrays2_for_of_pattern ports getForOfDeclarationPattern: the pattern of the left side of a
// `for…of` that declares a single `const` or `let`, -1 for none.
fn unarrays2_for_of_pattern(t &estree.EsTree, left int) int {
	if !un_is_type(t, left, .variable_declaration)
		|| (t.string_of(left, .kind) or { '' }) !in ['const', 'let'] {
		return -1
	}
	declarations := t.list(left, .declarations) or { return -1 }
	return if declarations.len == 1 { t.node(declarations[0], .id) or { -1 } } else { -1 }
}

// unarrays2_pattern_variables is getDeclaredVariables of a declaration with that pattern: the
// variables of the names it binds.
fn (mut c Checker) unarrays2_pattern_variables(root C.vt_node, t &estree.EsTree, pattern int) []int {
	mut out := []int{}
	c.unarrays2_collect_pattern_variables(root, t, pattern, mut out)
	return out
}

fn (mut c Checker) unarrays2_collect_pattern_variables(root C.vt_node, t &estree.EsTree, node int, mut out []int) {
	if node < 0 {
		return
	}
	match t.typ(node) {
		.identifier {
			v := c.unarrays2_declared_variable(root, t, node)
			if v >= 0 && v !in out {
				out << v
			}
		}
		.assignment_pattern {
			c.unarrays2_collect_pattern_variables(root, t, t.node(node, .left) or { -1 }, mut out)
		}
		.rest_element {
			c.unarrays2_collect_pattern_variables(root, t, t.node(node, .argument) or { -1 }, mut
				out)
		}
		.array_pattern {
			for element in t.list(node, .elements) or { []int{} } {
				c.unarrays2_collect_pattern_variables(root, t, element, mut out)
			}
		}
		.object_pattern {
			for property in t.list(node, .properties) or { []int{} } {
				value := if t.typ(property) == .property {
					t.node(property, .value) or { -1 }
				} else {
					property
				}
				c.unarrays2_collect_pattern_variables(root, t, value, mut out)
			}
		}
		else {}
	}
}

// unarrays2_declared_variable is the variable a name declares, -1 for none.
fn (mut c Checker) unarrays2_declared_variable(root C.vt_node, t &estree.EsTree, name int) int {
	if name < 0 {
		return -1
	}
	return c.scope_tree(root).declared_variable(t.ts_node(name) or { return -1 })
}

// unarrays2_writes_const_bindings ports hasWritesToConstForOfBindings: a `const` of the left side of
// the `for…of` is written again.
fn (mut c Checker) unarrays2_writes_const_bindings(root C.vt_node, t &estree.EsTree, left int) bool {
	if (t.string_of(left, .kind) or { '' }) != 'const' {
		return false
	}
	tree := c.scope_tree(root)
	for declarator in t.list(left, .declarations) or { []int{} } {
		if c.unarrays2_pattern_variables(root, t, t.node(declarator, .id) or { -1 }).any(unb_has_write_after_initialization(tree,
			it)) {
			return true
		}
	}
	return false
}

// unarrays2_variable_target_text ports getVariableTargetText: the name of a declarator with its type
// annotation (`result: string[]`).
fn (c &Checker) unarrays2_variable_target_text(t &estree.EsTree, tokens &SourceTokens, declarator int) string {
	id := t.node(declarator, .id) or { return '' }
	init := t.node(declarator, .init) or { return '' }
	mut token := tokens.before(t.nodes[init].start, false) or { return '' }
	for !c.token_is(token, '=') {
		token = tokens.before(token.start, false) or { return '' }
	}
	runes := c.src[t.nodes[id].start..token.start].runes()
	mut end := runes.len
	for end > 0 && is_js_space(runes[end - 1]) {
		end--
	}
	return runes[..end].string()
}

// ---- shared/array-range.js

// unarrays2_array_range_length ports getArrayRangeLength: the length of `Array(length).keys()`, -1
// for anything else.
fn (mut c Checker) unarrays2_array_range_length(mut ctx UnCtx, node int) int {
	if node < 0 || !c.upsp_has_array_range_length(mut ctx, node) {
		return -1
	}
	t := ctx.t
	receiver := un_unwrap_ts_expression(t, unarrays2_object(t, un_unwrap_ts_expression(t, node)))
	return upsp_arguments(t, receiver)[0]
}

// ---- shared/negative-index.js

// unarrays2_remove_length_node ports removeLengthNode: the `.length` access with its parentheses and
// the white space after it; none when a comment would go too.
fn (c &Checker) unarrays2_remove_length_node(t &estree.EsTree, tokens &SourceTokens, node int) ?Fix {
	start, end := c.un_parenthesized_range(t, tokens, node)
	if un_has_comment_in_range(tokens, start, end) {
		return none
	}
	return fix_remove_range(start, c.un_remove_spaces_after(end).end)
}

// ---- shared/iterator-helpers.js

const unarrays2_iterator_type_names = ['ArrayIterator', 'Generator', 'IterableIterator', 'Iterator',
	'IteratorObject', 'MapIterator', 'RegExpStringIterator', 'SetIterator', 'StringIterator']

// unarrays2_is_global_iterator_reference ports isGlobalIteratorReference: `Iterator` or
// `globalThis.Iterator`.
fn (mut c Checker) unarrays2_is_global_iterator_reference(ctx &UnCtx, from int) bool {
	t := ctx.t
	node := unuita_unwrap(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) == .identifier {
		return upsp_is_identifier_named(t, node, 'Iterator')
			&& c.es_is_global_reference(ctx.root, t.ts_node(node) or { return false })
	}
	if !un_is_member(t, node, properties: ['Iterator'], optional: false) {
		return false
	}
	object := unuita_unwrap(t, t.node(node, .object) or { return false })
	return upsp_is_identifier_named(t, object, 'globalThis')
		&& c.es_is_global_reference(ctx.root, t.ts_node(object) or { return false })
}

// unarrays2_is_iterator_method_call ports isIteratorMethodCall.
fn unarrays2_is_iterator_method_call(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:          ['entries', 'keys', 'values']
		arguments_length: 0
		computed:         false
	) || un_is_method_call(t, node,
		methods:           ['matchAll']
		maximum_arguments: 1
		computed:          false
	)
}

// unarrays2_is_lazy_iterator_helper_call ports isLazyIteratorHelperCall: `iterator.map(…)` and the
// like.
fn (mut c Checker) unarrays2_is_lazy_iterator_helper_call(mut ctx UnCtx, node int, mut visited map[int]bool) bool {
	t := ctx.t
	return un_is_method_call(t, node,
		methods:           ['drop', 'filter', 'flatMap', 'map', 'take']
		minimum_arguments: 1
		computed:          false
	) && c.unarrays2_is_iterator_expression(mut ctx, unarrays2_object(t, node), mut visited)
}

// unarrays2_immutable_value ports getImmutableValue: the initializer of a plain `const` without an
// annotation, or a function declaration never written; -1 for none.
fn (mut c Checker) unarrays2_immutable_value(ctx &UnCtx, node int) int {
	t := ctx.t
	if !un_is_type(t, node, .identifier) {
		return -1
	}
	v := c.un_find_variable(ctx, node)
	def := c.un_only_definition(ctx, v) or { return -1 }
	if unb_has_write_after_initialization(c.scope_tree(ctx.root), v) {
		return -1
	}
	if def.kind == .function_name {
		function := c.un_es_of(ctx, def.node)
		return if un_is_type(t, function, .function_declaration) { function } else { -1 }
	}
	if def.kind != .variable || def.parent_kind != 'const' || !unb_is_simple_declarator(def) {
		return -1
	}
	name := c.un_es_of(ctx, def.name)
	if name < 0 || t.node(name, .type_annotation) != none {
		return -1
	}
	return c.un_es_of(ctx, def.init)
}

// unarrays2_is_generator_function ports isSynchronousGeneratorFunction.
fn (mut c Checker) unarrays2_is_generator_function(ctx &UnCtx, from int, mut visited map[int]bool) bool {
	t := ctx.t
	mut node := from
	for node >= 0 {
		node = unuita_unwrap(t, node)
		if visited[node] {
			return false
		}
		visited[node] = true
		if unc_is_non_arrow_function(t, node) {
			return (t.flag(node, .generator) or { false }) && !(t.flag(node, .async) or { false })
		}
		node = c.unarrays2_immutable_value(ctx, node)
	}
	return false
}

// unarrays2_is_iterator_type ports isKnownIteratorTypeExpression: the type of the node is one of the
// iterators of the default libraries (a name the file declares is not).
fn (mut c Checker) unarrays2_is_iterator_type(mut ctx UnCtx, node int) bool {
	if c.un_is_array(mut ctx, node) {
		return false
	}
	tree := c.scope_tree(ctx.root)
	mut type_names := unarrays2_iterator_type_names.clone()
	mut scope := c.un_scope_of(ctx, node)
	for scope >= 0 {
		type_names = type_names.filter(!unarrays2_scope_declares(tree, scope, it))
		scope = tree.scopes[scope].upper
	}
	return c.unb_is_target(ctx.t, node, UnbTypeOptions{
		family:                            .builtin
		allow_nullish_in_mixed_union:      true
		prefer_type_reference_definitions: true
		target_type_names:                 type_names
	}, mut ctx.types)
}

fn unarrays2_scope_declares(tree &ScopeTree, scope int, name string) bool {
	v := tree.set_get(scope, name) or { return false }
	return tree.variables[v].defs.len > 0
}

// unarrays2_is_iterator ports isIteratorExpression(expression, context).
fn (mut c Checker) unarrays2_is_iterator(mut ctx UnCtx, expression int) bool {
	mut visited := map[int]bool{}
	return c.unarrays2_is_iterator_expression(mut ctx, expression, mut visited)
}

// unarrays2_is_iterator_expression ports isIteratorExpression: the expression gives an iterator, by
// its syntax, by the plain constants it goes through or by its type.
fn (mut c Checker) unarrays2_is_iterator_expression(mut ctx UnCtx, expression int, mut visited map[int]bool) bool {
	t := ctx.t
	node := unuita_unwrap(t, expression)
	if node < 0 || visited[node] {
		return false
	}
	visited[node] = true
	immutable := c.unarrays2_immutable_value(ctx, node)
	return (un_is_method_call(t, node, methods: ['concat', 'from', 'zip', 'zipKeyed'], computed: false)
		&& c.unarrays2_is_global_iterator_reference(ctx, unarrays2_object(t, node)))
		|| unarrays2_is_iterator_method_call(t, node)
		|| c.unarrays2_is_lazy_iterator_helper_call(mut ctx, node, mut visited)
		|| (immutable >= 0 && c.unarrays2_is_iterator_expression(mut ctx, immutable, mut visited))
		|| (t.typ(node) == .call_expression && !(t.flag(node, .optional) or { false })
		&& c.unarrays2_is_generator_function(ctx, t.node(node, .callee) or { -1 }, mut visited))
		|| c.unarrays2_is_iterator_type(mut ctx, expression)
}

// ---- shared/array-iteration-call.js

// unarrays2_is_array_iteration_call ports isArrayIterationCall: a `.map()` or `.filter()` that can
// allocate an array before a loop runs.
fn (mut c Checker) unarrays2_is_array_iteration_call(mut ctx UnCtx, node int) bool {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:           ['filter', 'map']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
		computed:          false
	) {
		return false
	}
	object := unarrays2_object(t, node)
	return !c.unarrays2_is_iterator(mut ctx, object)
		&& !c.un_is_known_non_indexed_collection(mut ctx, object)
}

// ---- types

// unarrays2_is_literal_type ports `type.isLiteral()`: a literal of a string, a number or a BigInt.
fn unarrays2_is_literal_type(typ TypeResponse) bool {
	return typ.flags & type_flag_literal_value != 0
}

// unarrays2_other_constraint is checker.getBaseConstraintOfType(type), with whether it is a type other
// than the type itself.
fn (mut c Checker) unarrays2_other_constraint(typ TypeResponse) !(bool, TypeResponse) {
	constraint := c.base_constraint(typ)!
	return !constraint.is_null() && constraint.id != typ.id, constraint
}
