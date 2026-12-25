module rules

import estree
import time
import x.json2

// Port of the `unicorn/prefer-array-find` rule of eslint-plugin-unicorn 81.0.2, with its option
// (`checkFromLast`), its fixes and its suggestions. It reads types through the type checkers of
// utils/type-helpers.js (isKnownNonIndexedCollection).

const uafind_messages = {
	'error-variable':                  'Prefer `.find(…)` over `.filter(…)`.'
	'error-zero-index':                'Prefer `.find(…)` over `.filter(…)[0]`.'
	'error-at-zero':                   'Prefer `.find(…)` over `.filter(…).at(0)`.'
	'error-shift':                     'Prefer `.find(…)` over `.filter(…).shift()`.'
	'error-pop':                       'Prefer `.findLast(…)` over `.filter(…).pop()`.'
	'error-at-minus-one':              'Prefer `.findLast(…)` over `.filter(…).at(-1)`.'
	'error-slice-minus-one':           'Prefer `.findLast(…)` over `.filter(…).slice(-1)`.'
	'error-destructuring-declaration': 'Prefer `.find(…)` over destructuring `.filter(…)`.'
	'error-destructuring-assignment':  'Prefer `.find(…)` over destructuring `.filter(…)`.'
	'prefer-array-find/suggestion':    'Use `.{{method}}(…)`.'
}

// uafind_options reads the option of the rule: whether the patterns that `.findLast(…)` replaces
// are checked too.
fn uafind_options(options []json2.Any) !bool {
	return option_object(unicorn_prefer_array_find, options, ['checkFromLast'])!.bool_value('checkFromLast')!
}

// uafind_is_literal is a literal written with that text.
fn uafind_is_literal(t &estree.EsTree, node int, raw string) bool {
	return un_is_type(t, node, .literal) && un_raw(t, node) == raw
}

fn uafind_is_negative_one(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .unary_expression) && (t.string_of(node, .operator) or { '' }) == '-'
		&& uafind_is_literal(t, t.node(node, .argument) or { -1 }, '1')
}

// uafind_problem ports getProblem: only a callback without side effects is fixed, for `.find()` may
// call it fewer times; any other gets a suggestion.
fn (c &Checker) uafind_problem(t &estree.EsTree, filter_call int, message_id string, method string, fixes []Fix) Finding {
	finding := Finding{
		stmt:       c.es_tree_position(t, unarrays2_property(t, filter_call))
		message_id: message_id
	}
	if fixes.len == 0 {
		return finding
	}
	if unb_is_side_effect_free_function(t, upsp_arguments(t, filter_call)[0]) {
		return c.unarrays2_with_fixes(finding, fixes)
	}
	return c.unarrays2_with_suggestion(finding, 'prefer-array-find/suggestion', {
		'method': method
	}, fixes)
}

// uafind_is_filter_call ports isArrayFilterCall: `array.filter(…)` whose receiver may be an array.
fn (mut c Checker) uafind_is_filter_call(mut ctx UnCtx, node int, any_member bool) bool {
	t := ctx.t
	return un_is_method_call(t, node,
		methods:           ['filter']
		minimum_arguments: 1
		maximum_arguments: 2
		optional_call:     false
	) && (any_member || !(t.flag(t.node(node, .callee) or { return false }, .optional) or { false }))
		&& !c.un_is_known_non_indexed_collection(mut ctx, unarrays2_object(t, node))
}

// uafind_is_slice_last_call ports isArrayFilterSliceLastCall: `array.filter(…).slice(-1)`.
fn (mut c Checker) uafind_is_slice_last_call(mut ctx UnCtx, node int) bool {
	t := ctx.t
	return un_is_method_call(t, node,
		methods:          ['slice']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) && uafind_is_negative_one(t, upsp_arguments(t, node)[0])
		&& c.uafind_is_filter_call(mut ctx, unarrays2_object(t, node), true)
}

// uafind_destructuring ports getDestructuringLeftAndRight: the pattern and the value of a
// declarator, or of an assignment whose own value is not used.
fn uafind_destructuring(t &estree.EsTree, node int) (int, int) {
	if node < 0 {
		return -1, -1
	}
	if t.typ(node) == .variable_declarator {
		return t.node(node, .id) or { -1 }, t.node(node, .init) or { -1 }
	}
	if t.typ(node) == .assignment_expression {
		parent := t.nodes[node].parent
		if unc_is_value_not_usable(t, node)
			|| (un_is_type(t, parent, .for_statement) && (t.node(parent, .test) or { -1 }) != node) {
			return t.node(node, .left) or { -1 }, t.node(node, .right) or { -1 }
		}
	}
	return -1, -1
}

// uafind_first_element is the only element of a pattern `[element]` that is not a rest element, -1
// for none.
fn uafind_first_element(t &estree.EsTree, pattern int) int {
	if !un_is_type(t, pattern, .array_pattern) {
		return -1
	}
	elements := upsp_elements(t, pattern)
	return if elements.len == 1 && elements[0] >= 0 && t.typ(elements[0]) != .rest_element {
		elements[0]
	} else {
		-1
	}
}

// uafind_is_destructuring_first_element ports isDestructuringFirstElement: `[element] = node`.
fn uafind_is_destructuring_first_element(t &estree.EsTree, node int) bool {
	left, right := uafind_destructuring(t, t.nodes[node].parent)
	return left >= 0 && right == node && uafind_first_element(t, left) >= 0
}

fn uafind_has_default_value(t &estree.EsTree, node int) bool {
	left, _ := uafind_destructuring(t, node)
	return un_is_type(t, uafind_first_element(t, left), .assignment_pattern)
}

// uafind_is_accessing_zero_index ports isAccessingZeroIndex: the node is only read as `node[0]`.
fn uafind_is_accessing_zero_index(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	return un_is_type(t, parent, .member_expression) && (t.flag(parent, .computed) or { false })
		&& (t.node(parent, .object) or { -1 }) == node
		&& uafind_is_literal(t, t.node(parent, .property) or { -1 }, '0')
		&& !un_is_left_hand_side(t, parent)
		&& !unc_is_reference_context(t, un_outermost_chain_and_ts_expression(t, parent))
}

// uafind_comment_after ports hasCommentAfterFilterCall: a comment is in what the fix removes.
fn (c &Checker) uafind_comment_after(t &estree.EsTree, tokens &SourceTokens, filter_call int, node int) bool {
	_, end := c.un_parenthesized_range(t, tokens, filter_call)
	return un_has_comment_in_range(tokens, end, t.nodes[node].end)
}

// uafind_fix_destructuring ports fixDestructuring; none where it aborts.
fn (c &Checker) uafind_fix_destructuring(t &estree.EsTree, tokens &SourceTokens, node int) ?[]Fix {
	left, _ := uafind_destructuring(t, node)
	element := uafind_first_element(t, left)
	if un_has_comment_in_range(tokens, t.nodes[left].start, t.nodes[left].end)
		|| t.node(left, .type_annotation) != none {
		return none
	}
	mut fixes := [unarrays2_replace(t, left, c.un_text(t, element))]
	if t.typ(node) == .variable_declarator && t.typ(element) == .identifier {
		fixes << c.unb_fix_space_around_keyword(t, tokens, left)
	}
	// An object pattern at the start of a statement needs parentheses.
	if t.typ(node) == .assignment_expression && !c.un_is_parenthesized(t, tokens, node)
		&& t.typ(element) in [.object_expression, .object_pattern] {
		fixes << fix_insert_at(t.nodes[node].start, '(')
		fixes << fix_insert_at(t.nodes[node].end, ')')
	}
	return fixes
}

// uafind_destructuring_problem is the problem of `[element] = array.filter(…)`.
fn (c &Checker) uafind_destructuring_problem(t &estree.EsTree, tokens &SourceTokens, node int, filter_call int, message_id string) Finding {
	mut fixes := []Fix{}
	if !uafind_has_default_value(t, node) {
		if more := c.uafind_fix_destructuring(t, tokens, node) {
			fixes << unarrays2_replace(t, unarrays2_property(t, filter_call), 'find')
			fixes << more
		}
	}
	return c.uafind_problem(t, filter_call, message_id, 'find', fixes)
}

// uafind_variable_problem is the problem of `const foo = array.filter(…); foo[0]; [bar] = foo;`:
// every use of the variable reads its first element.
fn (mut c Checker) uafind_variable_problem(mut ctx UnCtx, node int, id int, filter_call int) ?Finding {
	t := ctx.t
	v := c.un_find_variable(ctx, id)
	if v < 0 {
		return none
	}
	identifiers := c.unc_variable_identifiers(ctx.root, t, v).filter(it != id)
	if identifiers.len == 0 {
		return none
	}
	mut zero_index := []int{}
	mut destructuring := []int{}
	for identifier in identifiers {
		if uafind_is_accessing_zero_index(t, identifier) {
			zero_index << t.nodes[identifier].parent
		} else if uafind_is_destructuring_first_element(t, identifier) {
			destructuring << t.nodes[identifier].parent
		} else {
			return none
		}
	}
	mut fixes := []Fix{}
	mut removed := zero_index.clone()
	removed << destructuring
	if destructuring.all(!uafind_has_default_value(t, it))
		&& removed.all(!un_has_comment_in_range(ctx.tokens, t.nodes[it].start, t.nodes[it].end)) {
		fixes = c.uafind_variable_fixes(mut ctx, id, filter_call, v, zero_index, destructuring) or {
			[]Fix{}
		}
	}
	return c.uafind_problem(t, filter_call, 'error-variable', 'find', fixes)
}

fn (mut c Checker) uafind_variable_fixes(mut ctx UnCtx, id int, filter_call int, v int, zero_index []int, destructuring []int) ?[]Fix {
	t := ctx.t
	mut fixes := [unarrays2_replace(t, unarrays2_property(t, filter_call), 'find')]
	// The variable holds one item now: its name goes to the singular.
	if singular_name := unb_singular(upsp_name(t, id)) {
		tree := c.scope_tree(ctx.root)
		name := un_available_variable_name(tree, singular_name, un_scopes(tree, c.un_scope_of(ctx,
			id)), fn (_ string) bool {
			return true
		})?
		fixes << c.unc_rename_variable(ctx.root, t, v, name)
		// Prevent possible variable conflicts: extendFixRange over the program, which is the whole file in
		// Svelte (the tree has the code of the template after it).
		start, end := if c.is_svelte() {
			0, c.svelte.doc.src.len
		} else {
			t.nodes[t.root].start, t.nodes[t.root].end
		}
		fixes << fix_insert_at(start, '')
		fixes << fix_insert_at(end, '')
	}
	for access in zero_index {
		fixes << c.unc_remove_member_property(t, ctx.tokens, access)?
	}
	for pattern in destructuring {
		fixes << c.uafind_fix_destructuring(t, ctx.tokens, pattern)?
	}
	return fixes
}

// uafind_call_problem is the problem of `.shift()`, `.at(0)`, `.pop()`, `.at(-1)` and
// `.slice(-1).pop()` after a `.filter(…)`.
fn (mut c Checker) uafind_call_problem(mut ctx UnCtx, node int, check_from_last bool) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:           ['shift', 'pop', 'at']
		maximum_arguments: 1
		optional_call:     false
		optional_member:   false
	) {
		return none
	}
	arguments := upsp_arguments(t, node)
	object := unarrays2_object(t, node)
	method := upsp_name(t, unarrays2_property(t, node))
	mut message_id := ''
	mut replacement := 'find'
	if method == 'at' {
		if arguments.len != 1 {
			return none
		}
		if uafind_is_literal(t, arguments[0], '0') {
			message_id = 'error-at-zero'
		} else if check_from_last && uafind_is_negative_one(t, arguments[0]) {
			message_id = 'error-at-minus-one'
			replacement = 'findLast'
		} else {
			return none
		}
	} else {
		if arguments.len != 0 {
			return none
		}
		if check_from_last && c.uafind_is_slice_last_call(mut ctx, object) {
			filter_call := unarrays2_object(t, object)
			mut fixes := []Fix{}
			if !c.uafind_comment_after(t, ctx.tokens, filter_call, node) {
				fixes << unarrays2_replace(t, unarrays2_property(t, filter_call), 'findLast')
				fixes << c.un_remove_method_call(t, ctx.tokens, object)
				fixes << c.un_remove_method_call(t, ctx.tokens, node)
			}
			return c.uafind_problem(t, filter_call, 'error-slice-minus-one', 'findLast', fixes)
		}
		if method == 'shift' {
			message_id = 'error-shift'
		} else if check_from_last {
			message_id = 'error-pop'
			replacement = 'findLast'
		} else {
			return none
		}
	}
	if !c.uafind_is_filter_call(mut ctx, object, true) {
		return none
	}
	mut fixes := []Fix{}
	if !c.uafind_comment_after(t, ctx.tokens, object, node) {
		fixes << unarrays2_replace(t, unarrays2_property(t, object), replacement)
		fixes << c.un_remove_method_call(t, ctx.tokens, node)
	}
	return c.uafind_problem(t, object, message_id, replacement, fixes)
}

// uafind_member_problem is the problem of `[0]` after a `.filter(…)` or a `.filter(…).slice(-1)`.
fn (mut c Checker) uafind_member_problem(mut ctx UnCtx, node int, check_from_last bool) ?Finding {
	t := ctx.t
	if !(t.flag(node, .computed) or { false })
		|| !uafind_is_literal(t, t.node(node, .property) or { -1 }, '0')
		|| un_is_left_hand_side(t, node) {
		return none
	}
	object := t.node(node, .object)?
	is_filter := c.uafind_is_filter_call(mut ctx, object, true)
	if !is_filter && !(check_from_last && !(t.flag(node, .optional) or { false })
		&& c.uafind_is_slice_last_call(mut ctx, object)) {
		return none
	}
	filter_call := if is_filter { object } else { unarrays2_object(t, object) }
	method := if is_filter { 'find' } else { 'findLast' }
	mut fixes := []Fix{}
	if !unc_is_reference_context(t, un_outermost_chain_and_ts_expression(t, node))
		&& !c.uafind_comment_after(t, ctx.tokens, filter_call, node) {
		fixes << unarrays2_replace(t, unarrays2_property(t, filter_call), method)
		if !is_filter {
			fixes << c.un_remove_method_call(t, ctx.tokens, object)
		}
		fixes << c.unc_remove_member_property(t, ctx.tokens, node)?
	}
	return c.uafind_problem(t, filter_call, if is_filter {
		'error-zero-index'
	} else {
		'error-slice-minus-one'
	}, method, fixes)
}

fn (mut c Checker) uafind_declarator_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	id := t.node(node, .id)?
	init := t.node(node, .init)?
	if uafind_first_element(t, id) >= 0 {
		return if c.uafind_is_filter_call(mut ctx, init, false) {
			c.uafind_destructuring_problem(t, ctx.tokens, node, init, 'error-destructuring-declaration')
		} else {
			none
		}
	}
	// The annotation describes the whole array, and an exported variable may be read elsewhere.
	declaration := t.nodes[node].parent
	if t.typ(id) != .identifier || t.node(id, .type_annotation) != none
		|| !un_is_type(t, declaration, .variable_declaration)
		|| un_is_type(t, t.nodes[declaration].parent, .export_named_declaration)
		|| !c.uafind_is_filter_call(mut ctx, init, false) {
		return none
	}
	return c.uafind_variable_problem(mut ctx, node, id, init)
}

fn (mut c Checker) lint_unicorn_prefer_array_find(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	check_from_last := uafind_options(c.rule_options(unicorn_prefer_array_find))!
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression {
				stats.checked++
				findings << c.uafind_member_problem(mut ctx, node, check_from_last) or { continue }
			}
			.call_expression {
				stats.checked++
				findings << c.uafind_call_problem(mut ctx, node, check_from_last) or { continue }
			}
			.variable_declarator {
				stats.checked++
				findings << c.uafind_declarator_problem(mut ctx, node) or { continue }
			}
			.assignment_expression {
				stats.checked++
				right := t.node(node, .right) or { continue }
				if uafind_is_destructuring_first_element(t, right)
					&& c.uafind_is_filter_call(mut ctx, right, false) {
					findings << c.uafind_destructuring_problem(t, tokens, node, right, 'error-destructuring-assignment')
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
