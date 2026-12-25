module rules

import estree
import time

// Port of the `unicorn/prefer-array-iterable-methods` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes. It reads types through the type checkers of utils/type-helpers.js
// (isIndexedCollection).

const uaiter_messages = {
	'unused-index': 'Prefer iterating the array directly over `Array#entries()` when the index is unused.'
	'unused-value': 'Prefer `Array#keys()` over `Array#entries()` when the value is unused.'
}

// uaiter_is_unused ports isElementUnused: the slot of the pattern is empty, or a name nothing reads.
fn (mut c Checker) uaiter_is_unused(ctx &UnCtx, element int) bool {
	if element < 0 {
		return true
	}
	t := ctx.t
	if t.typ(element) != .identifier {
		return false
	}
	v := c.un_find_variable(ctx, element)
	if v < 0 {
		return true
	}
	tree := c.scope_tree(ctx.root)
	return tree.variables[v].references.all(c.un_reference_node(t, tree.references[it].identifier) or {
		-1
	} == element)
}

// uaiter_replace_pattern puts the text in the place of the pattern, with a space where a keyword would
// touch it (`for (const[index, value]of[…])`).
fn uaiter_replace_pattern(t &estree.EsTree, tokens &SourceTokens, pattern int, text string) Fix {
	start := t.nodes[pattern].start
	end := t.nodes[pattern].end
	mut before := ''
	if token := tokens.before(start, false) {
		if token.end == start {
			before = ' '
		}
	}
	mut after := ''
	if token := tokens.after(end, false) {
		if token.start == end {
			after = ' '
		}
	}
	return fix_replace_range(start, end, '${before}${text}${after}')
}

fn (mut c Checker) uaiter_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	if t.flag(node, .await_) or { false } {
		return none
	}
	pattern := unarrays2_for_of_pattern(t, t.node(node, .left)?)
	if !un_is_type(t, pattern, .array_pattern) {
		return none
	}
	elements := upsp_elements(t, pattern)
	if elements.len !in [1, 2] {
		return none
	}
	call := t.node(node, .right)?
	if !un_is_method_call(t, call,
		methods:          ['entries']
		arguments_length: 0
		optional_call:    false
		optional_member:  false
	) || !c.un_is_indexed_collection(mut ctx, unarrays2_object(t, call)) {
		return none
	}
	index := elements[0]
	value := if elements.len == 2 { elements[1] } else { -1 }
	is_index_unused := c.uaiter_is_unused(ctx, index)
	// Exactly one of the two is unused.
	if is_index_unused == c.uaiter_is_unused(ctx, value) {
		return none
	}
	// A direct `eval()` can use a binding nothing else reads.
	unused := if is_index_unused { index } else { value }
	if unused >= 0 && unc_contains_node(t, node, unc_is_direct_eval_call) {
		return none
	}
	property := unarrays2_property(t, call)
	preserved := if is_index_unused { [unb_node_range(t, value)] } else { []UnbRange{} }
	has_comments := c.unb_would_remove_comments(tokens, unb_node_range(t, pattern), preserved,
		false)
	mut fixes := []Fix{}
	if is_index_unused {
		// `[, ...rest]` would be a syntax error, and `[, value = 1]` would lose its default.
		if t.typ(value) in [.rest_element, .assignment_pattern] {
			return none
		}
		if !has_comments && !c.unb_would_remove_comments(tokens, unb_node_range(t, call), [
			c.unb_parenthesized_range(t, tokens, unarrays2_object(t, call)),
		], false) {
			fixes << uaiter_replace_pattern(t, tokens, pattern, c.un_text(t, value))
			fixes << c.un_remove_method_call(t, tokens, call)
		}
		return c.unarrays2_with_fixes(Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'unused-index'
		}, fixes)
	}
	if t.typ(index) != .identifier {
		return none
	}
	if !has_comments {
		fixes << uaiter_replace_pattern(t, tokens, pattern, upsp_name(t, index))
		fixes << unarrays2_replace(t, property, 'keys')
	}
	return c.unarrays2_with_fixes(Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'unused-value'
	}, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_array_iterable_methods(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .for_of_statement {
			continue
		}
		stats.checked++
		findings << c.uaiter_problem(mut ctx, node) or { continue }
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
