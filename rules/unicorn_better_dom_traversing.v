module rules

import estree
import time

// Port of the `unicorn/better-dom-traversing` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const ubdt_messages = {
	'first-child':                     'Prefer `.firstChild` over `.childNodes[0]`.'
	'first-element-child':             'Prefer `.firstElementChild` over `.children[0]`.'
	'query-selector':                  'Consider `.querySelector()` over positional child traversal.'
	'closest':                         'Consider `.closest()` over chaining `.parentElement`.'
	'merge-query-selector':            'Consider merging chained `.querySelector()` calls.'
	'suggestion-first-child':          'Switch to `.firstChild`.'
	'suggestion-first-element-child':  'Switch to `.firstElementChild`.'
	'suggestion-merge-query-selector': 'Merge the `.querySelector()` calls.'
}

fn (mut c Checker) lint_unicorn_better_dom_traversing(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		match t.typ(node) {
			.member_expression {
				stats.checked++
				if finding := c.ubdt_indexed_access(mut ctx, node) {
					findings << finding
				} else if ubdt_is_parent_element(t, node)
					&& ubdt_is_parent_element(t, t.node(node, .object) or { -1 })
					&& !(ubdt_is_parent_element(t, t.nodes[node].parent)
						&& t.node(t.nodes[node].parent, .object) or { -1 } == node)
					&& !c.ubdt_is_known_non_dom_receiver(mut ctx, ubdt_parent_element_root(t, node)) {
					findings << Finding{
						stmt:       c.es_tree_position(t, node)
						message_id: 'closest'
					}
				}
			}
			.call_expression {
				stats.checked++
				if !ubdt_is_query_selector_call(t, node)
					|| ubdt_is_followed_by_static_call(t, node)
					|| ubdt_is_part_of_chain(t, node) {
					continue
				}
				findings << c.ubdt_chained_calls(mut ctx, node) or { continue }
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// ubdt_is_known_non_dom_receiver ports isKnownNonDomReceiver.
fn (mut c Checker) ubdt_is_known_non_dom_receiver(mut ctx UnCtx, node int) bool {
	if unc_is_node_value_not_dom_node(ctx.t, node) {
		return true
	}
	options := if c.scope_setup.type_information {
		UnbTypeOptions{
			...unc_dom_node_options()
			use_type_information_only: true
		}
	} else {
		UnbTypeOptions{
			...unc_dom_node_options()
			non_target_node_hook:                  ubdt_is_non_target_node
			require_single_local_type_declaration: true
			require_stable_jsdoc_bindings:         true
		}
	}
	return c.unb_is_known_non_target(ctx.t, node, options, mut ctx.types)
}

fn ubdt_is_non_target_node(mut _c Checker, t &estree.EsTree, node int, mut _ctx UnbTypeContext) bool {
	return unc_is_node_value_not_dom_node(t, node)
}

fn ubdt_is_collection(t &estree.EsTree, node int, property string) bool {
	return un_is_member(t, node, properties: [property], optional: false, computed: false)
}

// ubdt_is_props_children ports isPropertiesChildrenMemberExpression: `props.children`.
fn ubdt_is_props_children(t &estree.EsTree, node int) bool {
	if !ubdt_is_collection(t, node, 'children') {
		return false
	}
	object := t.node(node, .object) or { return false }
	return (t.typ(object) == .identifier && t.string_of(object, .name) or { '' } == 'props')
		|| ubdt_is_collection(t, object, 'props')
}

// ubdt_index ports isNumericIndexMemberExpression: the index of `node[0]`, none for any other node.
fn ubdt_index(t &estree.EsTree, node int) ?f64 {
	if !un_is_member(t, node, optional: false, computed: true) {
		return none
	}
	property := t.node(node, .property)?
	if t.typ(property) != .literal {
		return none
	}
	value := t.get(property, .value)
	if value is f64 && value >= 0 && value <= 9007199254740991 && value == f64(i64(value)) {
		return value
	}
	return none
}

// ubdt_indexed_access is the first listener of MemberExpression: `element.children[0]`.
fn (mut c Checker) ubdt_indexed_access(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	index := ubdt_index(t, node)?
	object := t.node(node, .object)?
	is_child_nodes := ubdt_is_collection(t, object, 'childNodes')
	if !is_child_nodes && !ubdt_is_collection(t, object, 'children') {
		return none
	}
	parent := t.nodes[node].parent
	// Writing to the indexed access is not a traversal.
	if unb_is_left_hand_side(t, node) || ubdt_is_props_children(t, object)
		|| (ubdt_is_collection(t, parent, 'children') && t.node(parent, .object) or { -1 } == node
			&& ubdt_index(t, t.nodes[parent].parent) != none)
		|| c.ubdt_is_known_non_dom_receiver(mut ctx, t.node(object, .object)?) {
		return none
	}
	// Native DOM collections are `HTMLCollection` or `NodeList`.
	if typ := c.un_ts_type(&ctx, object) {
		if c.is_array(typ) or { false } || c.is_tuple(typ) or { false } {
			return none
		}
	}
	if index != 0 {
		if is_child_nodes {
			return none
		}
		return Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'query-selector'
		}
	}
	id := if is_child_nodes { 'first-child' } else { 'first-element-child' }
	mut finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: id
	}
	if ctx.tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0 {
		return finding
	}
	// The name of the property and the `[index]` change on their own, so the parentheses around the
	// collection (`(element.childNodes)[0]`) stay.
	property := t.node(object, .property)?
	_, object_end := c.un_parenthesized_range(t, ctx.tokens, object)
	replacement := if is_child_nodes { 'firstChild' } else { 'firstElementChild' }
	has_fix, fix := c.merge_fixes([
		fix_replace_range(t.nodes[property].start, t.nodes[property].end, replacement),
		fix_remove_range(object_end, t.nodes[node].end),
	]) or { return finding }
	if has_fix {
		finding = Finding{
			...finding
			suggestions: [Suggestion{
				message_id: 'suggestion-${id}'
				fix:        fix
			}]
		}
	}
	return finding
}

fn ubdt_is_parent_element(t &estree.EsTree, node int) bool {
	return un_is_member(t, node, properties: ['parentElement'], optional: false, computed: false)
}

// ubdt_parent_element_root ports getParentElementChainRoot.
fn ubdt_parent_element_root(t &estree.EsTree, from int) int {
	mut node := from
	for ubdt_is_parent_element(t, node) {
		node = t.node(node, .object) or { return node }
	}
	return node
}

fn ubdt_is_query_selector_call(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		methods:          ['querySelector']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

// ubdt_selector is the static selector of a querySelector call.
fn ubdt_selector(t &estree.EsTree, call int) ?string {
	arguments := t.list(call, .arguments)?
	return un_static_string_value(t, arguments[0] or { return none })
}

// ubdt_is_followed_by_static_call ports isFollowedByStaticQuerySelectorCall.
fn ubdt_is_followed_by_static_call(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if !un_is_type(t, parent, .member_expression) || t.node(parent, .object) or { -1 } != node {
		return false
	}
	call := t.nodes[parent].parent
	return ubdt_is_query_selector_call(t, call) && t.node(call, .callee) or { -1 } == parent
		&& ubdt_selector(t, call) != none
}

// ubdt_is_part_of_chain ports isPartOfChainExpression.
fn ubdt_is_part_of_chain(t &estree.EsTree, from int) bool {
	mut node := from
	for {
		parent := t.nodes[node].parent
		if (un_is_type(t, parent, .member_expression) && t.node(parent, .object) or { -1 } == node)
			|| (un_is_type(t, parent, .call_expression)
				&& t.node(parent, .callee) or { -1 } == node) {
			node = parent
			continue
		}
		return un_is_type(t, parent, .chain_expression)
	}
	return false
}

// ubdt_chained_calls is the listener of CallExpression: getQuerySelectorChain and
// getMergeQuerySelectorSuggestion.
fn (mut c Checker) ubdt_chained_calls(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	mut chain_root := node
	mut selectors := []string{}
	mut quote_node := -1
	for ubdt_is_query_selector_call(t, chain_root) {
		selectors.prepend(ubdt_selector(t, chain_root) or { break })
		quote_node = (t.list(chain_root, .arguments)?)[0]
		chain_root = t.node(t.node(chain_root, .callee)?, .object)?
	}
	if selectors.len < 2 || t.typ(chain_root) == .chain_expression
		|| c.ubdt_is_known_non_dom_receiver(mut ctx, chain_root) {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'merge-query-selector'
	}
	if ctx.tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0
		|| selectors.any(it.contains(',') || it.contains(':scope')) {
		return finding
	}
	object := c.unb_member_object_text(t, ctx.tokens, chain_root, node)
	scope := if undom_is_document_object(t, chain_root) { '' } else { ':scope ' }
	quote := if t.typ(quote_node) == .literal && un_raw(t, quote_node).starts_with('"') {
		'"'
	} else {
		"'"
	}
	selector := unb_escape_string(scope + selectors.join(' '), quote)
	return Finding{
		...finding
		suggestions: [
			Suggestion{
				message_id: 'suggestion-merge-query-selector'
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, '${object}.querySelector(${selector})')
			},
		]
	}
}
