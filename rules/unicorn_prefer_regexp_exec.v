module rules

import time

// Port of the `unicorn/prefer-regexp-exec` rule of eslint-plugin-unicorn 81.0.2 (it has no options),
// with its fix.

const uprexec_messages = {
	'prefer-regexp-exec': 'Prefer `RegExp#exec()` over `String#match()`.'
}

fn (mut c Checker) uprexec_problem(mut ctx UnCtx, node int) ?Finding {
	t := ctx.t
	tokens := ctx.tokens
	if !un_is_method_call(t, node,
		arguments_length: 1
		optional_call:    false
		optional_member:  false
	) {
		return none
	}
	callee := t.node(node, .callee)?
	property := t.node(callee, .property)?
	computed := t.flag(callee, .computed) or { false }
	name := if computed {
		un_static_string_value(t, property)?
	} else {
		c.un_property_name_in(t, callee)?
	}
	if name != 'match' {
		return none
	}
	text := t.node(callee, .object)?
	argument := un_argument_at(t, node, 0)
	regexp := unb_unwrap_ts(t, argument)
	// `RegExp(…)` is as pure as its arguments.
	expressions := if unb_is_regexp_constructor(t, regexp) {
		t.list(regexp, .arguments)?
	} else {
		[regexp]
	}
	if c.un_is_boolean_context(ctx, node)
		|| c.unb_has_unparenthesized_optional_chain_element(t, tokens, text)
		|| !c.unb_is_string(t, text, mut ctx.types)
		|| expressions.any(unb_has_possible_side_effect(t, it)) {
		return none
	}
	value := c.unb_static_regexp(ctx.root, t, regexp)?
	if value.flags.contains('g') {
		return none
	}
	// The value of the constant does not count if its TypeScript type is not a RegExp.
	if c.unb_is_known_non_target(t, argument, UnbTypeOptions{
		...unb_reg_exp_options(true)
		treat_mixed_union_as_non_target: true
		no_static_type:                  true
	}, mut ctx.types) {
		return none
	}
	mut fixes := [
		if computed {
			unc_replace_string_raw(t, property, 'exec')
		} else {
			unarrays2_replace(t, property, 'exec')
		},
	]
	fixes << c.unc_swap_object_and_argument(t, tokens, node, -1)
	return c.unarrays2_with_fixes(Finding{
		stmt:       c.es_tree_position(t, property)
		message_id: 'prefer-regexp-exec'
	}, fixes)
}

fn (mut c Checker) lint_unicorn_prefer_regexp_exec(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
		if finding := c.uprexec_problem(mut ctx, node) {
			findings << finding
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
