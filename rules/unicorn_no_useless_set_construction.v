module rules

import estree
import time

// Port of the `unicorn/no-useless-set-construction` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unusetcon_messages = {
	'no-useless-set-construction': 'This `Set` construction is unnecessary for `Set#{{method}}()`.'
}

const unusetcon_set_returning_methods = ['union', 'intersection', 'difference', 'symmetricDifference']
const unusetcon_set_methods = ['union', 'intersection', 'difference', 'symmetricDifference',
	'isSubsetOf', 'isSupersetOf', 'isDisjointFrom']

fn (mut c Checker) lint_unicorn_no_useless_set_construction(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .new_expression {
			continue
		}
		stats.checked++
		if !un_is_new(t, node, names: ['Set'], arguments_length: 1)
			|| !c.un_is_global_identifier(ctx, t.node(node, .callee) or { continue })
			|| unb_has_type_arguments(t, node) {
			continue
		}
		replacement, method := c.unusetcon_replacement(mut ctx, node)
		if replacement < 0 {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-useless-set-construction'
			data:       {
				'method': method
			}
		}
		if fix := c.unusetcon_fix(ctx, node, replacement) {
			finding = Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unusetcon_is_set_method_call ports isSetMethodCall.
fn unusetcon_is_set_method_call(t &estree.EsTree, node int, methods []string) bool {
	return un_is_method_call(t, node,
		methods:          methods
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
}

// unusetcon_callee is the object and the name of the property of the callee of a method call.
fn unusetcon_callee(t &estree.EsTree, call int) (int, string) {
	callee := t.node(call, .callee) or { return -1, '' }
	property := t.node(callee, .property) or { return -1, '' }
	return t.node(callee, .object) or { -1 }, t.string_of(property, .name) or { '' }
}

// unusetcon_collection ports getCollection: the Set, or the Map or Set whose keys (or values) are its
// elements; -1 for none.
fn (mut c Checker) unusetcon_collection(mut ctx UnCtx, node int) int {
	if c.uncollections_is_builtin_set(mut ctx, node) {
		return node
	}
	if !un_is_method_call(ctx.t, node,
		methods:          ['keys', 'values']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) {
		return -1
	}
	object, method := unusetcon_callee(ctx.t, node)
	if object < 0 {
		return -1
	}
	typ := c.uncollections_builtin_collection_type(mut ctx, object)
	return if typ == 'Set' || (typ == 'Map' && method == 'keys') { object } else { -1 }
}

// unusetcon_replacement ports getReplacement: what is enough instead of the new Set (-1 for none), and
// the method it goes to or comes from.
fn (mut c Checker) unusetcon_replacement(mut ctx UnCtx, node int) (int, string) {
	t := ctx.t
	argument := (t.list(node, .arguments) or { return -1, '' })[0]
	if unusetcon_is_set_method_call(t, argument, unusetcon_set_returning_methods) {
		object, method := unusetcon_callee(t, argument)
		if object >= 0 && c.uncollections_is_builtin_set(mut ctx, object) {
			return argument, method
		}
	}
	parent := t.nodes[node].parent
	if parent < 0 {
		return -1, ''
	}
	if unusetcon_is_set_method_call(t, parent, unusetcon_set_methods)
		&& node in (t.list(parent, .arguments) or { []int{} }) {
		object, method := unusetcon_callee(t, parent)
		if object >= 0 && c.uncollections_is_builtin_set(mut ctx, object) {
			replacement := c.unusetcon_collection(mut ctx, argument)
			if replacement >= 0 {
				return replacement, method
			}
		}
	}
	call := t.nodes[parent].parent
	if t.typ(parent) != .member_expression || t.node(parent, .object) or { -1 } != node
		|| !unusetcon_is_set_method_call(t, call, unusetcon_set_methods)
		|| t.node(call, .callee) or { -1 } != parent {
		return -1, ''
	}
	replacement := c.unusetcon_collection(mut ctx, argument)
	other := (t.list(call, .arguments) or { return -1, '' })[0]
	if replacement >= 0 && c.uncollections_is_builtin_set(mut ctx, replacement)
		&& c.uncollections_builtin_collection_type(mut ctx, other) != ''
		&& !unb_has_side_effect(t, other, false) {
		_, method := unusetcon_callee(t, call)
		return replacement, method
	}
	return -1, ''
}

// unusetcon_fix ports createFix: none when a comment would go.
fn (c &Checker) unusetcon_fix(ctx &UnCtx, node int, replacement int) ?Fix {
	t := ctx.t
	tokens := ctx.tokens
	if c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
		c.unb_parenthesized_range(t, tokens, replacement),
	], false) {
		return none
	}
	mut text := c.un_parenthesized_text(t, tokens, replacement)
	parent := t.nodes[node].parent
	is_member_object := t.typ(parent) == .member_expression
		&& t.node(parent, .object) or { -1 } == node
	mut callee := node
	for {
		outer := t.nodes[callee].parent
		if outer < 0 || !((t.typ(outer) == .member_expression && t.node(outer, .object) or {
			-1
		} == callee) || (t.typ(outer) == .tagged_template_expression && t.node(outer, .tag) or {
			-1
		} == callee) || unb_is_ts_wrapper(t, outer)) {
			break
		}
		callee = outer
	}
	callee_parent := t.nodes[callee].parent
	if !c.un_is_parenthesized(t, tokens, replacement)
		&& (c.unb_should_add_parens_to_expression_start(t, tokens, replacement, node)
			|| (is_member_object && c.unb_member_object_needs_parens(t, tokens, replacement, node))
			|| (un_is_type(t, callee_parent, .new_expression)
				&& t.node(callee_parent, .callee) or { -1 } == callee)) {
		text = '(${text})'
	}
	// Removing `new Set` can expose a leading parenthesis to the preceding statement.
	mut expression := node
	for t.nodes[expression].parent >= 0
		&& t.typ(t.nodes[expression].parent) != .expression_statement {
		expression = t.nodes[expression].parent
	}
	if t.nodes[expression].parent >= 0 {
		first := un_first_token(t, tokens, expression, 0) or { return none }
		node_first := un_first_token(t, tokens, node, 0) or { return none }
		if first.start == node_first.start
			&& c.unb_needs_semicolon(t, tokens, tokens.before(t.nodes[node].start, false), text) {
			text = ';${text}'
		}
	}
	return fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
}
