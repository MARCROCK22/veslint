module rules

import time

// Port of the `unicorn/prefer-array-from-range` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes. It reads types through the type checkers of utils/type-helpers.js, for
// the length of the array.

const uarange_messages = {
	'prefer-array-from-range': 'Prefer `Array.from({length}, …)` when creating range arrays.'
}

// uarange_length is the length of `[...Array(length).keys()]` or `Array.from(Array(length).keys())`,
// -1 for anything else.
fn (mut c Checker) uarange_length(mut ctx UnCtx, node int) int {
	t := ctx.t
	if t.typ(node) == .array_expression {
		elements := upsp_elements(t, node)
		if elements.len != 1 || !un_is_type(t, elements[0], .spread_element) {
			return -1
		}
		return c.unarrays2_array_range_length(mut ctx, t.node(elements[0], .argument) or { -1 })
	}
	if !un_is_method_call(t, node,
		objects:          ['Array']
		methods:          ['from']
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	)
		|| !c.es_is_global_reference(ctx.root, t.ts_node(unarrays2_object(t, node)) or { return -1 }) {
		return -1
	}
	return c.unarrays2_array_range_length(mut ctx, upsp_arguments(t, node)[0])
}

fn (mut c Checker) lint_unicorn_prefer_array_from_range(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.array_expression, .call_expression] {
			continue
		}
		stats.checked++
		length := c.uarange_length(mut ctx, node)
		if length < 0 {
			continue
		}
		mut fixes := []Fix{}
		// Explicit type arguments of `Array.from` can make the result wider than the mapper infers.
		if !unb_has_type_arguments(t, node)
			&& !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [unb_node_range(t,
				length)], false) {
			property := if upsp_is_identifier_named(t, length, 'length') {
				'length'
			} else {
				'length: ${c.un_parenthesized_text(t, tokens, length)}'
			}
			mut replacement := 'Array.from({${property}}, (_, index) => index)'
			if c.un_is_in_unparenthesized_new_callee(t, tokens, node) {
				replacement = '(${replacement})'
			}
			fixes << unarrays2_replace(t, node, replacement)
			fixes << c.unb_fix_space_around_keyword(t, tokens, node)
		}
		findings << c.unarrays2_with_fixes(Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-array-from-range'
		}, fixes)
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
