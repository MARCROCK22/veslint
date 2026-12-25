module rules

import estree
import time

// Port of the `unicorn/no-unnecessary-splice` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const ununs_messages = {
	'no-op':   'This `splice()` call does not change the array.'
	'shift':   'Prefer `.shift()` over `.splice()`.'
	'unshift': 'Prefer `.unshift()` over `.splice()`.'
	'pop':     'Prefer `.pop()` over `.splice()`.'
	'push':    'Prefer `.push()` over `.splice()`.'
	'empty':   'Prefer setting `.length = 0` over `.splice()` to empty an array.'
}

fn (mut c Checker) lint_unicorn_no_unnecessary_splice(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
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
			methods:         ['splice']
			allow_spread:    false
			optional_call:   false
			optional_member: false
			computed:        false
		) {
			continue
		}
		arguments := unarrays1_arguments(t, node)
		// `minimumArguments: 0` is given: no spread argument.
		if arguments.any(t.typ(it) == .spread_element) {
			continue
		}
		object := unarrays1_object(t, node)
		if un_has_optional_chain_element(t, object)
			|| ununs_has_optional_chain_in_computed_property(t, object) {
			continue
		}
		replacement := c.unarrays1_splice_replacement(t, node) or { continue }
		// `splice()` converts the start even when it deletes nothing.
		if (replacement.message_id == 'no-op' && arguments.len > 0
			&& c.un_is_bigint(mut ctx, arguments[0], unb_bigint_options()))
			|| c.un_should_skip_known_non_array_receiver(mut ctx, object)
			|| (replacement.message_id == 'empty' && !unc_is_value_not_usable(t, node)) {
			continue
		}
		mut finding := Finding{
			stmt:       c.es_tree_position(t, unarrays1_property(t, node))
			message_id: replacement.message_id
		}
		if fix := c.ununs_fix(t, tokens, node, replacement) {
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

// ununs_has_optional_chain_in_computed_property ports hasOptionalChainInComputedProperty.
fn ununs_has_optional_chain_in_computed_property(t &estree.EsTree, from int) bool {
	node := un_unwrap_ts_expression(t, from)
	if node < 0 {
		return false
	}
	if t.typ(node) != .member_expression {
		return t.typ(node) == .call_expression
			&& ununs_has_optional_chain_in_computed_property(t, t.node(node, .callee) or { -1 })
	}
	return (unarrays1_flag(t, node, .computed)
		&& un_has_optional_chain_element(t, t.node(node, .property) or { return false }))
		|| ununs_has_optional_chain_in_computed_property(t, t.node(node, .object) or { -1 })
}

fn ununs_has_comments_inside(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	return tokens.comments_inside(t.nodes[node].start, t.nodes[node].end).len > 0
}

// ununs_fix ports getFix.
fn (mut c Checker) ununs_fix(t &estree.EsTree, tokens &SourceTokens, call int, replacement UnArrays1Splice) ?Fix {
	if !unc_is_value_not_usable(t, call) || ununs_has_comments_inside(t, tokens, call) {
		return none
	}
	object := unarrays1_object(t, call)
	if replacement.message_id == 'no-op' {
		statement := t.nodes[call].parent
		parent := t.nodes[statement].parent
		// isRemovableStatement
		if !(un_is_type(t, parent, .program) || un_is_type(t, parent, .block_statement))
			|| ununs_has_comments_inside(t, tokens, statement)
			|| un_last_trailing_comment_on_same_line(t, tokens, t.nodes[statement].end) != none
			|| un_has_side_effect(t, object)
			|| unarrays1_arguments(t, call).any(un_has_side_effect(t, it)) {
			return none
		}
		return c.unc_remove_statement(t, tokens, statement, statement, false)
	}
	object_text := c.un_member_object_text(t, tokens, object, call)
	start := t.nodes[call].start
	end := t.nodes[call].end
	if replacement.message_id == 'empty' {
		return fix_replace_range(start, end, '${object_text}.length = 0')
	}
	// `splice(array.length, 0, element)` reads the length before the element is evaluated, `push()`
	// after it.
	if replacement.message_id == 'push'
		&& replacement.arguments.any(un_has_side_effect(t, it)) {
		return none
	}
	mut texts := []string{}
	for argument in replacement.arguments {
		texts << c.un_parenthesized_text(t, tokens, argument)
	}
	return fix_replace_range(start, end, '${object_text}.${replacement.method}(${texts.join(', ')})')
}
