module rules

import time

// Port of the `unicorn/no-async-iterator-callback` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unaic_messages = {
	'no-async-iterator-callback': 'Do not pass an asynchronous callback to `Iterator#{{method}}()`; returned promises are not awaited.'
}

const unaic_methods = ['filter', 'forEach', 'some', 'every', 'find', 'flatMap']

fn (mut c Checker) lint_unicorn_no_async_iterator_callback(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		arguments := unpromises_list(t, node, .arguments)
		if t.typ(callee) != .member_expression || arguments.len == 0
			|| t.typ(arguments[0]) == .spread_element {
			continue
		}
		method := c.un_property_name_in(t, callee) or { continue }
		if method !in unaic_methods {
			continue
		}
		mut visited := map[int]bool{}
		if !c.unuita_is_iterator_expression(mut ctx, unpromises_child(t, callee, .object), mut
			visited)
			|| !(c.unaic_is_async_callback(ctx, arguments[0])
				|| c.unaic_has_promise_return_type(mut ctx, arguments[0]) or { false }) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, arguments[0])
			message_id: 'no-async-iterator-callback'
			data:       {
				'method': method
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unaic_is_async_callback ports isAsyncCallback.
fn (mut c Checker) unaic_is_async_callback(ctx &UnCtx, from int) bool {
	t := ctx.t
	mut node := unuita_unwrap(t, from)
	function := c.unc_function_from_identifier(ctx.root, t, node)
	if function >= 0 {
		node = function
	}
	return unb_is_function(t, node) && unpromises_flag(t, node, .async)
		&& !unpromises_flag(t, node, .generator)
}

// unaic_has_promise_return_type ports hasPromiseReturnType.
fn (mut c Checker) unaic_has_promise_return_type(mut ctx UnCtx, node int) !bool {
	typ := c.unb_type_of(ctx.t, node, ctx.abs_path, mut ctx.types.stats) or { return false }
	for signature in c.signatures_of(typ, signature_kind_call)! {
		returned := c.constrained(c.return_type(signature.id)!)!
		for part in c.constituents(returned)! {
			if c.unc_promise_kind(ctx.t, node, part)! == .target {
				return true
			}
		}
	}
	return false
}
