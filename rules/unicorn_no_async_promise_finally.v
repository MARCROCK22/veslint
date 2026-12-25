module rules

import time

// Port of the `unicorn/no-async-promise-finally` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unapf_messages = {
	'no-async-promise-finally': 'Do not pass an async function to `Promise#finally()`.'
}

fn (mut c Checker) lint_unicorn_no_async_promise_finally(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if t.typ(callee) != .member_expression
			|| c.un_property_name_in(t, callee) or { '' } != 'finally' {
			continue
		}
		arguments := unpromises_list(t, node, .arguments)
		if arguments.len == 0 || !c.unapf_is_async_callback(ctx, arguments[0])
			|| c.unc_is_known_non_promise(t, unpromises_child(t, callee, .object), mut ctx.types) {
			continue
		}
		findings << Finding{
			stmt:       c.es_tree_position(t, arguments[0])
			message_id: 'no-async-promise-finally'
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unapf_is_async_callback ports isAsyncFinallyCallback.
fn (mut c Checker) unapf_is_async_callback(ctx &UnCtx, from int) bool {
	t := ctx.t
	mut node := un_unwrap_ts_expression(t, from)
	function := c.unc_function_from_identifier(ctx.root, t, node)
	if function >= 0 {
		node = function
	}
	return unb_is_function(t, node) && unpromises_flag(t, node, .async)
		&& !unpromises_flag(t, node, .generator)
}
