module rules

import estree
import time

// Port of the `no-array-constructor` rule of ESLint 10.17.0 (it has no options), with its fix and its
// suggestions; typescript-eslint's rule of the same name is in no_array_constructor.v.

const cenac_messages = {
	'preferLiteral':            'The array literal notation [] is preferable.'
	'useLiteral':               'Replace with an array literal.'
	'useLiteralAfterSemicolon': 'Replace with an array literal, add preceding semicolon.'
}

fn (mut c Checker) lint_core_no_array_constructor(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	// Only a `\u` escape writes the name otherwise.
	if !c.src.contains('Array') && !c.src.contains('\\u') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for step in t.steps() {
		node := step.node
		if step.leave || t.typ(node) !in [.call_expression, .new_expression] {
			continue
		}
		stats.checked++
		callee := ceu_child(t, node, .callee)
		args := t.list(node, .arguments) or { []int{} }
		if !es_tree_is_specific_id(t, callee, 'Array') || t.node(node, .type_arguments) != none
			|| (args.len == 1 && t.typ(args[0]) != .spread_element) {
			continue
		}
		// A predefined global has no declarations.
		tree := c.scope_tree(root)
		variable := tree.find_variable(c.ceu_scope_of(root, t, node), 'Array', -1)
		if variable < 0 || tree.variables[variable].identifiers.len > 0 {
			continue
		}
		start := t.nodes[node].start
		end := t.nodes[node].end
		non_spread_count := args.filter(t.typ(it) != .spread_element).len
		should_suggest := ceu_flag(t, node, .optional) || (args.len > 0 && non_spread_count < 2)
			|| c.cenac_has_comments(t, tokens, node, callee)
		mut text := '[${c.cenac_arguments_text(t, tokens, node, callee)}]'
		mut message_id := 'useLiteral'
		ts := t.ts_node(node) or { continue }
		if is_start_of_expression_statement(ts) && c.eslint_needs_preceding_semicolon(ts, start) {
			text = ';${text}'
			message_id = 'useLiteralAfterSemicolon'
		}
		fix := fix_replace_range(start, end, text)
		mut suggestions := []Suggestion{}
		if should_suggest {
			_, suggestion := c.suggestion(message_id, map[string]string{}, [fix])!
			suggestions << suggestion
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, node)
			message_id:  'preferLiteral'
			has_fix:     !should_suggest
			fix:         if should_suggest { Fix{} } else { fix }
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cenac_has_comments ports hasCommentsInArrayConstructor: a comment before the `(` of the arguments, or
// before the last token when there is none.
fn (mut c Checker) cenac_has_comments(t &estree.EsTree, tokens &SourceTokens, node int, callee int) bool {
	inside := tokens.inside(t.nodes[node].start, t.nodes[node].end, false)
	if inside.len == 0 {
		return false
	}
	last := inside.last()
	mut relevant := tokens.before(t.nodes[callee].end, false) or { return false }
	for relevant.start != last.start && !c.token_is(relevant, '(') {
		relevant = tokens.after(relevant.end, false) or { break }
	}
	return tokens.comments_exist_between(inside[0].end, relevant.start)
}

// cenac_arguments_text ports getArgumentsText: the text between the parentheses of the call.
fn (mut c Checker) cenac_arguments_text(t &estree.EsTree, tokens &SourceTokens, node int, callee int) string {
	last := tokens.before(t.nodes[node].end, false) or { return '' }
	if !c.token_is(last, ')') {
		return ''
	}
	mut offset := t.nodes[callee].end
	for {
		token := tokens.after(offset, false) or { return '' }
		if token.start == last.start {
			return ''
		}
		if c.token_is(token, '(') {
			return c.src[token.end..last.start]
		}
		offset = token.end
	}
	return ''
}
