module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-simplified-conditions` rule of eslint-plugin-unicorn 81.0.2, with its
// option, its fixes and its suggestion. It also runs on the expressions of a Vue template.

const unpsc_messages = {
	'de-morgan':  'Change `{{operator}}` to `{{replacementOperator}}` and put `!` on each side instead of around the whole group.'
	'absorption': 'Only `{{term}}` matters here.'
	'factoring':  'Both groups start with `{{term}}`. Consider checking it once.'
	'suggestion': 'Check `{{term}}` once.'
}

const unpsc_boolean_static_methods = [
	['Array', 'isArray'],
	['ArrayBuffer', 'isView'],
	['Error', 'isError'],
	['Number', 'isFinite'],
	['Number', 'isInteger'],
	['Number', 'isNaN'],
	['Number', 'isSafeInteger'],
]

// unpsc_options tells whether the option `negatedConditions` is 'expand'.
fn unpsc_options(options []json2.Any) !bool {
	o := option_object(unicorn_prefer_simplified_conditions, options, ['negatedConditions'])!
	return o.string_value('negatedConditions', ['simplify', 'expand'])! == 'expand'
}

fn unpsc_argument(t &estree.EsTree, node int) int {
	return t.node(node, .argument) or { -1 }
}

// unpsc_is_simple tells whether the node has one of simpleNodeTypes.
fn unpsc_is_simple(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.identifier, .literal, .this_expression]
}

// unpsc_is_simple_replacement ports isSimpleAbsorptionReplacement.
fn unpsc_is_simple_replacement(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return unpsc_is_simple(t, node) || un_static_string_value(t, node) != none
}

// unpsc_is_name_safe_to_drop ports isIdentifierSafeToDrop: reading the name can not throw.
fn (mut c Checker) unpsc_is_name_safe_to_drop(ctx &UnCtx, node int) bool {
	v := c.unb_find_variable(ctx.root, ctx.t, node)
	if v < 0 {
		return false
	}
	if ts := ctx.t.ts_node(node) {
		if c.es_is_global_reference(ctx.root, ts) {
			return false
		}
	}
	defs := c.scope_tree(ctx.root).variables[v].defs
	if defs.len == 0 {
		return false
	}
	return defs[0].kind in [.parameter, .function_name] || (defs[0].kind == .variable
		&& defs[0].parent_kind == 'var')
}

// unpsc_is_safe_to_drop ports isSafeToDropAbsorptionOperand.
fn (mut c Checker) unpsc_is_safe_to_drop(ctx &UnCtx, from int) bool {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if t.typ(node) == .literal || un_static_string_value(t, node) != none {
		return true
	}
	if t.typ(node) == .identifier {
		return c.unpsc_is_name_safe_to_drop(ctx, node)
	}
	return un_is_logic_not(t, node) && c.unpsc_is_safe_to_drop(ctx, unpsc_argument(t, node))
}

// unpsc_negation_weight ports getNegationWeight: the `!`, `!==` and `!=` of the expression.
fn unpsc_negation_weight(t &estree.EsTree, from int) int {
	node := un_unwrap_ts_expression(t, from)
	if un_is_logic_not(t, node) {
		return 1 + unpsc_negation_weight(t, unpsc_argument(t, node))
	}
	if t.typ(node) !in [.binary_expression, .logical_expression] {
		return 0
	}
	own := if unconditions_operator(t, node) in ['!==', '!='] { 1 } else { 0 }
	return own + unpsc_negation_weight(t, unconditions_left(t, node)) + unpsc_negation_weight(t,
		unconditions_right(t, node))
}

// unpsc_negated_weight ports getNegatedExpressionWeight.
fn (mut c Checker) unpsc_negated_weight(mut ctx UnCtx, from int, truthiness bool) !int {
	t := ctx.t
	node := un_unwrap_ts_expression(t, from)
	if un_is_logic_not(t, node) {
		argument := unpsc_argument(t, node)
		return if truthiness || c.unb_is_boolean(t, argument, mut ctx.types)! {
			unpsc_negation_weight(t, argument)
		} else {
			1 + unpsc_negation_weight(t, node)
		}
	}
	if unconditions_is_equality(t, node) {
		own := if unconditions_operator(t, node) in ['===', '=='] { 1 } else { 0 }
		return own + unpsc_negation_weight(t, unconditions_left(t, node)) +
			unpsc_negation_weight(t, unconditions_right(t, node))
	}
	return 1 + unpsc_negation_weight(t, node)
}

// unpsc_should_apply_de_morgan ports shouldApplyDeMorgan: with the default option, only when there
// are fewer negations after it.
fn (mut c Checker) unpsc_should_apply_de_morgan(mut ctx UnCtx, node int, expand bool) !bool {
	if expand {
		return true
	}
	t := ctx.t
	argument := unpsc_argument(t, node)
	truthiness := un_is_control_flow_test(t, node)
	return c.unpsc_negated_weight(mut ctx, unconditions_left(t, argument), truthiness)! +
		c.unpsc_negated_weight(mut ctx, unconditions_right(t, argument), truthiness)! <
		1 + unpsc_negation_weight(t, argument)
}

// unpsc_can_drop ports canDropAbsorptionOperand.
fn (mut c Checker) unpsc_can_drop(mut ctx UnCtx, node int, replacement int, removable int) !bool {
	return c.unpsc_is_safe_to_drop(ctx, removable) && (c.un_is_boolean_context(ctx, node)
		|| (c.unb_is_boolean(ctx.t, replacement, mut ctx.types)!
			&& c.unb_is_boolean(ctx.t, removable, mut ctx.types)!))
}

// unpsc_negated_text ports getNegatedOperandText.
fn (mut c Checker) unpsc_negated_text(mut ctx UnCtx, node int, truthiness bool) !string {
	t := ctx.t
	if un_is_logic_not(t, node) {
		argument := unpsc_argument(t, node)
		if truthiness || c.unb_is_boolean(t, argument, mut ctx.types)! {
			return c.un_parenthesized_text(t, ctx.tokens, argument)
		}
		return '!' + c.un_parenthesized_text(t, ctx.tokens, node)
	}
	if unconditions_is_equality(t, node) {
		return c.unconditions_with_operator(t, ctx.tokens, node, unconditions_negated_equality(unconditions_operator(t,
			node)))
	}
	return c.unb_negated_expression_text(t, ctx.tokens, node)
}

// unpsc_needs_parens ports shouldAddParenthesesToLogicalReplacement: a logical expression of the
// operator in the place of the node.
fn (c &Checker) unpsc_needs_parens(t &estree.EsTree, tokens &SourceTokens, node int, operator string) bool {
	parent := t.nodes[node].parent
	if parent < 0 || c.un_is_parenthesized(t, tokens, node) {
		return false
	}
	if t.typ(parent) == .logical_expression {
		return unconditions_operator(t, parent) != operator
	}
	return un_is_ts_expression_wrapper(t, parent)
		|| t.typ(parent) in [.unary_expression, .await_expression, .binary_expression]
}

// unpsc_logical_text ports getLogicalReplacementText. An `in` stays in parentheses: the node can be
// in the head of a `for`.
fn (c &Checker) unpsc_logical_text(t &estree.EsTree, tokens &SourceTokens, node int, operator string, code string) string {
	mut replacement := code
	if c.unpsc_needs_parens(t, tokens, node, operator)
		|| (!c.un_is_parenthesized(t, tokens, node)
			&& unb_node_tokens(t, tokens, node).any(it.kind == .keyword && c.token_text(it) == 'in')) {
		replacement = '(${replacement})'
	}
	return if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), replacement) {
		';${replacement}'
	} else {
		replacement
	}
}

// unpsc_de_morgan_text ports getDeMorganReplacementText.
fn (mut c Checker) unpsc_de_morgan_text(mut ctx UnCtx, node int) !string {
	t := ctx.t
	argument := unpsc_argument(t, node)
	operator := unconditions_negated_logical(unconditions_operator(t, argument))
	truthiness := un_is_control_flow_test(t, node)
	left := unconditions_left(t, argument)
	mut replacement := '${c.unpsc_negated_text(mut ctx, left, truthiness)!} ${operator} ${c.unpsc_negated_text(mut ctx, unconditions_right(t, argument), truthiness)!}'
	mut leading := -1
	if unconditions_is_equality(t, left) {
		leading = unconditions_left(t, left)
	} else if un_is_logic_not(t, left)
		&& (truthiness || c.unb_is_boolean(t, unpsc_argument(t, left), mut ctx.types)!) {
		leading = unpsc_argument(t, left)
	}
	if leading >= 0 && !c.un_is_parenthesized(t, ctx.tokens, leading)
		&& !c.unpsc_needs_parens(t, ctx.tokens, node, operator)
		&& c.unb_should_add_parens_to_expression_start(t, ctx.tokens, leading, node) {
		replacement = '(${replacement})'
	}
	return c.unpsc_logical_text(t, ctx.tokens, node, operator, replacement)
}

// unpsc_needs_return_parens ports needsReturnOrThrowParentheses: without the `!`, the `return` would
// end at its line.
fn (c &Checker) unpsc_needs_return_parens(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	parent := t.nodes[node].parent
	if !unc_is_return_or_throw(t, parent) {
		return false
	}
	start := t.nodes[node].start
	after := tokens.after(start + 1, false) or { return false }
	return !un_same_line(t, start, after.start) && !c.un_is_parenthesized(t, tokens, node)
}

// unpsc_is_factoring_operand ports isFactoringOperand.
fn unpsc_is_factoring_operand(t &estree.EsTree, from int) bool {
	if from < 0 {
		return false
	}
	node := un_unwrap_ts_expression(t, from)
	return match t.typ(node) {
		.identifier, .literal, .this_expression, .super, .call_expression {
			true
		}
		.member_expression {
			unpsc_is_factoring_operand(t, t.node(node, .object) or { -1 })
				&& (!(t.flag(node, .computed) or { false })
					|| unpsc_is_factoring_operand(t, t.node(node, .property) or { -1 }))
		}
		.template_literal {
			(t.list(node, .expressions) or { []int{} }).len == 0
		}
		.unary_expression {
			unconditions_operator(t, node) != 'delete'
				&& unpsc_is_factoring_operand(t, unpsc_argument(t, node))
		}
		.binary_expression {
			unconditions_operator(t, node) in ['==', '!=', '===', '!==', '<', '<=', '>', '>=',
				'in', 'instanceof']
				&& unpsc_is_factoring_operand(t, unconditions_left(t, node))
				&& unpsc_is_factoring_operand(t, unconditions_right(t, node))
		}
		else {
			false
		}
	}
}

// unpsc_is_safe_static_call ports isSafeRepeatableBooleanStaticCall: `Array.isArray(x)`…
fn (mut c Checker) unpsc_is_safe_static_call(ctx &UnCtx, node int) bool {
	t := ctx.t
	for method in unpsc_boolean_static_methods {
		if !un_is_method_call(t, node,
			objects:          [method[0]]
			methods:          [method[1]]
			arguments_length: 1
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		object := t.node(t.node(node, .callee) or { return false }, .object) or { return false }
		if !c.es_is_global_reference(ctx.root, t.ts_node(object) or { return false }) {
			return false
		}
		return (t.list(node, .arguments) or { []int{} }).all(unpsc_is_factoring_operand(t, it)
			&& !un_has_side_effect(t, it))
	}
	return false
}

// unpsc_is_same ports isSameCondition.
fn (mut c Checker) unpsc_is_same(t &estree.EsTree, left int, right int) bool {
	return c.ups_is_same(t, left, right)
		|| (unpsc_is_factoring_operand(t, left) && unpsc_is_factoring_operand(t, right)
			&& c.un_text(t, left) == c.un_text(t, right))
}

// UnpscFactoring is what getLeadingCommonFactoringTerms gives; `common` is -1 for nothing.
struct UnpscFactoring {
	common         int = -1
	left_group     int
	right_group    int
	left           []int // the operands of the groups after the common one
	right          []int
	before         []int // the operands around the two groups
	after          []int
	inner_operator string
	should_suggest bool
}

// unpsc_factoring ports getLeadingCommonFactoringTerms.
fn (mut c Checker) unpsc_factoring(mut ctx UnCtx, node int) !UnpscFactoring {
	t := ctx.t
	nothing := UnpscFactoring{}
	operator := unconditions_operator(t, node)
	inner := unconditions_negated_logical(operator)
	left_side, right_side := unconditions_left(t, node), unconditions_right(t, node)
	if inner == '' || !un_is_type(t, left_side, .logical_expression)
		|| !un_is_type(t, right_side, .logical_expression) {
		return nothing
	}
	mut before := un_logical_operands(t, left_side, operator)
	mut after := un_logical_operands(t, right_side, operator)
	left_group := before.pop()
	right_group := after[0]
	after.delete(0)
	left := un_logical_operands(t, left_group, inner)
	right := un_logical_operands(t, right_group, inner)
	if left.len < 2 || right.len < 2 || !c.unpsc_is_same(t, left[0], right[0]) {
		return nothing
	}
	if left.len == right.len {
		mut same := true
		for i in 0 .. left.len {
			if !c.unpsc_is_same(t, left[i], right[i]) {
				same = false
				break
			}
		}
		if same {
			return nothing
		}
	}
	mut operands := left.clone()
	operands << right
	// canFactor
	if operands.any(!unpsc_is_factoring_operand(t, it) || unuu_contains_optional_chain(t, it)) {
		return nothing
	}
	if !c.un_is_boolean_context(ctx, node) {
		for operand in operands {
			if !c.unb_is_boolean(t, operand, mut ctx.types)! {
				return nothing
			}
		}
	}
	// isSafeFactoringOperand
	mut should_suggest := false
	for operand in operands {
		inside := un_unwrap_ts_expression(t, operand)
		if un_has_side_effect(t, inside) && !c.unpsc_is_safe_static_call(ctx, inside) {
			should_suggest = true
			break
		}
	}
	return UnpscFactoring{
		common:         left[0]
		left_group:     left_group
		right_group:    right_group
		left:           left[1..]
		right:          right[1..]
		before:         before
		after:          after
		inner_operator: inner
		should_suggest: should_suggest
	}
}

// unpsc_absorption ports getAbsorptionTerm, -1 for none.
fn (mut c Checker) unpsc_absorption(mut ctx UnCtx, node int) !int {
	t := ctx.t
	inner := unconditions_negated_logical(unconditions_operator(t, node))
	if inner == '' {
		return -1
	}
	left, right := unconditions_left(t, node), unconditions_right(t, node)
	if un_is_type(t, right, .logical_expression) && unconditions_operator(t, right) == inner
		&& unpsc_is_simple_replacement(t, left) {
		right_left, right_right := unconditions_left(t, right), unconditions_right(t, right)
		if c.unpsc_is_same(t, left, right_left) || (c.unpsc_is_same(t, left, right_right)
			&& c.unpsc_can_drop(mut ctx, node, left, right_left)!) {
			return left
		}
	}
	if un_is_type(t, left, .logical_expression) && unconditions_operator(t, left) == inner
		&& unpsc_is_simple_replacement(t, right) {
		left_left, left_right := unconditions_left(t, left), unconditions_right(t, left)
		if (c.unpsc_is_same(t, left_left, right)
			&& c.unpsc_can_drop(mut ctx, node, right, left_right)!)
			|| (c.unpsc_is_same(t, left_right, right)
				&& c.unpsc_can_drop(mut ctx, node, right, left_left)!) {
			return right
		}
	}
	return -1
}

// unpsc_group_text is the text of what is left of a group without the common operand.
fn (c &Checker) unpsc_group_text(t &estree.EsTree, tokens &SourceTokens, operands []int, operator string) string {
	text := operands.map(c.un_parenthesized_text(t, tokens, it)).join(' ${operator} ')
	return if operands.len > 1 { '(${text})' } else { text }
}

// unpsc_factoring_text ports getFactoringReplacementText.
fn (c &Checker) unpsc_factoring_text(t &estree.EsTree, tokens &SourceTokens, node int, f UnpscFactoring) string {
	operator := unconditions_operator(t, node)
	common := c.un_parenthesized_text(t, tokens, f.common)
	left := c.unpsc_group_text(t, tokens, f.left, f.inner_operator)
	right := c.unpsc_group_text(t, tokens, f.right, f.inner_operator)
	mut replacement := '${common} ${f.inner_operator} (${left} ${operator} ${right})'
	if f.before.len == 0 && f.after.len == 0 {
		if !c.un_is_parenthesized(t, tokens, f.common)
			&& !c.unpsc_needs_parens(t, tokens, node, f.inner_operator)
			&& c.unb_should_add_parens_to_expression_start(t, tokens, f.common, node) {
			replacement = '(${replacement})'
		}
		return c.unpsc_logical_text(t, tokens, node, f.inner_operator, replacement)
	}
	mut texts := f.before.map(c.un_parenthesized_text(t, tokens, it))
	texts << '(${replacement})'
	texts << f.after.map(c.un_parenthesized_text(t, tokens, it))
	mut text := texts.join(' ${operator} ')
	// The parentheses of a group at the start, which the flat list has not.
	if f.before.len > 0 && !c.un_is_parenthesized(t, tokens, f.before[0]) {
		if first := un_first_token(t, tokens, node, 0) {
			if c.token_is(first, '(') {
				text = '(${text})'
			}
		}
	}
	return c.unpsc_logical_text(t, tokens, node, operator, text)
}

// unpsc_is_supported ports isSupportedExpression: in a Vue template, only in the quoted value of a
// `v-if`, `v-else-if` or `v-show`, and not in a statement.
fn (c &Checker) unpsc_is_supported(t &estree.EsTree, node int) bool {
	if c.unb_template_snippet() == none {
		return true
	}
	mut current := node
	for current >= 0 {
		if name := t.foreign[current] {
			return name == vue_wrap_boolean_value && c.vue_wrap_text.container in [
				`"`,
				`'`,
			]
		}
		if t.typ(current).type_name().ends_with('Statement') {
			return false
		}
		current = t.nodes[current].parent
	}
	return false
}

// unpsc_message_text ports getTermTextForMessage: the text with its control characters, line
// separators and marks of direction as escapes.
fn unpsc_message_text(text string) string {
	mut out := []u8{cap: text.len}
	for ch in text.runes() {
		code := u32(ch)
		if code < 0x20 || (code >= 0x7f && code <= 0x9f) || code in [u32(0x61c), 0x200e, 0x200f,
			0x2028, 0x2029]
			|| (code >= 0x202a && code <= 0x202e) || (code >= 0x2066 && code <= 0x2069) {
			out << '\\u{${code:x}}'.bytes()
		} else {
			out << ch.str().bytes()
		}
	}
	return out.bytestr()
}

// unpsc_de_morgan is the problem of `!(a && b)`, if the rule has one.
fn (mut c Checker) unpsc_de_morgan(mut ctx UnCtx, node int, expand bool) ![]Finding {
	t := ctx.t
	parent := t.nodes[node].parent
	argument := unpsc_argument(t, node)
	if un_is_logic_not(t, parent) || (un_is_type(t, parent, .logical_expression)
		&& un_is_logic_not(t, t.nodes[parent].parent)) || !un_is_logical(t, argument)
		|| !c.unpsc_should_apply_de_morgan(mut ctx, node, expand)! || !c.unpsc_is_supported(t, node) {
		return []
	}
	operator := unconditions_operator(t, argument)
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'de-morgan'
		data:       {
			'operator':            operator
			'replacementOperator': unconditions_negated_logical(operator)
		}
	}
	mut fixes := []Fix{}
	return_parens := c.unpsc_needs_return_parens(t, ctx.tokens, node)
	if !return_parens {
		fixes << c.unb_fix_space_around_keyword(t, ctx.tokens, node)
	}
	fixes << fix_replace_range(t.nodes[node].start, t.nodes[node].end, c.unpsc_de_morgan_text(mut ctx,
		node)!)
	if return_parens {
		fixes << c.un_add_parens_to_return_or_throw(t, ctx.tokens, parent)
	}
	return [
		c.uncollections_comment_safe(ctx.tokens, c.unarrays2_with_fixes(finding, fixes),
			unb_node_range(t, node), []),
	]
}

// unpsc_logical is the problem of `a || (a && b)` or `(a && b) || (a && c)`, if the rule has one.
fn (mut c Checker) unpsc_logical(mut ctx UnCtx, node int) ![]Finding {
	t := ctx.t
	tokens := ctx.tokens
	if un_is_logic_not(t, t.nodes[node].parent) {
		return []
	}
	range := unb_node_range(t, node)
	mut fixes := c.unb_fix_space_around_keyword(t, tokens, node)
	term := c.unpsc_absorption(mut ctx, node)!
	if term >= 0 {
		if !c.unpsc_is_supported(t, node) {
			return []
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'absorption'
			data:       {
				'term': unpsc_message_text(c.un_text(t, term))
			}
		}
		if unc_is_reference_context(t, node) {
			return [finding]
		}
		fixes << fix_replace_range(range.start, range.end, c.unpsc_logical_text(t, tokens, node, unconditions_operator(t,
			node), c.un_parenthesized_text(t, tokens, term)))
		return [
			c.uncollections_comment_safe(tokens, c.unarrays2_with_fixes(finding, fixes), range, []),
		]
	}
	factoring := c.unpsc_factoring(mut ctx, node)!
	if factoring.common < 0 || !c.unpsc_is_supported(t, node) {
		return []
	}
	data := {
		'term': unpsc_message_text(c.un_text(t, factoring.common))
	}
	finding := Finding{
		stmt:       c.position_range(c.unb_parenthesized_range(t, tokens, factoring.left_group).start, c.unb_parenthesized_range(t,
			tokens, factoring.right_group).end)
		text_loc:   true
		message_id: 'factoring'
		data:       data
	}
	fixes << fix_replace_range(range.start, range.end, c.unpsc_factoring_text(t, tokens, node, factoring))
	return [
		c.uncollections_comment_safe(tokens, if factoring.should_suggest {
			c.unarrays2_with_suggestion(finding, 'suggestion', data, fixes)
		} else {
			c.unarrays2_with_fixes(finding, fixes)
		}, range, []),
	]
}

fn (mut c Checker) lint_unicorn_prefer_simplified_conditions(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	expand := unpsc_options(c.rule_options(unicorn_prefer_simplified_conditions))!
	mut findings := c.vue_wrap_template(unicorn_prefer_simplified_conditions, abs_path, mut stats)!
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !t.visits(node) {
			continue
		}
		if un_is_logic_not(t, node) {
			stats.checked++
			findings << c.unpsc_de_morgan(mut ctx, node, expand)!
		} else if t.typ(node) == .logical_expression {
			stats.checked++
			findings << c.unpsc_logical(mut ctx, node)!
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
