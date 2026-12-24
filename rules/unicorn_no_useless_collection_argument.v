module rules

import estree
import time

// Port of the `unicorn/no-useless-collection-argument` rule of eslint-plugin-unicorn 79.0.0 (it
// has no options), with its fix and suggestion.

const unuca_messages = {
	'no-useless-collection-argument/error':      'The {{description}} is useless.'
	'no-useless-collection-argument/suggestion': 'Remove the {{description}}'
}

fn (mut c Checker) lint_unicorn_no_useless_collection_argument(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut types := &UnbTypeContext{
		root:     root
		abs_path: abs_path
		stats:    unsafe { &stats }
	}
	for new_expression in 0 .. t.nodes.len {
		if !un_is_new(t, new_expression,
			names:            ['Set', 'Map', 'WeakSet', 'WeakMap']
			arguments_length: 1
		) {
			continue
		}
		stats.checked++
		iterable := (t.list(new_expression, .arguments) or { continue })[0]
		is_checking_fallback := t.typ(iterable) == .logical_expression
			&& (t.string_of(iterable, .operator) or { '' }) == '??'
		node := if is_checking_fallback {
			t.node(iterable, .right) or { continue }
		} else {
			iterable
		}
		// Only the array overload of TypeScript's `WeakSet` constructor accepts nullish values.
		if is_checking_fallback
			&& un_is_type(t, t.node(new_expression, .callee) or { -1 }, .identifier)
			&& (t.string_of(t.node(new_expression, .callee) or { -1 }, .name) or { '' }) == 'WeakSet'
			&& !c.unb_is_target(t, t.node(iterable, .left) or { continue }, UnbTypeOptions{
				...unb_array_options()
				allow_nullish_in_mixed_union: true
			}, mut types) {
			continue
		}
		description := c.unuca_description(t, node)
		if description == '' {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-useless-collection-argument/error'
			data:       {
				'description': description
			}
		}
		if is_checking_fallback {
			if fixes := c.unuca_remove_fallback(t, tokens, iterable) {
				has_fix, fix := c.merge_fixes(fixes)!
				finding = Finding{
					...finding
					has_fix: has_fix
					fix:     fix
				}
			}
			findings << finding
			continue
		}
		fix := c.un_remove_argument(t, tokens, node) or {
			findings << finding
			continue
		}
		// Removing the whole argument can move comments, so then it is only suggested.
		removal := c.un_argument_removal_range(t, tokens, node) or { continue }
		if un_has_comment_in_range(tokens, removal.start, removal.end) {
			finding = Finding{
				...finding
				suggestions: [
					Suggestion{
						message_id: 'no-useless-collection-argument/suggestion'
						data:       {
							'description': description
						}
						fix:        fix
					},
				]
			}
		} else {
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

// unuca_description ports getDescription ('' for a value that is not useless).
fn (c &Checker) unuca_description(t &estree.EsTree, node int) string {
	if un_is_empty_array(t, node) {
		return 'empty array'
	}
	if (un_static_string_value(t, node) or { 'x' }) == '' {
		return 'empty string'
	}
	if c.unb_is_null_literal(t, node) {
		return '`null`'
	}
	if un_is_undefined(t, node) {
		return '`undefined`'
	}
	return ''
}

// unuca_remove_fallback ports removeFallback (shared/useless-fallback.js), also of
// no-useless-fallback-in-spread: the operator, the fallback and the parentheses of the logical
// expression go away; none when a comment would too.
fn (c &Checker) unuca_remove_fallback(t &estree.EsTree, tokens &SourceTokens, logical int) ?[]Fix {
	_, start := c.un_parenthesized_range(t, tokens, t.node(logical, .left)?)
	end := t.nodes[logical].end
	if un_has_comment_in_range(tokens, start, end) {
		return none
	}
	mut fixes := [fix_remove_range(start, end)]
	fixes << c.un_remove_parentheses(t, tokens, logical)
	return fixes
}
