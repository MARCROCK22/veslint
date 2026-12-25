module rules

import estree
import time

// Port of the `unicorn/prefer-toggle-attribute` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and suggestion.

const updta_messages = {
	'prefer-toggle-attribute/error':      'Prefer using `Element#toggleAttribute()` to toggle attributes.'
	'prefer-toggle-attribute/suggestion': 'Replace with `Element#toggleAttribute()`.'
}

// UpdtaCall is what getAttributeCall gives.
struct UpdtaCall {
	method    string
	receiver  int
	attribute int
	value     int // -1 for none
	optional  bool
	empty     bool // hasEmptyAttributeValue
}

struct UpdtaCondition {
	negative      bool
	known_non_dom bool
}

fn (mut c Checker) lint_unicorn_prefer_toggle_attribute(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.if_statement, .conditional_expression] {
			continue
		}
		stats.checked++
		findings << c.updta_problem(mut ctx, node) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

fn (mut c Checker) updta_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	consequent := updta_clause_call(t, t.node(node, .consequent)?)?
	alternate := updta_clause_call(t, t.node(node, .alternate)?)?
	// isSupportedTogglePair
	if !((consequent.method == 'setAttribute' && alternate.method == 'removeAttribute')
		|| (consequent.method == 'removeAttribute' && alternate.method == 'setAttribute'))
		|| !c.updta_is_same_attribute(t, consequent, alternate)
		|| unb_has_optional_chain_element(t, consequent.receiver)
		|| unb_has_optional_chain_element(t, alternate.receiver)
		|| c.updta_is_known_non_dom(mut ctx, consequent)
		|| c.updta_is_known_non_dom(mut ctx, alternate) {
		return none
	}
	set_when_true := consequent.method == 'setAttribute'
	set_call := if set_when_true { consequent } else { alternate }
	test := t.node(node, .test)?
	mut without_force := false
	if condition := c.updta_has_attribute_condition(mut ctx, test, set_call, false) {
		if condition.known_non_dom {
			return none
		}
		without_force = set_when_true == condition.negative
	}
	condition_text := if without_force {
		''
	} else {
		c.updta_condition_text(t, tokens, test, !set_when_true)
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-toggle-attribute/error'
	}
	mut preserved := [unb_node_range(t, set_call.receiver), unb_node_range(t, set_call.attribute)]
	if condition_text != '' {
		preserved << unb_node_range(t, test)
	}
	if (condition_text != '' && set_call.optional)
		|| (!set_call.empty && un_static_string_value(t, set_call.value) == none)
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), preserved, false) {
		return finding
	}
	is_expression := t.typ(node) == .conditional_expression
	receiver := c.unb_member_object_text(t, tokens, set_call.receiver, node)
	attribute := c.un_parenthesized_text(t, tokens, set_call.attribute)
	mark := if set_call.optional { '?' } else { '' }
	force := if condition_text != '' { ', ${condition_text}' } else { '' }
	mut text := '${receiver}${mark}.toggleAttribute(${attribute}${force})'
	if !is_expression {
		text += ';'
	}
	if c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), text) {
		text = ';${text}'
	}
	mut fixes := [fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)]
	if is_expression {
		fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	}
	has_fix, fix := c.merge_fixes(fixes) or { return finding }
	if condition_text == '' && set_call.empty && (!is_expression
		|| unc_is_expression_statement(t, t.nodes[node].parent)) {
		return Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'prefer-toggle-attribute/suggestion'
				fix:        fix
			},
		]
	}
}

// updta_condition_text ports getConditionText.
fn (c &Checker) updta_condition_text(t &estree.EsTree, tokens &SourceTokens, node int, negative bool) string {
	if negative {
		if un_is_logic_not(t, node) {
			argument := t.node(node, .argument) or { return '' }
			if tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len == tokens.comments_inside(t.nodes[argument].start,
				t.nodes[argument].end).len {
				return c.updta_condition_text(t, tokens, argument, false)
			}
		}
		return c.unb_negated_expression_text(t, tokens, node)
	}
	return c.undom_force_text(t, tokens, node)
}

// updta_attribute_call ports getAttributeCall: a call of setAttribute(), removeAttribute() or
// hasAttribute() for an attribute that is not a `data-*` one.
fn updta_attribute_call(t &estree.EsTree, from int) ?UpdtaCall {
	node := if un_is_type(t, from, .chain_expression) { t.node(from, .expression)? } else { from }
	if !un_is_method_call(t, node,
		methods:          ['removeAttribute', 'hasAttribute']
		arguments_length: 1
		optional_call:    false
		computed:         false
	) && !un_is_method_call(t, node,
		methods:          ['setAttribute']
		arguments_length: 2
		optional_call:    false
		computed:         false
	) {
		return none
	}
	callee := t.node(node, .callee)?
	arguments := t.list(node, .arguments)?
	if name := un_static_string_value(t, arguments[0]) {
		if uisf_js_lower(name).starts_with('data-') {
			return none
		}
	}
	method := t.string_of(t.node(callee, .property)?, .name)?
	value := if arguments.len > 1 { arguments[1] } else { -1 }
	mut empty := method != 'setAttribute'
	if !empty {
		if text := un_static_string_value(t, value) {
			empty = text == ''
		}
	}
	return UpdtaCall{
		method:    method
		receiver:  t.node(callee, .object)?
		attribute: arguments[0]
		value:     value
		optional:  t.flag(callee, .optional) or { false }
		empty:     empty
	}
}

// updta_clause_call ports getClauseCall: a branch is a statement or an expression.
fn updta_clause_call(t &estree.EsTree, clause int) ?UpdtaCall {
	mut node := un_single_statement(t, clause)
	if un_is_type(t, node, .expression_statement) {
		node = t.node(node, .expression)?
	}
	return updta_attribute_call(t, node)
}

// updta_is_same_attribute ports isSameReceiverAndAttribute.
fn (mut c Checker) updta_is_same_attribute(t &estree.EsTree, a UpdtaCall, b UpdtaCall) bool {
	return a.optional == b.optional && c.unb_is_same_reference(t, a.receiver, b.receiver)
		&& c.unb_is_same_reference(t, a.attribute, b.attribute)
}

// updta_is_known_non_dom ports isKnownNonDomReceiver.
fn (mut c Checker) updta_is_known_non_dom(mut ctx UnCtx, call UpdtaCall) bool {
	return unc_is_node_value_not_dom_node(ctx.t, call.receiver)
		|| c.undom_is_known_non_dom_node(mut ctx, call.receiver)
}

// updta_has_attribute_condition ports getHasAttributeCondition.
fn (mut c Checker) updta_has_attribute_condition(mut ctx UnCtx, node int, expected UpdtaCall, negative bool) ?UpdtaCondition {
	t := ctx.t
	if t.typ(node) == .chain_expression {
		return c.updta_has_attribute_condition(mut ctx, t.node(node, .expression)?, expected,
			negative)
	}
	if un_is_logic_not(t, node) {
		return c.updta_has_attribute_condition(mut ctx, t.node(node, .argument)?, expected,
			!negative)
	}
	call := updta_attribute_call(t, node)?
	if call.method != 'hasAttribute' || !c.updta_is_same_attribute(t, call, expected)
		|| unb_has_optional_chain_element(t, call.receiver) {
		return none
	}
	return UpdtaCondition{
		negative:      negative
		known_non_dom: c.updta_is_known_non_dom(mut ctx, call)
	}
}
