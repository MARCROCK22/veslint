module rules

import time

// Port of the `unicorn/require-array-sort-compare` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its suggestions.

const unrasc_messages = {
	'require-array-sort-compare':         'Pass a compare function to avoid sorting elements as strings.'
	'require-array-sort-compare/numeric': 'Sort numerically.'
	'require-array-sort-compare/string':  'Sort strings with `String#localeCompare()`.'
}

fn (mut c Checker) lint_unicorn_require_array_sort_compare(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .call_expression {
			continue
		}
		stats.checked++
		if !un_is_method_call(t, node,
			methods:           ['sort', 'toSorted']
			maximum_arguments: 1
			optional_call:     false
		) {
			continue
		}
		arguments := unarrays1_arguments(t, node)
		// Not isKnownNonIndexedCollection: the `sort()` of a typed array is already numeric.
		if (arguments.len == 1 && !un_is_undefined(t, arguments[0]))
			|| c.un_is_known_non_array(mut ctx, unarrays1_object(t, node)) {
			continue
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, unarrays1_property(t, node))
			message_id:  'require-array-sort-compare'
			suggestions: c.unrasc_suggestions(ctx, node)
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unrasc_suggestions ports getSuggestions.
fn (c &Checker) unrasc_suggestions(ctx &UnCtx, call int) []Suggestion {
	t := ctx.t
	arguments := unarrays1_arguments(t, call)
	if arguments.len > 0 {
		start, end := c.un_parenthesized_range(t, ctx.tokens, arguments[0])
		if un_would_remove_comments(ctx.tokens, start, end, []UnRange{}) {
			return []
		}
	}
	mut suggestions := []Suggestion{}
	for kind, function in {
		'numeric': '(a, b) => a - b'
		'string':  '(a, b) => a.localeCompare(b)'
	} {
		fix := if arguments.len > 0 {
			c.unc_replace_argument(t, ctx.tokens, arguments[0], function)
		} else {
			c.un_append_argument(t, ctx.tokens, call, function) or { continue }
		}
		suggestions << Suggestion{
			message_id: 'require-array-sort-compare/${kind}'
			fix:        fix
		}
	}
	return suggestions
}
