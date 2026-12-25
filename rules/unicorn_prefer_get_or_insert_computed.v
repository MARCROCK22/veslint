module rules

import estree
import time

// Port of the `unicorn/prefer-get-or-insert-computed` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const upgoic_messages = {
	'prefer-get-or-insert-computed': 'Prefer `.getOrInsertComputed()` when the default value has side effects.'
}

fn (mut c Checker) lint_unicorn_prefer_get_or_insert_computed(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if !un_is_method_call(t, node,
			methods:          ['getOrInsert']
			arguments_length: 2
			computed:         false
		) {
			continue
		}
		stats.checked++
		value := un_argument_at(t, node, 1)
		if !upgoic_contains(t, value, upgoic_is_side_effect) {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, value)
			message_id: 'prefer-get-or-insert-computed'
		}
		start, end := c.un_parenthesized_range(t, tokens, value)
		if !upgoic_contains(t, value, upgoic_is_unsafe_to_wrap)
			&& !un_has_comment_in_range(tokens, start, end) {
			property := t.node(t.node(node, .callee) or { continue }, .property) or { continue }
			key := un_argument_at(t, node, 0)
			finding = c.uncollections_add_fix(finding, [
				fix_replace_range(t.nodes[property].start, t.nodes[property].end, 'getOrInsertComputed'),
				c.unc_replace_argument(t, tokens, value, c.upgoic_callback(t, tokens, key, value)),
			])
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return undom_outer_first(findings)
}

// upgoic_is_instance_field: the value of the field is not evaluated with the class; its computed key is.
fn upgoic_is_instance_field(t &estree.EsTree, node int) bool {
	return t.typ(node) == .property_definition && !(t.flag(node, .static_) or { false })
}

// upgoic_contains ports containsNodeMatching: a node of the predicate that is evaluated with the value
// (a function inside it is not).
fn upgoic_contains(t &estree.EsTree, node int, predicate UncNodePredicate) bool {
	if predicate(t, node) {
		return true
	}
	if upgoic_is_instance_field(t, node) {
		return (t.flag(node, .computed) or { false })
			&& upgoic_contains(t, t.node(node, .key) or { return false }, predicate)
	}
	return !unb_is_function(t, node) && t.children(node).any(upgoic_contains(t, it, predicate))
}

fn upgoic_is_side_effect(t &estree.EsTree, node int) bool {
	return match t.typ(node) {
		.assignment_expression, .await_expression, .call_expression, .import_expression,
		.new_expression, .tagged_template_expression, .update_expression, .yield_expression {
			true
		}
		.unary_expression {
			(t.string_of(node, .operator) or { '' }) == 'delete'
		}
		else {
			false
		}
	}
}

fn upgoic_is_unsafe_to_wrap(t &estree.EsTree, node int) bool {
	return t.typ(node) in [.await_expression, .yield_expression] || unc_is_direct_eval_call(t, node)
}

// upgoic_callback ports getCallbackText: `getOrInsert(key, create(key))` can take `create`.
fn (c &Checker) upgoic_callback(t &estree.EsTree, tokens &SourceTokens, key int, value int) string {
	if t.typ(key) == .identifier && un_is_call(t, value, arguments_length: 1, optional: false) {
		callee := t.node(value, .callee) or { -1 }
		argument := un_argument_at(t, value, 0)
		if un_is_type(t, callee, .identifier) && t.typ(argument) == .identifier
			&& (t.string_of(argument, .name) or { '' }) == (t.string_of(key, .name) or { '' }) {
			return c.un_text(t, callee)
		}
	}
	return '() => ${c.unc_concise_arrow_body_text(t, tokens, value)}'
}
