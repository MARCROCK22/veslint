module rules

import estree
import time

// Port of the `unicorn/prefer-await` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with its
// suggestion.

const unpaw_messages = {
	'prefer-await':            'Prefer `await` over promise chaining with `.{{method}}()`.'
	'prefer-await/suggestion': 'Rewrite as an async IIFE.'
}

fn (mut c Checker) lint_unicorn_prefer_await(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		callee := t.node(node, .callee) or { continue }
		if t.typ(callee) != .member_expression {
			continue
		}
		method := c.un_property_name_in(t, callee) or { continue }
		if method !in unpromises_methods || unc_is_call_value_discarded_with_void(t, node)
			|| c.unc_is_known_non_promise(t, unpromises_child(t, callee, .object), mut ctx.types) {
			continue
		}
		mut suggestions := []Suggestion{}
		if text := c.unpaw_replacement(ctx, node) {
			suggestions << Suggestion{
				message_id: 'prefer-await/suggestion'
				fix:        fix_replace_range(t.nodes[node].start, t.nodes[node].end, text)
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, unpromises_child(t, callee, .property))
			message_id:  'prefer-await'
			data:        {
				'method': method
			}
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unpaw_has_method_call_in_chain ports hasPromiseMethodCallInChain.
fn (mut c Checker) unpaw_has_method_call_in_chain(t &estree.EsTree, from int) bool {
	mut node := from
	for {
		node = un_unwrap_ts_expression(t, node)
		if un_is_type(t, node, .call_expression) {
			callee := t.node(node, .callee) or { return false }
			if t.typ(callee) == .member_expression
				&& c.un_property_name_in(t, callee) or { '' } in unpromises_methods {
				return true
			}
			node = callee
			continue
		}
		if un_is_type(t, node, .member_expression) {
			node = t.node(node, .object) or { return false }
			continue
		}
		break
	}
	return false
}

// unpaw_has_binding_conflict ports hasCallbackBindingConflict: a variable of the callback has the name of
// a reference of the promise.
fn (mut c Checker) unpaw_has_binding_conflict(ctx &UnCtx, promise int, callback int) bool {
	references := c.unc_references_inside(ctx.root, ctx.t, promise)
	if references.len == 0 {
		return false
	}
	tree := c.scope_tree(ctx.root)
	scope := c.unb_scope_of(ctx.root, ctx.t, callback)
	return references.any(tree.references[it].name in tree.scopes[scope].own)
}

fn (c &Checker) unpaw_is_at_start_of_line(t &estree.EsTree, node int) bool {
	return c.unpromises_line_indent_at(t.nodes[node].start) != none
}

// unpaw_has_await_identifier ports containsNonModuleAwaitIdentifier.
fn (c &Checker) unpaw_has_await_identifier(t &estree.EsTree, node int) bool {
	return (c.ix_source_type() != 'module' || c.is_typescript_file())
		&& unc_contains_node(t, node, fn (t &estree.EsTree, node int) bool {
			return unpromises_name(t, node) == 'await'
		})
}

fn unpaw_is_multiline(t &estree.EsTree, start int, end int) bool {
	start_line, _ := t.line_column(start)
	end_line, _ := t.line_column(end)
	return start_line != end_line
}

// unpaw_has_multiline_text ports hasMultilineWhitespaceSensitiveContent.
fn unpaw_has_multiline_text(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	return unc_contains_node(t, node, fn (t &estree.EsTree, node int) bool {
		return t.typ(node) in [.jsx_text, .literal, .template_element]
			&& unpaw_is_multiline(t, t.nodes[node].start, t.nodes[node].end)
	})
		|| tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).any(unpaw_is_multiline(t, it.start, it.end))
}

// unpaw_can_suggest_for_call ports canSuggestForCall.
fn (mut c Checker) unpaw_can_suggest_for_call(t &estree.EsTree, call int) bool {
	callee := unpromises_child(t, call, .callee)
	object := unpromises_child(t, callee, .object)
	return !unpromises_flag(t, call, .optional)
		&& un_is_member(t, callee, properties: ['then'], optional: false, computed: false)
		&& unpromises_list(t, call, .arguments).len == 1
		&& un_is_type(t, t.nodes[call].parent, .expression_statement)
		&& t.typ(object) != .super && c.unpaw_is_at_start_of_line(t, call)
		&& !unb_has_optional_chain_element(t, object) && !c.unpaw_has_await_identifier(t, object)
		&& !unc_contains_suspension_point(t, object)
		&& !c.unpaw_has_method_call_in_chain(t, object)
}

// unpaw_can_suggest_for_callback ports canSuggestForCallback.
fn (c &Checker) unpaw_can_suggest_for_callback(ctx &UnCtx, callback int, call int) bool {
	t := ctx.t
	if t.typ(callback) != .arrow_function_expression || t.node(callback, .type_parameters) != none
		|| t.node(callback, .return_type) != none {
		return false
	}
	params := unpromises_list(t, callback, .params)
	if params.len > 1 {
		return false
	}
	if params.len == 1 && (t.typ(params[0]) != .identifier || unpromises_name(t, params[0]) == 'let'
		|| unpromises_flag(t, params[0], .optional)) {
		return false
	}
	body := t.node(callback, .body) or { return false }
	is_block := t.typ(body) == .block_statement
	mut preserved := [un_range(t, unpromises_child(t, unpromises_child(t, call, .callee), .object))]
	preserved << params.map(un_range(t, it))
	preserved << un_range(t, body)
	return !c.unpaw_has_await_identifier(t, callback)
		&& !(is_block && unpromises_list(t, body, .body).any(unc_is_directive(t, it)))
		&& (is_block || !unpaw_has_multiline_text(t, ctx.tokens, body))
		&& !un_would_remove_comments(ctx.tokens, t.nodes[call].start, t.nodes[call].end, preserved)
}

fn (c &Checker) unpaw_indent_string(offset int) string {
	if c.vue.shifted {
		return c.un_indent_string_at(offset)
	}
	return unpromises_trailing_space(c.unpromises_line_prefix(offset))
}

// unpaw_child_indent ports getChildIndent.
fn (c &Checker) unpaw_child_indent(ctx &UnCtx, call int, callback int) ?string {
	t := ctx.t
	indent := c.unpaw_indent_string(t.nodes[call].start)
	body := t.node(callback, .body)?
	start, end := t.nodes[body].start, t.nodes[body].end
	if t.typ(body) == .block_statement {
		first := ctx.tokens.after(start + 1, true)?
		if first.start != end - 1 {
			opening_line, _ := t.line_column(start)
			first_line, _ := t.line_column(first.start)
			if first_line > opening_line {
				return c.unpaw_indent_string(first.start)
			}
			closing_line, _ := t.line_column(end - 1)
			if closing_line > opening_line {
				return none
			}
		}
	} else {
		range_start, _ := c.un_parenthesized_range(t, ctx.tokens, body)
		if range_indent := c.unpromises_line_indent_at(range_start) {
			if range_indent.starts_with(indent) && range_indent.len > indent.len {
				return range_indent
			}
		}
		body_line, _ := t.line_column(start)
		call_line, _ := t.line_column(t.nodes[call].start)
		if body_line > call_line {
			return c.unpaw_indent_string(start)
		}
	}
	for ancestor in c.unpromises_ancestor_starts(t, t.nodes[call].parent) {
		// At the start of its line, so all that is before it is its indentation.
		mut ancestor_indent := c.unpromises_line_indent_at(ancestor) or { continue }
		if c.vue.shifted {
			ancestor_indent = c.un_indent_string_at(ancestor)
		}
		if ancestor_indent.len < indent.len && indent.starts_with(ancestor_indent) {
			return indent + indent[ancestor_indent.len..]
		}
	}
	return indent + c.un_indent_unit(t, ctx.tokens)
}

// unpaw_expression_body_text ports getExpressionBodyText.
fn (c &Checker) unpaw_expression_body_text(ctx &UnCtx, body int, call int, child_indent string) string {
	start, end := c.un_parenthesized_range(ctx.t, ctx.tokens, body)
	source_indent := c.unpromises_line_indent_at(start) or {
		c.unpaw_indent_string(ctx.t.nodes[call].start)
	}
	return 'return ' + un_reindent_text(c.src[start..end], source_indent, child_indent) + ';'
}

// unpaw_replacement ports getSuggestion: the text of the async function, or none.
fn (mut c Checker) unpaw_replacement(ctx &UnCtx, call int) ?string {
	t := ctx.t
	if !c.unpaw_can_suggest_for_call(t, call) {
		return none
	}
	promise := unpromises_child(t, unpromises_child(t, call, .callee), .object)
	callback := unpromises_list(t, call, .arguments)[0]
	if !c.unpaw_can_suggest_for_callback(ctx, callback, call)
		|| c.unpaw_has_binding_conflict(ctx, promise, callback) {
		return none
	}
	params := unpromises_list(t, callback, .params)
	body := t.node(callback, .body)?
	// Direct eval can see callback bindings in the receiver or write to the original parameter.
	if unc_has_direct_eval(t, promise) || (params.len > 0 && unc_has_direct_eval(t, body)) {
		return none
	}
	promise_text := c.un_parenthesized_text(t, ctx.tokens, promise)
	mut initial := 'await ${promise_text};'
	if params.len > 0 {
		v := c.unb_find_variable(ctx.root, t, params[0])
		tree := c.scope_tree(ctx.root)
		if v < 0 || tree.variables[v].identifiers.len > 1 {
			return none
		}
		kind := if unb_has_write_after_initialization(tree, v) { 'let' } else { 'const' }
		initial = '${kind} ${c.un_text(t, params[0])} = ${initial}'
	}
	indent := c.unpaw_indent_string(t.nodes[call].start)
	child_indent := c.unpaw_child_indent(ctx, call, callback)?
	body_text := if t.typ(body) == .block_statement {
		js_trim(c.src[t.nodes[body].start + 1..t.nodes[body].end - 1])
	} else {
		c.unpaw_expression_body_text(ctx, body, call, child_indent)
	}
	mut lines := ['void (async () => {', child_indent + initial]
	if body_text != '' {
		lines << child_indent + body_text
	}
	lines << '${indent}})()'
	return lines.join(c.unb_linebreak())
}
