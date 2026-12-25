module rules

import estree
import time

// Port of the `unicorn/prefer-iterator-concat` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix and its suggestion.

const upiterconcat_messages = {
	'prefer-iterator-concat':            'Use `Iterator.concat(…)` instead of creating a temporary array from spreads.'
	'prefer-iterator-concat/suggestion': 'Use `Iterator.concat(…)`.'
}

fn (mut c Checker) lint_unicorn_prefer_iterator_concat(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .array_expression {
			continue
		}
		stats.checked++
		if finding := c.upiterconcat_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upiterconcat_array_from is ['Array', ...typedArray].
fn upiterconcat_array_from() []string {
	mut out := ['Array']
	out << un_typed_arrays
	return out
}

// upiterconcat_accepts_iterable is true for a call or `new` whose first argument is an iterable
// (isIterableAcceptingCall and isIterableAcceptingNewExpression).
fn upiterconcat_accepts_iterable(t &estree.EsTree, node int) bool {
	return un_is_method_call(t, node,
		objects:           upiterconcat_array_from()
		methods:           ['from']
		minimum_arguments: 1
		optional_call:     false
		optional_member:   false
	) || un_is_method_call(t, node,
		objects:          ['Object']
		methods:          ['fromEntries']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || un_is_method_call(t, node,
		objects:          ['Promise']
		methods:          ['all', 'allSettled', 'any', 'race']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) || un_is_new(t, node, names: ['Map', 'WeakMap', 'Set', 'WeakSet'], arguments_length: 1)
		|| un_is_new(t, node, names: un_typed_arrays, arguments_length: 1)
}

// upiterconcat_is_in_iterable_accepting_parent ports isInIterableAcceptingParent.
fn upiterconcat_is_in_iterable_accepting_parent(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 {
		return false
	}
	return match t.typ(parent) {
		.for_of_statement {
			t.node(parent, .right) or { -1 } == node
		}
		.yield_expression {
			(t.flag(parent, .delegate) or { false }) && t.node(parent, .argument) or { -1 } == node
		}
		.call_expression, .new_expression {
			un_argument_at(t, parent, 0) == node && upiterconcat_accepts_iterable(t, parent)
		}
		else {
			false
		}
	}
}

// upiterconcat_can_autofix ports canAutofix: `Iterator.concat()` evaluates every argument before it
// consumes any iterable, so a later one with a side effect can change an earlier one.
fn (mut c Checker) upiterconcat_can_autofix(mut ctx UnCtx, node int, iterables []int) bool {
	t := ctx.t
	parent := t.nodes[node].parent
	mut stores := ['Set']
	stores << un_typed_arrays
	// isValueStoringParent
	if !(un_is_new(t, parent, names: stores, arguments_length: 1) || un_is_method_call(t, parent,
		objects:          upiterconcat_array_from()
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)) {
		return false
	}
	for i, iterable in iterables {
		if i > 0 && unb_has_possible_side_effect(t, iterable) {
			return false
		}
		if !c.un_is_indexed_collection(mut ctx, iterable)
			&& !c.uncollections_is_builtin_set(mut ctx, iterable) {
			return false
		}
	}
	return true
}

fn (mut c Checker) upiterconcat_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	elements := t.list(node, .elements)?
	if elements.len < 2 || elements.any(!un_is_type(t, it, .spread_element))
		|| !upiterconcat_is_in_iterable_accepting_parent(t, node) {
		return none
	}
	mut iterables := []int{}
	for element in elements {
		iterable := t.node(element, .argument)?
		iterables << iterable
	}
	if iterables.any(unuita_is_plain_to_array_call(t, it)) {
		return none
	}
	// `Iterator.concat()` throws for a string, which can be spread.
	for iterable in iterables {
		if c.unb_has_string_type(t, iterable, mut ctx.types) {
			return none
		}
	}
	// isKnownSetUnionCase: `prefer-set-methods` has it.
	parent := t.nodes[node].parent
	if un_is_new(t, parent, names: ['Set'], arguments_length: 1)
		&& c.un_is_global_identifier(ctx, t.node(parent, .callee)?) {
		mut all_sets := true
		for iterable in iterables {
			if !c.uncollections_is_builtin_set(mut ctx, iterable) {
				all_sets = false
				break
			}
		}
		if all_sets {
			return none
		}
	}
	finding := Finding{
		stmt:       c.es_tree_position(t, node)
		message_id: 'prefer-iterator-concat'
	}
	range := unb_node_range(t, node)
	if c.unb_would_remove_comments(tokens, range, iterables.map(c.unb_parenthesized_range(t,
		tokens, it)), false) {
		return finding
	}
	arguments := iterables.map(c.un_parenthesized_text(t, tokens, it)).join(', ')
	mut fixes := [fix_replace_range(range.start, range.end, 'Iterator.concat(${arguments})')]
	fixes << c.un_fix_space_around_keyword(t, tokens, node)
	return if c.upiterconcat_can_autofix(mut ctx, node, iterables) {
		c.uncollections_add_fix(finding, fixes)
	} else {
		c.uncollections_suggest(finding, 'prefer-iterator-concat/suggestion', {}, fixes)
	}
}
