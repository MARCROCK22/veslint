module rules

import estree
import tsgo { TypeResponse }

// Helpers of eslint-plugin-unicorn 81.0.2 that the rules about arrays and loops share
// (shared/for-of-collection-loop.js, array-range.js, array-iteration-call.js, negative-index.js and
// substring.js), besides those of unicorn_utils*.v. A node is an index of the ESTree, -1 for none.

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

// unarrays2_is_reference ports isReference (utils/comparison.js): a name, a member, `this` or `super`,
// maybe in TypeScript wrappers.
fn unarrays2_is_reference(t &estree.EsTree, node int) bool {
	return node >= 0
		&& t.typ(un_unwrap_ts_expression(t, node)) in [.identifier, .member_expression, .super,
			.this_expression]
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

// unarrays2_substring_index ports getSubstringSingleCharacterIndex (shared/substring.js): the index of
// the only character of `string.substring(index, index + 1)`, -1 for none.
fn (mut c Checker) unarrays2_substring_index(t &estree.EsTree, node int) int {
	if !un_is_method_call(t, node, methods: ['substring'], arguments_length: 2) {
		return -1
	}
	arguments := upsp_arguments(t, node)
	first := arguments[0]
	second := arguments[1]
	if upssl_is_non_negative_integer(t, first) && upssl_is_non_negative_integer(t, second) {
		start := t.get(first, .value) as f64
		end := t.get(second, .value) as f64
		if start - end == 1 || end - start == 1 {
			return if start < end { first } else { second }
		}
	}
	if c.upssl_index_from_plus_one(t, second, first) {
		return first
	}
	if c.upssl_index_from_plus_one(t, first, second) {
		return second
	}
	// getIndexFromMinusOne
	if t.typ(first) == .binary_expression && (t.string_of(first, .operator) or { '' }) == '-'
		&& upssl_is_literal_one(t, t.node(first, .right) or { return -1 })
		&& c.un_is_same_reference(t, t.node(first, .left) or { return -1 }, second) {
		return first
	}
	return -1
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
	mut visited := map[int]bool{}
	return !c.unuita_is_iterator_expression(mut ctx, object, mut visited)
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
