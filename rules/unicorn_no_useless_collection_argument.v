module rules

import estree
import time

// Port of the `unicorn/no-useless-collection-argument` rule of eslint-plugin-unicorn 81.0.2 (it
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
		if t.typ(new_expression) != .new_expression {
			continue
		}
		stats.checked++
		argument := c.unuca_useless_argument(t, new_expression, mut types) or { continue }
		iterable := argument.iterable
		node := argument.node
		description := argument.description
		mut finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'no-useless-collection-argument/error'
			data:       {
				'description': description
			}
		}
		if node != iterable {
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

// UnucaArgument is what getUselessCollectionArgument gives: the argument, the useless value (the
// argument or its fallback) and its description.
struct UnucaArgument {
	iterable    int
	node        int
	description string
}

// unuca_useless_argument ports getUselessCollectionArgument (shared/useless-fallback.js), also of
// prefer-default-parameters.
fn (mut c Checker) unuca_useless_argument(t &estree.EsTree, new_expression int, mut types UnbTypeContext) ?UnucaArgument {
	if !un_is_new(t, new_expression,
		names:            ['Set', 'Map', 'WeakSet', 'WeakMap']
		arguments_length: 1
	) {
		return none
	}
	arguments := t.list(new_expression, .arguments)?
	iterable := arguments[0]
	mut node := iterable
	if t.typ(iterable) == .logical_expression && (t.string_of(iterable, .operator) or { '' }) == '??' {
		node = t.node(iterable, .right)?
	}
	// Only the array overload of TypeScript's `WeakSet` constructor accepts nullish values.
	if node != iterable && (t.string_of(t.node(new_expression, .callee)?, .name) or { '' }) == 'WeakSet'
		&& (c.is_typescript_source()
			|| c.unc_has_javascript_type_checking(c.un_tokens(t)) or { true }) {
		left := t.node(iterable, .left)?
		if !c.unb_is_target(t, left, UnbTypeOptions{
			...unb_array_options()
			allow_nullish_in_mixed_union: true
		}, mut types) {
			return none
		}
	}
	description := c.unuca_description(t, node)
	if description == '' {
		return none
	}
	return UnucaArgument{
		iterable:    iterable
		node:        node
		description: description
	}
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
