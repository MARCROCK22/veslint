module rules

import estree
import time
import tsgo { TypeResponse, handle_index, handle_path }

// Port of the `unicorn/no-unnecessary-nested-ternary` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes and suggestions. The guards it compares are type predicates, so it reads
// types.

const ununt_messages = {
	'no-unnecessary-nested-ternary': 'Do not use unnecessary nested ternary expressions.'
	'simplify':                      'Simplify this ternary expression (requires review).'
}

// UnuntTest is what a test says of a subject: that it is one of some values, or of a type.
struct UnuntTest {
	found   bool
	subject string
	values  []JsValue
	typ     TypeResponse
	pure    bool
}

// UnuntReplacement is the ternary that replaces two nested ones: `left operator right ? … : …`.
struct UnuntReplacement {
	left         int
	operator     string
	right        int
	negate_right bool
	consequent   int
	alternate    int
}

// UnuntEdit is an edit of a chain: the text of a range, and what it keeps of it.
struct UnuntEdit {
	range     UnbRange
	text      string
	preserved []UnbRange
}

fn (mut c Checker) lint_unicorn_no_unnecessary_nested_ternary(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .conditional_expression {
			continue
		}
		stats.checked++
		test := t.node(node, .test) or { continue }
		consequent := t.node(node, .consequent) or { continue }
		alternate := t.node(node, .alternate) or { continue }
		in_consequent := t.typ(consequent) == .conditional_expression
		in_alternate := t.typ(alternate) == .conditional_expression
		if in_consequent && c.ununt_is_same(t, unternary_node(t, consequent, .alternate), alternate) {
			findings << c.ununt_problem(ctx, node, UnuntReplacement{
				left:       test
				operator:   '&&'
				right:      unternary_node(t, consequent, .test)
				consequent: unternary_node(t, consequent, .consequent)
				alternate:  unternary_node(t, consequent, .alternate)
			})!
			continue
		}
		if in_alternate && c.ununt_is_same(t, consequent, unternary_node(t, alternate, .consequent)) {
			findings << c.ununt_problem(ctx, node, UnuntReplacement{
				left:       test
				operator:   '||'
				right:      unternary_node(t, alternate, .test)
				consequent: consequent
				alternate:  unternary_node(t, alternate, .alternate)
			})!
			continue
		}
		found, chain_problem := c.ununt_chain_problem(mut ctx, node)!
		if found {
			findings << chain_problem
			continue
		}
		// These adjacent inversions preserve short-circuit evaluation, including effectful conditions.
		if in_consequent && c.ununt_is_same(t, unternary_node(t, consequent, .consequent), alternate) {
			findings << ununt_require_review(c.ununt_problem(ctx, node, UnuntReplacement{
				left:         test
				operator:     '&&'
				right:        unternary_node(t, consequent, .test)
				negate_right: true
				consequent:   unternary_node(t, consequent, .alternate)
				alternate:    alternate
			})!)
			continue
		}
		if in_alternate && c.ununt_is_same(t, consequent, unternary_node(t, alternate, .alternate)) {
			findings << ununt_require_review(c.ununt_problem(ctx, node, UnuntReplacement{
				left:         test
				operator:     '||'
				right:        unternary_node(t, alternate, .test)
				negate_right: true
				consequent:   consequent
				alternate:    unternary_node(t, alternate, .consequent)
			})!)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// ununt_is_same ports isSameNode: the same text.
fn (c &Checker) ununt_is_same(t &estree.EsTree, left int, right int) bool {
	return c.un_text(t, left) == c.un_text(t, right)
}

// ununt_require_review ports requireReview: the fix becomes a suggestion. Upstream does it when the
// file has type annotations or a parser with type services, which every file veslint lints has
// (needsTypeReview).
fn ununt_require_review(finding Finding) Finding {
	if !finding.has_fix {
		return finding
	}
	return Finding{
		...finding
		has_fix:     false
		fix:         Fix{}
		suggestions: [
			Suggestion{
				message_id: 'simplify'
				fix:        finding.fix
			},
		]
	}
}

// ununt_replacement_text ports getReplacementText.
fn (c &Checker) ununt_replacement_text(ctx &UnCtx, node int, r UnuntReplacement) string {
	t := ctx.t
	tokens := ctx.tokens
	left := c.unb_logical_child_text(t, tokens, r.left, r.operator)
	right := if r.negate_right {
		c.unb_negated_expression_text(t, tokens, r.right)
	} else {
		c.unb_logical_child_text(t, tokens, r.right, r.operator)
	}
	text := '${left} ${r.operator} ${right} ? ${c.unb_conditional_child_text(t, tokens, r.consequent)} : ${c.unb_conditional_child_text(t, tokens, r.alternate)}'
	return c.ununt_with_semicolon(ctx, node, text)
}

// ununt_with_semicolon is the text that starts where the node does, with the `;` it needs before.
fn (c &Checker) ununt_with_semicolon(ctx &UnCtx, node int, text string) string {
	before := ctx.tokens.before(ctx.t.nodes[node].start, false)
	return if c.unb_needs_semicolon(ctx.t, ctx.tokens, before, text) { ';${text}' } else { text }
}

// ununt_problem ports getProblem.
fn (c &Checker) ununt_problem(ctx &UnCtx, node int, r UnuntReplacement) !Finding {
	t := ctx.t
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'no-unnecessary-nested-ternary'
	}
	preserved := [r.left, r.right, r.consequent, r.alternate].map(c.unb_parenthesized_range(t,
		ctx.tokens, it))
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), preserved, false) {
		return finding
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.ununt_replacement_text(ctx,
			node, r))
	}
}

// ununt_subject ports getSubject: a name for what a test compares, '' for none. With a parameter it is
// the one of the argument a guard is called with. Only simple subjects are modeled.
fn ununt_subject(t &estree.EsTree, from int, parameter string, argument string) string {
	node := un_unwrap_ts_expression(t, from)
	if node < 0 {
		return ''
	}
	match t.typ(node) {
		.identifier {
			name := t.string_of(node, .name) or { '' }
			if parameter == '' {
				return 'identifier:${name}'
			}
			return if name == parameter { argument } else { '' }
		}
		.this_expression {
			return if parameter == '' { 'this' } else { '' }
		}
		.unary_expression {
			if unternary_operator(t, node) != 'typeof' {
				return ''
			}
			subject := ununt_subject(t, unternary_node(t, node, .argument), parameter, argument)
			return if subject == '' { '' } else { 'typeof(${subject})' }
		}
		.member_expression {
			property := unternary_node(t, node, .property)
			computed := unternary_flag(t, node, .computed)
			if unternary_flag(t, node, .optional)
				|| (!computed && !un_is_type(t, property, .identifier)) {
				return ''
			}
			subject := ununt_subject(t, unternary_node(t, node, .object), parameter, argument)
			if subject == '' {
				return ''
			}
			name := if computed {
				ununt_value_text(un_primitive_literal_value(t, property) or { return '' })
			} else {
				t.string_of(property, .name) or { '' }
			}
			// The length keeps two paths apart, as JSON.stringify does upstream.
			return '${subject}[${name.len}:${name}]'
		}
		else {
			return ''
		}
	}
}

// ununt_value_text is String(value).
fn ununt_value_text(value JsValue) string {
	return match value.kind {
		.undefined_ { 'undefined' }
		.null_ { 'null' }
		.boolean_ { value.boolean.str() }
		.number_ { js_number_to_string(value.number) }
		.string_ { value.text }
		.bigint_ { (js_bigint(value.text) or { return value.text }).str() }
	}
}

// ununt_literal_test ports getLiteralTest: the subject a test compares with `===` with literals.
fn ununt_literal_test(t &estree.EsTree, from int, parameter string, argument string) ?UnuntTest {
	node := un_unwrap_ts_expression(t, from)
	if node < 0 || t.typ(node) !in [.logical_expression, .binary_expression] {
		return none
	}
	operator := unternary_operator(t, node)
	left := unternary_node(t, node, .left)
	right := unternary_node(t, node, .right)
	if t.typ(node) == .logical_expression {
		if operator == '&&' {
			// Either conjunct constrains a truthy result; callers reject explicit side effects.
			if test := ununt_literal_test(t, left, parameter, argument) {
				return test
			}
			return ununt_literal_test(t, right, parameter, argument)
		}
		if operator != '||' {
			return none
		}
		left_test := ununt_literal_test(t, left, parameter, argument)?
		right_test := ununt_literal_test(t, right, parameter, argument)?
		if left_test.subject != right_test.subject {
			return none
		}
		mut values := left_test.values.clone()
		values << right_test.values
		return UnuntTest{
			...left_test
			values: values
		}
	}
	if operator != '===' {
		return none
	}
	for pair in [[left, right], [right, left]] {
		subject := ununt_subject(t, pair[0], parameter, argument)
		if subject == '' {
			continue
		}
		value := un_primitive_literal_value(t, pair[1]) or { continue }
		return UnuntTest{
			found:   true
			subject: subject
			values:  [value]
		}
	}
	return none
}

// ununt_guard_expression ports getGuardExpression: what a function of one plain parameter returns, -1
// for none.
fn ununt_guard_expression(t &estree.EsTree, function int) int {
	if !unb_is_function(t, function) || unternary_flag(t, function, .async)
		|| unternary_flag(t, function, .generator) {
		return -1
	}
	params := t.list(function, .params) or { return -1 }
	if params.len != 1 || !un_is_type(t, params[0], .identifier) {
		return -1
	}
	return un_function_return_expression(t, function)
}

// ununt_local_guard ports getLocalGuard: the test of a call of a function of the file that returns a
// comparison, and whether the function is one the rule does not support (then its type is not
// looked at).
fn (mut c Checker) ununt_local_guard(ctx &UnCtx, node int) (UnuntTest, bool) {
	t := ctx.t
	v := c.unb_find_variable(ctx.root, t, unternary_node(t, node, .callee))
	def := c.unb_single_definition(ctx.root, v) or { return UnuntTest{}, false }
	mut function := -1
	if def.kind == .function_name {
		function = c.es_index_of(t, def.node) or { -1 }
	} else if def.kind == .variable {
		if id := def.decl_id {
			if node_key(id) != node_key(def.name) {
				return UnuntTest{}, true
			}
		}
		if init := def.init {
			function = un_unwrap_ts_expression(t, c.es_index_of(t, init) or { -1 })
		}
	}
	if function < 0 || t.node(function, .body) == none {
		return UnuntTest{}, false
	}
	// This is a shallow proof of a comparison-returning local guard.
	expression := ununt_guard_expression(t, function)
	if expression < 0 || (def.kind == .variable && def.parent_kind != 'const')
		|| unb_has_write_after_initialization(c.scope_tree(ctx.root), v) {
		return UnuntTest{}, true
	}
	subject := ununt_subject(t, unternary_arguments(t, node)[0], '', '')
	if subject == '' || unb_has_possible_side_effect(t, expression) {
		return UnuntTest{}, true
	}
	parameter := t.string_of((t.list(function, .params) or { return UnuntTest{}, true })[0], .name) or {
		''
	}
	test := ununt_literal_test(t, expression, parameter, subject) or { return UnuntTest{}, true }
	return test, false
}

// ununt_test ports getTest; `found` is false for a test it says nothing of.
fn (mut c Checker) ununt_test(mut ctx UnCtx, from int) UnuntTest {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if node < 0 {
		return UnuntTest{}
	}
	if test := ununt_literal_test(t, node, '', '') {
		if !unb_has_possible_side_effect(t, node) {
			return UnuntTest{
				...test
				pure: true
			}
		}
	}
	if t.typ(node) != .call_expression || unternary_flag(t, node, .optional) {
		return UnuntTest{}
	}
	callee := unternary_node(t, node, .callee)
	arguments := unternary_arguments(t, node)
	if !un_is_type(t, callee, .identifier) || arguments.len != 1
		|| t.typ(arguments[0]) == .spread_element || ununt_subject(t, arguments[0], '', '') == '' {
		return UnuntTest{}
	}
	local, unsupported := c.ununt_local_guard(ctx, node)
	if local.found {
		return UnuntTest{
			...local
			pure: true
		}
	}
	if unsupported {
		return UnuntTest{}
	}
	return c.ununt_typed_test(mut ctx, callee, arguments[0]) or { UnuntTest{} }
}

// ununt_typed_test is the callback of withTypeInformation in getTest: the type a guard declared with a
// type predicate proves. Neither callee nor argument flow narrowing proves exclusivity: the
// signature is the declared one, not generic and not overloaded.
fn (mut c Checker) ununt_typed_test(mut ctx UnCtx, callee int, argument int) !UnuntTest {
	t := ctx.t
	// Without strict null checks, otherwise disjoint types can overlap through null or undefined.
	if !c.unc_has_strict_null_checks() {
		return UnuntTest{}
	}
	symbol := c.unb_symbol_at(t, callee, mut ctx.types) or { return UnuntTest{} }
	signatures := c.signatures_of(c.symbol_type(symbol.id)!, signature_kind_call)!
	if signatures.len != 1 || signatures[0].type_parameters.len > 0
		|| c.ununt_is_declared_generic(signatures[0].declaration)! {
		return UnuntTest{}
	}
	predicate := c.type_predicate(signatures[0].id)!
	// TypePredicateKind.Identifier
	if !predicate.found || predicate.kind != 1 || predicate.parameter_index != 0
		|| predicate.typ.is_null() {
		return UnuntTest{}
	}
	return UnuntTest{
		found:   true
		subject: ununt_subject(t, argument, '', '')
		typ:     predicate.typ
	}
}

// ununt_is_declared_generic: `signature.declaration.typeParameters.length > 0`.
fn (mut c Checker) ununt_is_declared_generic(declaration string) !bool {
	if declaration == '' {
		return false
	}
	tree := c.declaration_ast(handle_path(declaration))!
	return tree.node_children(handle_index(declaration)).any(tree.node_kind(it) == syntax_kind_type_parameter)
}

// UnuntPrimitive is the name of a primitive type, and the value of a literal one.
struct UnuntPrimitive {
	name  string
	value ?JsValue
}

// ununt_primitive_type ports getPrimitiveType. Only concrete primitive or literal bases establish a
// domain; assignability can hide `any` in unresolved types.
fn (mut c Checker) ununt_primitive_type(typ TypeResponse) !UnuntPrimitive {
	base := c.client.base_type_of_literal(c.snapshot, c.project, typ.id)!
	// The TypeFlags of string, number, bigint, boolean, symbol, null and undefined: tsgo does not name
	// all of them with `intrinsicName`. Those of an enum have others.
	name := match base.flags & ~type_flag_union {
		32 { 'string' }
		type_flag_number { 'number' }
		128 { 'bigint' }
		sbe_type_flag_boolean { 'boolean' }
		512 { 'symbol' }
		type_flag_null { 'null' }
		type_flag_undefined { 'undefined' }
		else { return UnuntPrimitive{} }
	}
	if name in ['null', 'undefined'] {
		return UnuntPrimitive{
			name: name
		}
	}
	return UnuntPrimitive{
		name:  name
		value: nuco_static_value(typ)
	}
}

// ununt_are_disjoint ports areTypesDisjoint: no value is of both types.
fn (mut c Checker) ununt_are_disjoint(left TypeResponse, right TypeResponse) !bool {
	left_types := c.constituents(left)!
	right_types := c.constituents(right)!
	if left_types.len > 1 || right_types.len > 1 {
		for left_type in left_types {
			for right_type in right_types {
				if !c.ununt_are_disjoint(left_type, right_type)! {
					return false
				}
			}
		}
		return true
	}
	left_primitive := c.ununt_primitive_type(left)!
	right_primitive := c.ununt_primitive_type(right)!
	if left_primitive.name != '' && right_primitive.name != '' {
		if left_primitive.name != right_primitive.name {
			return true
		}
		left_value := left_primitive.value or { return false }
		right_value := right_primitive.value or { return false }
		return !js_strict_equal(left_value, right_value)
	}
	// Unrelated interfaces may overlap. Only concrete objects with required primitive-literal
	// discriminants are modeled.
	if left.flags != type_flag_object || right.flags != type_flag_object {
		return false
	}
	for property in c.properties(left)! {
		other := c.property(right, property.name)!
		if other.is_null() || unc_is_optional_symbol(property) || unc_is_optional_symbol(other) {
			continue
		}
		left_type := c.symbol_type(property.id)!
		right_type := c.symbol_type(other.id)!
		if c.ununt_is_literal_type(left_type)! && c.ununt_is_literal_type(right_type)!
			&& c.ununt_are_disjoint(left_type, right_type)! {
			return true
		}
	}
	return false
}

// ununt_is_literal_type ports isLiteralType: every member of the type is a literal.
fn (mut c Checker) ununt_is_literal_type(typ TypeResponse) !bool {
	for member in c.constituents(typ)! {
		if c.ununt_primitive_type(member)!.value == none {
			return false
		}
	}
	return true
}

// ununt_are_exclusive ports areTestsExclusive: the two tests are not true of the same subject.
fn (mut c Checker) ununt_are_exclusive(left UnuntTest, right UnuntTest) bool {
	if !left.found || !right.found || left.subject != right.subject {
		return false
	}
	if left.values.len > 0 && right.values.len > 0 {
		// Strict equality treats positive and negative zero as the same value.
		for left_value in left.values {
			if right.values.any(js_strict_equal(left_value, it)) {
				return false
			}
		}
		return true
	}
	if left.typ.is_null() || right.typ.is_null() {
		return false
	}
	return c.ununt_are_disjoint(left.typ, right.typ) or { false }
}

// ununt_chain_problem ports getChainProblem: a chain of ternaries whose tests exclude each other. All
// its problems need a review.
fn (mut c Checker) ununt_chain_problem(mut ctx UnCtx, node int) !(bool, Finding) {
	t := ctx.t
	tokens := ctx.tokens
	mut chain := []int{}
	mut fallback := node
	for t.typ(fallback) == .conditional_expression {
		chain << fallback
		fallback = unternary_node(t, fallback, .alternate)
	}
	if chain.len < 2 {
		return false, Finding{}
	}
	mut tests := []UnuntTest{cap: chain.len}
	for branch in chain {
		tests << c.ununt_test(mut ctx, unternary_node(t, branch, .test))
	}
	test := unternary_node(t, node, .test)
	consequent := unternary_node(t, node, .consequent)
	for index := 2; index < chain.len; index++ {
		branch := chain[index]
		if !c.ununt_is_same(t, consequent, unternary_node(t, branch, .consequent)) {
			continue
		}
		mut exclusive := true
		for other in tests[1..index] {
			if !c.ununt_are_exclusive(tests[index], other) {
				exclusive = false
				break
			}
		}
		if !exclusive {
			continue
		}
		branch_test := unternary_node(t, branch, .test)
		branch_alternate := unternary_node(t, branch, .alternate)
		left := c.unb_logical_child_text(t, tokens, test, '||')
		right := c.unb_logical_child_text(t, tokens, branch_test, '||')
		test_range := c.unb_parenthesized_range(t, tokens, test)
		return true, c.ununt_problem_of_edits(ctx, node, [
			UnuntEdit{
				range:     test_range
				text:      c.ununt_with_semicolon(ctx, node, '${left} || ${right}')
				preserved: [test_range]
			},
			UnuntEdit{
				range:     c.unb_parenthesized_range(t, tokens, branch)
				text:      c.unb_conditional_child_text(t, tokens, branch_alternate)
				preserved: [
					c.unb_parenthesized_range(t, tokens, branch_test),
					c.unb_parenthesized_range(t, tokens, branch_alternate),
				]
			},
		])!
	}
	for other in tests[1..] {
		if !c.ununt_are_exclusive(tests[0], other) {
			return false, Finding{}
		}
	}
	if c.ununt_is_same(t, consequent, fallback) {
		alternate := unternary_node(t, node, .alternate)
		return true, c.ununt_problem_of_edits(ctx, node, [
			UnuntEdit{
				range:     unb_node_range(t, node)
				text:      c.ununt_with_semicolon(ctx, node, c.un_text(t, alternate))
				preserved: [unb_node_range(t, alternate)]
			},
		])!
	}
	// isPureTest
	if t.typ(consequent) != .conditional_expression {
		return false, Finding{}
	}
	inner_test := unternary_node(t, consequent, .test)
	if unb_has_possible_side_effect(t, inner_test) && !c.ununt_test(mut ctx, inner_test).pure {
		return false, Finding{}
	}
	inner_consequent := unternary_node(t, consequent, .consequent)
	inner_alternate := unternary_node(t, consequent, .alternate)
	negate_right := c.ununt_is_same(t, inner_consequent, fallback)
	if !negate_right && !c.ununt_is_same(t, inner_alternate, fallback) {
		return false, Finding{}
	}
	return true, ununt_require_review(c.ununt_problem(ctx, node, UnuntReplacement{
		left:         test
		operator:     '&&'
		right:        inner_test
		negate_right: negate_right
		consequent:   if negate_right { inner_alternate } else { inner_consequent }
		alternate:    unternary_node(t, node, .alternate)
	})!)
}

// ununt_problem_of_edits ports getProblemFromEdits.
fn (c &Checker) ununt_problem_of_edits(ctx &UnCtx, node int, edits []UnuntEdit) !Finding {
	finding := Finding{
		stmt:       c.es_tree_position(ctx.t, node)
		message_id: 'no-unnecessary-nested-ternary'
	}
	if edits.any(c.unb_would_remove_comments(ctx.tokens, it.range, it.preserved, false)) {
		return finding
	}
	has_fix, fix := c.merge_fixes(edits.map(fix_replace_range(it.range.start, it.range.end, it.text)))!
	return ununt_require_review(Finding{
		...finding
		has_fix: has_fix
		fix:     fix
	})
}
