module rules

import estree
import time

// Port of the `unicorn/prefer-iterator-to-array` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const upitertoarr_messages = {
	'prefer-iterator-to-array':            'Prefer `Iterator#toArray()` over a temporary spread array.'
	'prefer-iterator-to-array/suggestion': 'Use `Iterator#toArray()`.'
}

fn (mut c Checker) lint_unicorn_prefer_iterator_to_array(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .array_expression {
			continue
		}
		stats.checked++
		if finding := c.upitertoarr_problem(t, tokens, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

enum UpitertoarrFix {
	no_iterator
	fix
	suggestion
}

// upitertoarr_fix_type ports getIteratorExpressionFixType.
fn upitertoarr_fix_type(t &estree.EsTree, node int) UpitertoarrFix {
	if un_is_method_call(t, node,
		objects:          ['Iterator']
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || un_is_method_call(t, node,
		objects:         ['Iterator']
		methods:         ['concat']
		optional_call:   false
		optional_member: false
	) {
		return .fix
	}
	if un_is_method_call(t, node,
		methods:          ['entries', 'keys', 'values']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) || un_is_method_call(t, node,
		methods:          ['matchAll']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return .suggestion
	}
	if !un_is_method_call(t, node,
		methods:          unuita_iterator_helper_methods
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return .no_iterator
	}
	callee := t.node(node, .callee) or { return .no_iterator }
	return upitertoarr_fix_type(t, t.node(callee, .object) or { return .no_iterator })
}

// upitertoarr_is_iterable_accepting_parent ports isIterableAcceptingParent.
fn upitertoarr_is_iterable_accepting_parent(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	match t.typ(parent) {
		.for_of_statement {
			return t.node(parent, .right) or { -1 } == node
		}
		.yield_expression {
			return t.flag(parent, .delegate) or { false }
		}
		.spread_element {
			outer := t.nodes[parent].parent
			return outer >= 0
				&& t.typ(outer) in [.array_expression, .call_expression, .new_expression]
		}
		.call_expression, .new_expression {}
		else {
			return false
		}
	}
	return un_argument_at(t, parent, 0) == node
		&& (un_is_new(t, parent, names: ['Map', 'WeakMap', 'Set', 'WeakSet'], arguments_length: 1)
			|| un_is_new(t, parent, names: un_typed_arrays, minimum_arguments: 1)
			|| un_is_method_call(t, parent,
				objects:          ['Promise']
				methods:          ['all', 'allSettled', 'any', 'race']
				arguments_length: 1
				optional_call:    false
				optional_member:  false
			) || un_is_method_call(t, parent,
			objects:           upiterconcat_array_from()
			methods:           ['from']
			minimum_arguments: 1
			optional_call:     false
			optional_member:   false
		) || un_is_method_call(t, parent,
			objects:           ['Object']
			methods:           ['fromEntries']
			minimum_arguments: 1
			optional_call:     false
			optional_member:   false
		))
}

fn (c &Checker) upitertoarr_problem(t &estree.EsTree, tokens &SourceTokens, node int) ?Finding {
	elements := t.list(node, .elements)?
	if elements.len != 1 || !un_is_type(t, elements[0], .spread_element)
		|| upitertoarr_is_iterable_accepting_parent(t, node) {
		return none
	}
	iterator := t.node(elements[0], .argument)?
	fix_type := upitertoarr_fix_type(t, iterator)
	if fix_type == .no_iterator {
		return none
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-iterator-to-array'
	}
	range := unb_node_range(t, node)
	if c.unb_would_remove_comments(tokens, range, [
		c.unb_parenthesized_range(t, tokens, iterator),
	], false) {
		return finding
	}
	mut text := c.unb_member_object_text(t, tokens, iterator, node) + '.toArray()'
	if c.un_is_in_unparenthesized_new_callee(t, tokens, node) {
		text = '(${text})'
	}
	mut fixes := [fix_replace_range(range.start, range.end, text)]
	fixes << c.un_fix_space_around_keyword(t, tokens, node)
	return if fix_type == .fix {
		c.uncollections_add_fix(finding, fixes)
	} else {
		c.uncollections_suggest(finding, 'prefer-iterator-to-array/suggestion', {}, fixes)
	}
}
