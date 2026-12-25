module rules

import estree
import time

// Port of the `require-await` rule of ESLint 10.17.0 (it has no options), with its suggestion;
// typescript-eslint's rule of the same name, which looks at the types, is in require_await.v.

fn (mut c Checker) lint_core_require_await(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	// Only a function with the keyword is reported.
	if !c.src.contains('async') {
		return findings
	}
	t := c.es_tree(root, abs_path) or { return findings }
	mut has_await := []bool{}
	for step in t.steps() {
		node := step.node
		match t.typ(node) {
			.arrow_function_expression, .function_declaration, .function_expression {
				if node in t.wrapper_functions {
					continue
				}
				if !step.leave {
					stats.checked++
					has_await << false
					continue
				}
				if !has_await.pop() && ceu_flag(t, node, .async) && !ceu_flag(t, node, .generator)
					&& !cera_is_empty(t, node) {
					findings << Finding{
						stmt:        c.es_tree_function_head(t, node)
						message_id:  'missingAwait'
						data:        {
							'name': upper_case_first(c.es_tree_function_name(t, node))
						}
						suggestions: c.cera_remove_async(t, node)!
					}
				}
			}
			.await_expression, .for_of_statement, .variable_declaration {
				if !step.leave && has_await.len > 0 && (t.typ(node) == .await_expression
					|| ceu_flag(t, node, .await_) || (t.typ(node) == .variable_declaration
					&& ceu_text(t, node, .kind) == 'await using')) {
					has_await[has_await.len - 1] = true
				}
			}
			else {}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// cera_is_empty ports isEmptyFunction.
fn cera_is_empty(t &estree.EsTree, node int) bool {
	body := ceu_child(t, node, .body)
	return ceu_is_type(t, body, .block_statement) && (t.list(body, .body) or { []int{} }).len == 0
}

// cera_remove_async is the suggestion: `async` and what separates it from the next token or comment
// goes away, with a `;` in its place when what follows would continue the code before.
fn (mut c Checker) cera_remove_async(t &estree.EsTree, node int) ![]Suggestion {
	parent := ceu_parent(t, node)
	owner := if (ceu_is_type(t, parent, .method_definition) || (ceu_is_type(t, parent, .property)
		&& ceu_flag(t, parent, .method))) && ceu_child(t, parent, .value) == node {
		parent
	} else {
		node
	}
	start := t.nodes[owner].start
	tokens := c.un_tokens(t)
	for token in tokens.inside(start, t.nodes[owner].end, false) {
		if c.token_text(token) != 'async' {
			continue
		}
		after := tokens.after(token.end, true) or { break }
		next := tokens.after(token.end, false) or { break }
		ts := t.ts_node(owner) or { break }
		add_semicolon := ((c.token_is(next, '(') && is_start_of_expression_statement(ts))
			|| (t.typ(owner) == .method_definition && c.can_continue_expression_in_class_body(next)))
			&& c.eslint_needs_preceding_semicolon(ts, start)
		_, suggestion := c.suggestion('removeAsync', map[string]string{}, [
			fix_replace_range(token.start, after.start, if add_semicolon { ';' } else { '' }),
		])!
		return [suggestion]
	}
	return []Suggestion{}
}
