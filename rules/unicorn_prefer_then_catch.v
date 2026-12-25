module rules

import estree
import time

// Port of the `unicorn/prefer-then-catch` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its suggestion.

const unptc_messages = {
	'prefer-then-catch':            'Prefer `.then(…).catch(…)` over passing a rejection handler to `.then()`.'
	'prefer-then-catch/suggestion': 'Move the rejection handler to `.catch()`.'
}

fn (mut c Checker) lint_unicorn_prefer_then_catch(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			methods:          ['then']
			arguments_length: 2
			optional_call:    false
			optional_member:  false
			computed:         false
		) {
			continue
		}
		arguments := unpromises_list(t, node, .arguments)
		if arguments.any(c.unptc_is_nullish(root, t, it))
			|| !(c.unptc_can_result_catch(mut ctx, node) or { true }) {
			continue
		}
		mut suggestions := []Suggestion{}
		if fix := c.unptc_fix(t, tokens, node, arguments[1]) {
			suggestions << Suggestion{
				message_id: 'prefer-then-catch/suggestion'
				fix:        fix
			}
		}
		findings << Finding{
			stmt:        c.es_tree_position(t, unpromises_child(t, unpromises_child(t, node, .callee),
				.property))
			message_id:  'prefer-then-catch'
			suggestions: suggestions
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unptc_is_nullish ports isNullish.
fn (mut c Checker) unptc_is_nullish(root C.vt_node, t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	return match t.typ(node) {
		.literal { c.unb_is_null_literal(t, node) }
		.unary_expression { t.string_of(node, .operator) or { '' } == 'void' }
		.identifier { un_is_undefined(t, node) && c.unb_is_global_identifier(root, t, node) }
		else { false }
	}
}

// unptc_can_result_catch ports canThenResultCatch: true without type information.
fn (mut c Checker) unptc_can_result_catch(mut ctx UnCtx, node int) !bool {
	t := ctx.t
	object := unpromises_child(t, unpromises_child(t, node, .callee), .object)
	typ := c.unb_type_of(t, object, ctx.abs_path, mut ctx.types.stats) or { return true }
	receiver := c.unc_non_nullable_type(typ)!
	if unc_is_unknown_type(receiver) {
		return true
	}
	symbol := c.unb_type_symbol(receiver)!
	if symbol.name != 'Promise' || !c.unc_is_default_library_symbol(symbol)! {
		return false
	}
	result := c.unb_type_of(t, node, ctx.abs_path, mut ctx.types.stats) or { return true }
	call := t.ts_node(node) or { return true }
	for part in c.constituents(result)! {
		method := c.property(part, 'catch')!
		if method.is_null()
			|| c.signatures_of(c.symbol_type_at(method, c.symbol_location(call))!, signature_kind_call)!.len == 0 {
			return false
		}
	}
	return true
}

// unptc_fix ports getSuggestion.
fn (c &Checker) unptc_fix(t &estree.EsTree, tokens &SourceTokens, node int, handler int) ?Fix {
	unwrapped := un_unwrap_ts_expression(t, handler)
	if t.typ(unwrapped) != .identifier && !unb_is_function(t, unwrapped) {
		return none
	}
	range := c.un_argument_removal_range(t, tokens, handler)?
	_, last := c.un_parenthesized_range(t, tokens, handler)
	mut end := range.end
	mut after := tokens.after(last, true)?
	if after.is_comment() {
		return none
	}
	if c.token_is(after, ',') {
		end = after.end
		after = tokens.after(after.end, true)?
		if after.is_comment() {
			return none
		}
	}
	if un_would_remove_comments(tokens, range.start, end, [un_range(t, handler)]) {
		return none
	}
	text := '.catch(${c.un_parenthesized_text(t, tokens, handler)})'
	_, fix := c.merge_fixes([fix_remove_range(range.start, end),
		fix_insert_at(t.nodes[node].end, text)]) or {
		return none
	}
	return fix
}
