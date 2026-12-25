module rules

import time

// Port of the `unicorn/no-object-methods-with-collections` rule of eslint-plugin-unicorn 81.0.2 (it
// has no options), with its suggestion.

const unobjcol_messages = {
	'no-object-methods-with-collections/error':      '`Object.{{method}}()` does not return {{type}} contents.'
	'no-object-methods-with-collections/suggestion': 'Use `Array.from({{replacement}})`.'
}

fn (mut c Checker) lint_unicorn_no_object_methods_with_collections(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			objects:          ['Object']
			methods:          ['entries', 'keys', 'values']
			arguments_length: 1
			allow_spread:     true
			optional_call:    false
			optional_member:  false
		) {
			continue
		}
		callee := t.node(node, .callee) or { continue }
		if !c.un_is_global_identifier(ctx, t.node(callee, .object) or { continue }) {
			continue
		}
		argument := (t.list(node, .arguments) or { continue })[0]
		typ := c.uncollections_builtin_collection_type(mut ctx, argument)
		if typ == '' {
			continue
		}
		property := t.node(callee, .property) or { continue }
		method := t.string_of(property, .name) or { continue }
		replacement := '${c.unb_member_object_text(t, tokens, argument, -1)}.${method}()'
		mut finding := Finding{
			stmt:       c.es_tree_position(t, property)
			message_id: 'no-object-methods-with-collections/error'
			data:       {
				'method': method
				'type':   typ
			}
		}
		if !c.unb_would_remove_comments(tokens, unb_node_range(t, node), [
			c.unb_parenthesized_range(t, tokens, argument),
		], false) {
			mut fixes := [
				fix_replace_range(t.nodes[node].start, t.nodes[node].end, 'Array.from(${replacement})'),
			]
			fixes << c.unb_fix_space_around_keyword(t, tokens, node)
			finding = c.uncollections_suggest(finding, 'no-object-methods-with-collections/suggestion', {
				'replacement': replacement
			}, fixes)
		}
		findings << finding
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
