module rules

import estree
import time

// Port of the `unicorn/prefer-dom-node-replace-children` rule of eslint-plugin-unicorn 81.0.2 (it has
// no options), with its fixes and suggestion.

const updnc_messages = {
	'prefer-dom-node-replace-children':                            'Prefer `{{replacement}}` over manually emptying DOM children.'
	'prefer-dom-node-replace-children/replace-and-add':            'Prefer one `.replaceChildren(…)` call over emptying and then adding DOM children.'
	'prefer-dom-node-replace-children/replace-and-add-suggestion': 'Replace the two calls with one `.replaceChildren(…)` call.'
}

const updnc_html_namespace = 'http://www.w3.org/1999/xhtml'
const updnc_global_objects = ['frames', 'globalThis', 'parent', 'self', 'top', 'window']

fn (mut c Checker) lint_unicorn_prefer_dom_node_replace_children(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.assignment_expression {
				stats.checked++
				findings << c.updnc_inner_html(mut ctx, node) or { continue }
			}
			.call_expression {
				stats.checked++
				findings << c.updnc_replace_and_add(mut ctx, node) or { continue }
			}
			.while_statement {
				stats.checked++
				findings << c.updnc_remove_loop(mut ctx, node) or { continue }
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// updnc_scope_string ports getStaticStringValueFromScope.
fn (mut c Checker) updnc_scope_string(ctx &UnCtx, from int) ?string {
	node := unb_unwrap_ts(ctx.t, from)
	if value := un_static_string_value(ctx.t, node) {
		return value
	}
	result := c.unb_static_value_if_no_side_effects(ctx.root, ctx.t, node)?
	if result.value.kind != .string_ {
		return none
	}
	return js_any_string_value(result.value)
}

// updnc_is_static_call ports isStaticMethodCall.
fn (mut c Checker) updnc_is_static_call(t &estree.EsTree, node int, method string, minimum int, maximum int) bool {
	if !un_is_call(t, node, minimum_arguments: minimum, maximum_arguments: maximum, optional: false) {
		return false
	}
	callee := t.node(node, .callee) or { return false }
	return un_is_member(t, callee, optional: false)
		&& c.undom_static_property_name(t, callee) or { '' } == method
}

// updnc_is_global_document ports isGlobalDocument.
fn (mut c Checker) updnc_is_global_document(root C.vt_node, t &estree.EsTree, from int, mut visited map[int]bool) bool {
	node := unb_unwrap_ts(t, from)
	if initializer := c.un_const_initializer(root, t, node) {
		if !visited[initializer] {
			visited[initializer] = true
			return c.updnc_is_global_document(root, t, initializer, mut visited)
		}
	}
	if t.typ(node) == .identifier && t.string_of(node, .name) or { '' } == 'document' {
		return c.unb_is_global_identifier(root, t, node)
	}
	if !un_is_member(t, node, optional: false)
		|| c.undom_static_property_name(t, node) or { '' } != 'document' {
		return false
	}
	object := t.node(node, .object) or { return false }
	return t.typ(object) == .identifier
		&& t.string_of(object, .name) or { '' } in updnc_global_objects
		&& c.unb_is_global_identifier(root, t, object)
}

fn updnc_document_hook(mut c Checker, t &estree.EsTree, node int, _o &UnbTypeOptions, mut ctx UnbTypeContext, mut _visited map[int]bool) bool {
	mut visited := map[int]bool{}
	return c.updnc_is_global_document(ctx.root, t, node, mut visited)
}

// updnc_is_document_receiver ports isDocumentReceiver.
fn (mut c Checker) updnc_is_document_receiver(mut ctx UnCtx, node int) bool {
	return c.unb_is_target(ctx.t, node, UnbTypeOptions{
		family:                      .builtin
		check_class_syntax:          true
		treat_mixed_union_as_target: true
		target_type_names:           ['Document', 'HTMLDocument', 'XMLDocument']
		target_node_hook:            updnc_document_hook
	}, mut ctx.types)
}

// updnc_may_create_template ports mayCreateHtmlTemplateElement.
fn (mut c Checker) updnc_may_create_template(ctx &UnCtx, from int, mut visited map[int]bool) bool {
	t := ctx.t
	node := unb_unwrap_ts(t, from)
	if initializer := c.un_const_initializer(ctx.root, t, node) {
		if !visited[initializer] {
			visited[initializer] = true
			return c.updnc_may_create_template(ctx, initializer, mut visited)
		}
	}
	if c.updnc_is_static_call(t, node, 'createElement', 1, 2) {
		tag := (t.list(node, .arguments) or { return false })[0]
		if name := c.updnc_scope_string(ctx, tag) {
			return uisf_js_lower(name) == 'template'
		}
		mut seen := map[int]bool{}
		return c.unb_has_potentially_mutable_member_access(ctx.root, t, tag, mut seen)
	}
	if !c.updnc_is_static_call(t, node, 'createElementNS', 2, 3) {
		return false
	}
	arguments := t.list(node, .arguments) or { return false }
	if uisf_js_lower(c.updnc_scope_string(ctx, arguments[1]) or { return false }) != 'template' {
		return false
	}
	// isUnknownOrHtmlNamespace
	namespace := unb_unwrap_ts(t, arguments[0])
	if value := un_static_string_value(t, namespace) {
		return value == updnc_html_namespace
	}
	result := c.unb_static_value_if_no_side_effects(ctx.root, t, namespace) or { return true }
	return result.value.kind == .string_
		&& js_any_string_value(result.value) or { '' } == updnc_html_namespace
}

// updnc_skips_parent ports shouldSkipParentNode.
fn (mut c Checker) updnc_skips_parent(mut ctx UnCtx, parent int, inner_html bool) bool {
	return unc_is_node_value_not_dom_node(ctx.t, parent)
		|| c.unb_is_known_non_target(ctx.t, parent, UnbTypeOptions{
			...unc_dom_node_options()
			allow_nullish_in_mixed_union:    true
			treat_mixed_union_as_non_target: true
		}, mut ctx.types) || unuu_contains_optional_chain(ctx.t, parent)
		|| !c.undom_should_report_receiver(mut ctx, parent, inner_html)
}

// updnc_finding is the report of the two ways of emptying a node by hand; `statement` is what the
// fix replaces.
fn (c &Checker) updnc_finding(t &estree.EsTree, tokens &SourceTokens, node int, statement int, parent int, fixable bool) Finding {
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-dom-node-replace-children'
		data:       {
			'replacement': '${c.undom_parent_text(t, tokens, parent, -1)}.replaceChildren()'
		}
	}
	if !fixable
		|| c.unb_would_remove_comments(tokens, unb_node_range(t, statement), [unb_node_range(t, parent)], false) {
		return finding
	}
	start := t.nodes[statement].start
	text := c.undom_parent_text(t, tokens, parent, statement)
	separator := if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), text) {
		';'
	} else {
		''
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix_replace_range(start, t.nodes[statement].end, '${separator}${text}.replaceChildren();')
	}
}

// updnc_inner_html ports getInnerHTMLProblem: `node.innerHTML = ''`.
fn (mut c Checker) updnc_inner_html(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	left := t.node(node, .left)?
	if t.string_of(node, .operator)? != '=' || !un_is_member(t, left)
		|| c.undom_static_property_name(t, left)? != 'innerHTML' {
		return none
	}
	if un_static_string_value(t, unb_unwrap_ts(t, t.node(node, .right)?))? != '' {
		return none
	}
	parent := t.node(left, .object)?
	mut documents := map[int]bool{}
	mut templates := map[int]bool{}
	if c.updnc_skips_parent(mut ctx, parent, true)
		|| c.updnc_is_global_document(ctx.root, t, parent, mut documents)
		|| c.updnc_may_create_template(&ctx, parent, mut templates)
		|| c.undom_may_be_template_element(mut ctx, parent) {
		return none
	}
	statement := t.nodes[node].parent
	return c.updnc_finding(t, ctx.tokens, t.node(left, .property)?, statement, parent, un_is_type(t,
		statement, .expression_statement) && unc_is_value_not_usable(t, node))
}

// updnc_remove_loop ports getRemoveChildLoopProblem:
// `while (node.firstChild) node.removeChild(node.firstChild)`.
fn (mut c Checker) updnc_remove_loop(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	child := t.node(node, .test)?
	if !undom_is_first_or_last_child(t, child) {
		return none
	}
	expression := unim_only_expression(t, t.node(node, .body)?)
	if !un_is_method_call(t, expression,
		methods:          ['removeChild']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	parent := t.node(child, .object)?
	receiver := t.node(t.node(expression, .callee)?, .object)?
	if !c.unb_is_same_reference(t, parent, receiver)
		|| !c.unb_is_same_reference(t, child, (t.list(expression, .arguments)?)[0])
		|| c.updnc_skips_parent(mut ctx, parent, false) {
		return none
	}
	return c.updnc_finding(t, ctx.tokens, node, node, parent, true)
}

// updnc_is_safe_argument ports isSafeReplaceChildrenArgument.
fn updnc_is_safe_argument(t &estree.EsTree, from int) bool {
	node := unb_unwrap_ts(t, from)
	return (t.typ(node) == .literal && t.get(node, .regex) !is estree.RegexInfo)
		|| (t.typ(node) == .template_literal && (t.list(node, .expressions) or { []int{} }).len == 0)
}

// updnc_replace_and_add ports getReplaceAndAddProblem: `node.replaceChildren(); node.append(…)`.
fn (mut c Checker) updnc_replace_and_add(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	statement := t.nodes[node].parent
	if !un_is_method_call(t, node,
		methods:          ['replaceChildren']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) || !un_is_type(t, statement, .expression_statement) {
		return none
	}
	next := unc_next_node(t, statement)
	if !un_is_type(t, next, .expression_statement) {
		return none
	}
	add_call := t.node(next, .expression)?
	if !un_is_method_call(t, add_call,
		methods:           ['append', 'prepend']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) {
		return none
	}
	parent := t.node(t.node(node, .callee)?, .object)?
	add_callee := t.node(add_call, .callee)?
	if !c.unb_is_same_reference(t, parent, t.node(add_callee, .object)?)
		|| c.updnc_skips_parent(mut ctx, parent, false) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-dom-node-replace-children/replace-and-add'
	}
	if c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, statement), [], false) {
		return finding
	}
	property := t.node(add_callee, .property)?
	has_fix, fix := c.merge_fixes([
		c.updnc_remove_statement_before(t, ctx.tokens, statement, next),
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'replaceChildren'),
	]) or { return finding }
	if !has_fix {
		return finding
	}
	if (t.list(add_call, .arguments)?).any(!updnc_is_safe_argument(t, it))
		|| unb_has_side_effect(t, parent, true) || c.updnc_is_document_receiver(mut ctx, parent) {
		return Finding{
			...finding
			suggestions: [
				Suggestion{
					message_id: 'prefer-dom-node-replace-children/replace-and-add-suggestion'
					fix:        fix
				},
			]
		}
	}
	return Finding{
		...finding
		has_fix: true
		fix:     fix
	}
}

// updnc_remove_statement_before ports removeStatementBefore.
fn (c &Checker) updnc_remove_statement_before(t &estree.EsTree, tokens &SourceTokens, statement int, next int) Fix {
	start := t.nodes[statement].start
	next_start := t.nodes[next].start
	if js_trim(c.src[t.nodes[statement].end..next_start]) != '' {
		return c.unc_remove_statement(t, tokens, statement, statement, false)
	}
	return if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), c.un_text(t, next)) {
		fix_replace_range(start, next_start, ';')
	} else {
		fix_remove_range(start, next_start)
	}
}
