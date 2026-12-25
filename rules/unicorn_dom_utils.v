module rules

import estree
import tsgo { SignatureResponse, TypeResponse, handle_index, handle_path }

// The helpers of eslint-plugin-unicorn 81.0.2 that only the rules of the DOM use
// (utils/is-dom-node.js, utils/should-report-replace-children-receiver.js), and what several of
// those rules have in common.

// undom_is_known_non_dom_node ports isKnownNonDomNode(node, context).
fn (mut c Checker) undom_is_known_non_dom_node(mut ctx UnCtx, node int) bool {
	return c.unb_is_known_non_target(ctx.t, node, unc_dom_node_options(), mut ctx.types)
}

// undom_static_property_name ports getStaticPropertyName of utils/member-expression.js for a
// member expression: none for a private name, or for a computed key with side effects.
fn (mut c Checker) undom_static_property_name(t &estree.EsTree, node int) ?string {
	if node < 0 || t.typ(node) != .member_expression {
		return none
	}
	property := t.node(node, .property)?
	if t.flag(node, .computed) or { false } {
		if unb_has_possible_side_effect(t, property) {
			return none
		}
	} else if t.typ(property) == .private_identifier {
		return none
	}
	return c.un_static_property_name(t, node)
}

// undom_is_document_object: `document`, `globalThis.document` or `window.document`.
fn undom_is_document_object(t &estree.EsTree, node int) bool {
	return (un_is_type(t, node, .identifier) && t.string_of(node, .name) or { '' } == 'document')
		|| un_is_member(t, node, objects: ['globalThis', 'window'], properties: ['document'])
}

// undom_is_first_or_last_child: `node.firstChild` or `node.lastChild`.
fn undom_is_first_or_last_child(t &estree.EsTree, node int) bool {
	return un_is_member(t, node, properties: ['firstChild', 'lastChild'], optional: false)
}

// undom_quote_of is the quote of a string literal, `'` for any other node (the default of
// escapeString).
fn undom_quote_of(t &estree.EsTree, node int) string {
	return if un_is_string_literal(t, node) { un_raw(t, node)[..1] } else { "'" }
}

// ---- utils/should-report-replace-children-receiver.js

// `Window` does not implement `ParentNode`.
const undom_non_parent_node_types = ['Attr', 'CDATASection', 'CharacterData', 'ChildNode', 'Comment',
	'DocumentType', 'Node', 'Text', 'Window', 'WindowProxy']
const undom_non_inner_html_parent_types = ['Attr', 'CDATASection', 'CharacterData', 'ChildNode',
	'Comment', 'DocumentType', 'Node', 'Text', 'Window', 'WindowProxy', 'Document', 'DocumentFragment',
	'ParentNode']

// undom_is_window_global ports isWindowGlobal, an isNonTargetNode.
fn undom_is_window_global(mut c Checker, t &estree.EsTree, node int, mut ctx UnbTypeContext) bool {
	return t.typ(node) == .identifier
		&& t.string_of(node, .name) or { '' } in ['globalThis', 'self', 'window']
		&& c.unb_is_global_identifier(ctx.root, t, node)
}

// undom_receiver_options are the options of isKnownNonReplaceChildrenReceiver and, with
// `inner_html`, of isKnownNonInnerHtmlReplaceChildrenReceiver, with receiverSyntaxOptions.
fn undom_receiver_options(inner_html bool) UnbTypeOptions {
	return UnbTypeOptions{
		family:                          .builtin
		check_class_syntax:              true
		allow_nullish_in_mixed_union:    true
		treat_mixed_union_as_non_target: true
		target_type_names:               if inner_html {
			['Element', 'HTMLElement', 'SVGElement', 'ShadowRoot']
		} else {
			['Document', 'DocumentFragment', 'Element', 'HTMLDocument', 'HTMLElement', 'ParentNode',
				'SVGElement', 'ShadowRoot']
		}
		non_target_type_names:           if inner_html {
			undom_non_inner_html_parent_types
		} else {
			undom_non_parent_node_types
		}
		non_target_node_hook:            undom_is_window_global
	}
}

// undom_is_unknown_or_all_unknown ports isUnknownOrAllUnknownTypes.
fn (mut c Checker) undom_is_unknown_or_all_unknown(typ TypeResponse, depth int) !bool {
	if unc_is_unknown_type(typ) {
		return true
	}
	if depth > 50 {
		return false
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		for part in c.members_of(typ)! {
			if !c.undom_is_unknown_or_all_unknown(part, depth + 1)! {
				return false
			}
		}
		return true
	}
	constraint := c.base_constraint(typ)!
	return !constraint.is_null() && constraint.id != typ.id
		&& c.undom_is_unknown_or_all_unknown(constraint, depth + 1)!
}

// undom_accepts_no_arguments: `signature.minArgumentCount === 0`, no parameter is required.
fn (mut c Checker) undom_accepts_no_arguments(signature SignatureResponse) !bool {
	params := c.signature_parameters(signature)!
	last := params.len - 1
	for i, param in params {
		if i == last && signature.flags & signature_flag_has_rest_parameter != 0 {
			continue
		}
		if param.value_declaration == '' {
			return false
		}
		tree := c.declaration_ast(handle_path(param.value_declaration))!
		index := handle_index(param.value_declaration)
		if tree.node_child(index, 'questionToken') == 0 && tree.node_child(index, 'initializer') == 0 {
			return false
		}
	}
	return true
}

// undom_has_zero_argument_replace_children ports hasZeroArgumentReplaceChildrenCallSignature.
fn (mut c Checker) undom_has_zero_argument_replace_children(typ TypeResponse) !bool {
	symbol := c.property(typ, 'replaceChildren')!
	if symbol.is_null() {
		return false
	}
	for signature in c.signatures_of(c.symbol_type(symbol.id)!, signature_kind_call)! {
		if c.undom_accepts_no_arguments(signature)! {
			return true
		}
	}
	return false
}

// undom_is_compatible_receiver: the type has a replaceChildren without required parameters and, with
// `inner_html`, an innerHTML.
fn (mut c Checker) undom_is_compatible_receiver(typ TypeResponse, inner_html bool) !bool {
	return c.undom_has_zero_argument_replace_children(typ)!
		&& (!inner_html || !c.property(typ, 'innerHTML')!.is_null())
}

// undom_reports_receiver_type ports shouldReportReplaceChildrenReceiverType.
fn (mut c Checker) undom_reports_receiver_type(from TypeResponse, inner_html bool, depth int) !bool {
	if depth > 50 {
		return error('a type without end')
	}
	typ := c.unc_non_nullable_type(from)!
	if unc_is_unknown_type(typ) {
		return true
	}
	if typ.flags & type_flag_union != 0 {
		for part in c.members_of(typ)! {
			if !c.undom_reports_receiver_type(part, inner_html, depth + 1)! {
				return false
			}
		}
		return true
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.undom_reports_receiver_type(constraint, inner_html, depth + 1)!
	}
	non_targets := if inner_html {
		undom_non_inner_html_parent_types
	} else {
		undom_non_parent_node_types
	}
	if c.unb_type_symbol(typ)!.name in non_targets {
		return false
	}
	if c.undom_is_compatible_receiver(typ, inner_html)! {
		return true
	}
	if typ.flags & type_flag_intersection != 0 {
		for part in c.members_of(typ)! {
			if c.undom_reports_receiver_type(part, inner_html, depth + 1)! {
				return true
			}
		}
	}
	return false
}

// undom_should_report_receiver ports shouldReportReplaceChildrenReceiver.
fn (mut c Checker) undom_should_report_receiver(mut ctx UnCtx, node int, inner_html bool) bool {
	from_syntax := !c.unb_is_known_non_target(ctx.t, node, undom_receiver_options(inner_html), mut
		ctx.types)
	typ := c.un_ts_type(&ctx, node) or { return from_syntax }
	if !from_syntax && c.undom_is_unknown_or_all_unknown(typ, 0) or { return from_syntax } {
		return false
	}
	return c.undom_reports_receiver_type(typ, inner_html, 0) or { from_syntax }
}

// undom_may_be_template_type ports mayBeHtmlTemplateElementType.
fn (mut c Checker) undom_may_be_template_type(typ TypeResponse, depth int) !bool {
	if depth > 50 || unc_is_unknown_type(typ) {
		return false
	}
	if typ.flags & (type_flag_union | type_flag_intersection) != 0 {
		for part in c.members_of(typ)! {
			if c.undom_may_be_template_type(part, depth + 1)! {
				return true
			}
		}
		return false
	}
	constraint := c.base_constraint(typ)!
	if !constraint.is_null() && constraint.id != typ.id {
		return c.undom_may_be_template_type(constraint, depth + 1)!
	}
	if c.unb_type_symbol(typ)!.name == 'HTMLTemplateElement' {
		return true
	}
	for base in c.unb_ts_base_types(typ)! {
		if c.undom_may_be_template_type(base, depth + 1)! {
			return true
		}
	}
	return false
}

// undom_may_be_template_element ports mayBeHtmlTemplateElement.
fn (mut c Checker) undom_may_be_template_element(mut ctx UnCtx, node int) bool {
	if c.unb_is_target(ctx.t, node, UnbTypeOptions{
		family:                       .builtin
		check_class_syntax:           true
		allow_nullish_in_mixed_union: true
		treat_mixed_union_as_target:  true
		target_type_names:            ['HTMLTemplateElement']
	}, mut ctx.types)
	{
		return true
	}
	typ := c.un_ts_type(&ctx, node) or { return false }
	return c.undom_may_be_template_type(typ, 0) or { false }
}

// undom_parent_text is the receiver of `parentNode.replaceChildren()` in the message and the fix: the text of
// the parent, in parentheses when a member access needs them where `replacement` is.
fn (c &Checker) undom_parent_text(t &estree.EsTree, tokens &SourceTokens, parent int, replacement int) string {
	text := c.un_text(t, parent)
	return if t.typ(parent) != .super
		&& c.unb_member_object_needs_parens(t, tokens, parent, replacement) {
		'(${text})'
	} else {
		text
	}
}

// undom_outer_first puts the problems that start at the same place in the order ESLint gives them,
// the outer node first: the ESTree has the calls and members of a chain from the inside out. For
// rules that report the nodes they visit.
fn undom_outer_first(findings []Finding) []Finding {
	mut order := []int{len: findings.len, init: index}
	order.sort_with_compare(fn [findings] (a &int, b &int) int {
		x := findings[*a].stmt
		y := findings[*b].stmt
		if x.start_byte != y.start_byte {
			return if x.start_byte < y.start_byte { -1 } else { 1 }
		}
		if x.end_byte != y.end_byte {
			return if x.end_byte > y.end_byte { -1 } else { 1 }
		}
		return *a - *b
	})
	return order.map(findings[it])
}

// undom_cooked is `quasi.value.cooked` of a template element, '' when it has none.
fn undom_cooked(t &estree.EsTree, quasi int) string {
	value := t.get(quasi, .value)
	return if value is estree.TemplateValue && value.has_cooked { value.cooked } else { '' }
}

fn undom_template_raw(t &estree.EsTree, quasi int) string {
	value := t.get(quasi, .value)
	return if value is estree.TemplateValue { value.raw } else { '' }
}

// undom_is_word is `\w` of a regular expression.
fn undom_is_word(ch rune) bool {
	return (ch >= `a` && ch <= `z`) || (ch >= `A` && ch <= `Z`) || (ch >= `0` && ch <= `9`) || ch == `_`
}

// undom_is_simple_identifier is `/^-?[A-Z_a-z][\w-]*$/u`.
fn undom_is_simple_identifier(value string) bool {
	text := if value.starts_with('-') { value[1..] } else { value }
	return text != '' && undom_is_word(rune(text[0])) && !(text[0] >= `0` && text[0] <= `9`)
		&& text.bytes().all(it == `-` || undom_is_word(rune(it)))
}

// undom_force_text is the positive half of getConditionText of prefer-toggle-attribute.js and
// prefer-classlist-toggle.js: a condition as an argument, a sequence in parentheses.
fn (c &Checker) undom_force_text(t &estree.EsTree, tokens &SourceTokens, node int) string {
	text := c.un_parenthesized_text(t, tokens, node)
	return if t.typ(node) == .sequence_expression && !c.un_is_parenthesized(t, tokens, node) {
		'(${text})'
	} else {
		text
	}
}
