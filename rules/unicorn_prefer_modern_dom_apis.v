module rules

import estree
import time
import tsgo { TypeResponse }

// Port of the `unicorn/prefer-modern-dom-apis` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes and suggestions.

const updma_messages = {
	'replaceChildOrInsertBefore':                'Prefer `{{oldChildNode}}.{{preferredMethod}}({{newChildNode}})` over `{{parentNode}}.{{method}}({{newChildNode}}, {{oldChildNode}})`.'
	'replaceChildOrInsertBeforeSuggestion':      'Switch to `{{oldChildNode}}.{{preferredMethod}}({{newChildNode}})`.'
	'preferParentInsertion':                     'Prefer `.{{preferredMethod}}()` for this `.insertBefore()` call.'
	'preferParentInsertionSuggestion':           'Switch to `.{{preferredMethod}}()`.'
	'insertAdjacentTextOrInsertAdjacentElement': 'Prefer `{{reference}}.{{preferredMethod}}({{content}})` over `{{reference}}.{{method}}({{position}}, {{content}})`.'
	'replaceChildren':                           'Prefer `{{parentNode}}.replaceChildren()` over directly removing `.{{childNodeProperty}}` in a loop.'
}

const updma_position_replacers = {
	'beforebegin': 'before'
	'afterbegin':  'prepend'
	'beforeend':   'append'
	'afterend':    'after'
}

fn (mut c Checker) lint_unicorn_prefer_modern_dom_apis(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) == .call_expression {
			stats.checked++
			if finding := c.updma_two_nodes(mut ctx, node) {
				findings << finding
			} else if finding := c.updma_insert_adjacent(t, tokens, node) {
				findings << finding
			}
		} else if t.typ(node) == .while_statement {
			stats.checked++
			findings << c.updma_remove_loop(mut ctx, node) or { continue }
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// updma_two_nodes is the first listener of CallExpression: replaceChild() and insertBefore().
fn (mut c Checker) updma_two_nodes(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	if !un_is_method_call(t, node,
		methods:          ['replaceChild', 'insertBefore']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	callee := t.node(node, .callee)?
	method := t.string_of(t.node(callee, .property)?, .name)?
	if method == 'insertBefore' {
		if preferred := c.updma_parent_insertion_method(mut ctx, node) {
			return c.updma_parent_insertion(mut ctx, node, preferred)
		}
	}
	arguments := t.list(node, .arguments)?
	parent := t.node(callee, .object)?
	if t.typ(parent) != .identifier
		|| arguments.any(t.typ(it) != .identifier || un_is_undefined(t, it)) {
		return none
	}
	// getReplaceChildOrInsertBeforeProblem
	new_child := t.string_of(arguments[0], .name)?
	old_child := t.string_of(arguments[1], .name)?
	preferred := if method == 'replaceChild' { 'replaceWith' } else { 'before' }
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'replaceChildOrInsertBefore'
		data:       {
			'parentNode':      t.string_of(parent, .name)?
			'method':          method
			'preferredMethod': preferred
			'newChildNode':    new_child
			'oldChildNode':    old_child
		}
	}
	if !unc_is_value_not_usable(t, node)
		|| c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), [
			unb_node_range(t, arguments[0]),
			unb_node_range(t, arguments[1]),
		], false) {
		return finding
	}
	fix := fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${old_child}.${preferred}(${new_child})')
	if method == 'replaceChild' {
		return Finding{
			...finding
			has_fix: true
			fix:     fix
		}
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'replaceChildOrInsertBeforeSuggestion'
				data:       finding.data
				fix:        fix
			},
		]
	}
}

// updma_parent_insertion_method ports getParentInsertionMethod.
fn (mut c Checker) updma_parent_insertion_method(mut ctx UnCtx, node int) ?string {
	t := ctx.t
	reference := unb_unwrap_ts(t, (t.list(node, .arguments)?)[1])
	if c.unb_is_null_literal(t, reference) {
		return 'append'
	}
	if initializer := c.un_const_initializer(ctx.root, t, reference) {
		if c.unb_is_null_literal(t, unb_unwrap_ts(t, initializer)) {
			return 'append'
		}
	}
	parent := t.node(t.node(node, .callee)?, .object)?
	if !un_is_member(t, reference) || c.undom_static_property_name(t, reference)? != 'firstChild'
		|| unuu_contains_optional_chain(t, reference) {
		return none
	}
	object := t.node(reference, .object)?
	if !c.unb_is_same_reference(t, parent, object) || unb_has_possible_side_effect(t, parent)
		|| unb_has_possible_side_effect(t, object) {
		return none
	}
	return 'prepend'
}

// updma_parent_insertion ports getParentInsertionProblem.
fn (mut c Checker) updma_parent_insertion(mut ctx UnCtx, node int, preferred string) ?Finding {
	t := ctx.t
	callee := t.node(node, .callee)?
	parent := t.node(callee, .object)?
	arguments := t.list(node, .arguments)?
	if unc_is_node_value_not_dom_node(t, unb_unwrap_ts(t, parent))
		|| unc_is_node_value_not_dom_node(t, unb_unwrap_ts(t, arguments[0]))
		|| unuu_contains_optional_chain(t, parent) {
		return none
	}
	if typ := c.un_ts_type(&ctx, parent) {
		if !unc_is_unknown_type(typ) && !(c.updma_has_method(typ, preferred) or { true }) {
			return none
		}
	}
	data := {
		'preferredMethod': preferred
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'preferParentInsertion'
		data:       data
	}
	if !unc_is_value_not_usable(t, node) || unb_has_type_arguments(t, node) {
		return finding
	}
	removed := c.unb_argument_removal_range(t, ctx.tokens, arguments[1]) or { return finding }
	// A trailing comment can describe the removed reference even when it is outside the edit range.
	if un_has_comment_in_range(ctx.tokens, removed.start, t.nodes[node].end - 1) {
		return finding
	}
	property := t.node(callee, .property)?
	has_fix, fix := c.merge_fixes([
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, preferred),
		fix_remove_range(removed.start, removed.end),
	]) or { return finding }
	if !has_fix {
		return finding
	}
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'preferParentInsertionSuggestion'
				data:       data
				fix:        fix
			},
		]
	}
}

// updma_has_method: the property of the type has call signatures.
fn (mut c Checker) updma_has_method(typ TypeResponse, name string) !bool {
	symbol := c.property(typ, name)!
	if symbol.is_null() {
		return false
	}
	return c.signatures_of(c.symbol_type(symbol.id)!, signature_kind_call)!.len > 0
}

// updma_insert_adjacent is the second listener of CallExpression: insertAdjacentText() and
// insertAdjacentElement().
fn (c &Checker) updma_insert_adjacent(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	if !un_is_method_call(t, node,
		methods:          ['insertAdjacentText', 'insertAdjacentElement']
		arguments_length: 2
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	arguments := t.list(node, .arguments)?
	callee := t.node(node, .callee)?
	object := t.node(callee, .object)?
	position := un_static_string_value(t, arguments[0])?
	content_node := arguments[1]
	if (t.typ(content_node) !in [.literal, .identifier]
		&& un_static_string_value(t, content_node) == none) || t.typ(object) != .identifier {
		return none
	}
	preferred := updma_position_replacers[position] or { return none }
	method := t.string_of(t.node(callee, .property)?, .name)?
	content := c.un_text(t, content_node)
	reference := c.un_text(t, object)
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'insertAdjacentTextOrInsertAdjacentElement'
		data:       {
			'reference':       reference
			'method':          method
			'preferredMethod': preferred
			'position':        c.un_text(t, arguments[0])
			'content':         content
		}
		// `insertAdjacentElement()` returns the inserted element, the preferred methods `undefined`.
		has_fix:    !(method == 'insertAdjacentElement' && !unc_is_value_not_usable(t, node))
			&& !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
				unb_node_range(t, object),
				unb_node_range(t, content_node),
			], false)
		fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${reference}.${preferred}(${content})')
	}
}

// updma_remove_loop ports getReplaceChildrenProblem: `while (node.firstChild) node.firstChild.remove()`.
fn (mut c Checker) updma_remove_loop(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	child := t.node(node, .test)?
	if !undom_is_first_or_last_child(t, child) {
		return none
	}
	expression := unim_only_expression(t, t.node(node, .body)?)
	if !un_is_method_call(t, expression,
		methods:          ['remove']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) || !c.unb_is_same_reference(t, child, t.node(t.node(expression, .callee)?, .object)?) {
		return none
	}
	parent := t.node(child, .object)?
	if unc_is_node_value_not_dom_node(t, parent) || unuu_contains_optional_chain(t, parent)
		|| !c.undom_should_report_receiver(mut ctx, parent, false) {
		return none
	}
	text := c.undom_parent_text(t, ctx.tokens, parent, node)
	start := t.nodes[node].start
	separator := if c.unb_needs_semicolon(t, ctx.tokens, ctx.tokens.before(start, false), text) {
		';'
	} else {
		''
	}
	return Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'replaceChildren'
		data:       {
			'childNodeProperty': t.string_of(t.node(child, .property)?, .name)?
			'parentNode':        text
		}
		has_fix:    !c.unb_would_remove_comments(ctx.tokens, unb_node_range(t, node), [unb_node_range(t, parent)], false)
		fix:        fix_replace_range(start, t.nodes[node].end, '${separator}${text}.replaceChildren();')
	}
}
