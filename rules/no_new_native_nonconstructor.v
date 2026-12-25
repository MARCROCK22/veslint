module rules

import time
import treesitter { named_children, node_field, node_kind, node_start, position_of }

// Port of the `no-new-native-nonconstructor` rule of ESLint 10.17.0 (it has no options), with
// its suggestion.

const nnnn_messages = {
	'noNewNonconstructor': '`{{name}}` cannot be called as a constructor.'
	'removeNew':           'Remove `new`.'
}

fn (mut c Checker) lint_no_new_native_nonconstructor(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	for name in ['Symbol', 'BigInt'] {
		for id in c.es_global_variable_references(root, name) {
			stats.checked++
			if call := es_callee_of(id) {
				if node_kind(call) == 'new_expression' {
					ok, suggestion := c.suggestion('removeNew', {}, c.nnnn_remove_new_fixes(root,
						call, id))!
					findings << Finding{
						stmt:        position_of(id)
						message_id:  'noNewNonconstructor'
						data:        {
							'name': name
						}
						suggestions: if ok { [suggestion] } else { []Suggestion{} }
					}
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// nnnn_remove_new_fixes ports the fixer of the suggestion: the `new` and the space after it go, and
// `()` is added to a `new` without arguments. None when a comment follows `new` and the name is on
// another line (the call would start on the line of the comment).
fn (mut c Checker) nnnn_remove_new_fixes(root C.vt_node, call C.vt_node, id C.vt_node) []Fix {
	tokens := c.source_tokens(root)
	start := node_start(call)
	new_token := tokens.after(start, false) or { return []Fix{} }
	next := tokens.after(new_token.end, true) or { return []Fix{} }
	if next.kind in [.block_comment, .line_comment]
		&& c.parser_breaks_line(c.src[new_token.end..node_start(id)]) {
		return []Fix{}
	}
	semicolon := c.es_is_parenthesised(id) && is_start_of_expression_statement(call)
		&& c.eslint_needs_preceding_semicolon(call, start)
	mut fixes := [
		fix_replace_range(new_token.start, next.start, if semicolon { ';' } else { '' }),
	]
	end := c.es_end(call)
	mut arguments := 0
	if list := node_field(call, 'arguments') {
		arguments = named_children(list).filter(node_kind(it) != 'comment').len
	}
	if arguments == 0 {
		mut called := false
		if last := tokens.before(end, false) {
			if c.token_text(last) == ')' {
				if previous := tokens.before(last.start, false) {
					called = c.token_text(previous) == '('
				}
			}
		}
		if !called {
			fixes << fix_insert_at(end, '()')
		}
	}
	return fixes
}
