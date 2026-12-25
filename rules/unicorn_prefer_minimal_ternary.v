module rules

import estree
import json2
import time

// Port of the `unicorn/prefer-minimal-ternary` rule of eslint-plugin-unicorn 81.0.2, with its options,
// its fixes and its suggestions, in the template of a .vue file too (checkVueTemplate). It reads types
// to know whether joining the two branches keeps theirs.

const upmint_messages = {
	'prefer-minimal-ternary': 'Move the ternary into the varying part of the expression.'
}

fn upmint_options(options []json2.Any) !UnbMinimalOptions {
	return unb_minimal_options(unicorn_prefer_minimal_ternary, options)!
}

fn (mut c Checker) lint_unicorn_prefer_minimal_ternary(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	o := upmint_options(c.rule_options(unicorn_prefer_minimal_ternary))!
	mut findings := c.vue_wrap_template(unicorn_prefer_minimal_ternary, abs_path, mut stats)!
	sw := time.new_stopwatch()
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .conditional_expression || !t.visits(node) {
			continue
		}
		stats.checked++
		consequent := t.node(node, .consequent) or { continue }
		alternate := t.node(node, .alternate) or { continue }
		if !c.unb_is_minimal_ternary(t, tokens, consequent, alternate, o, mut ctx.types) {
			continue
		}
		mut is_safe := false
		if safe := c.unb_type_safety_to_minimize(t, tokens, consequent, alternate, mut ctx.types) {
			if !safe {
				continue
			}
			is_safe = true
		} else {
			is_safe = c.unb_is_syntax_safe_to_minimize(t, tokens, consequent, alternate)
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, node)
			message_id: 'prefer-minimal-ternary'
		}
		if !is_safe && t.typ(consequent) != .object_expression {
			findings << finding
			continue
		}
		fix := c.upmint_fix(ctx, node) or {
			findings << finding
			continue
		}
		if is_safe {
			findings << Finding{
				...finding
				has_fix: true
				fix:     fix
			}
		} else {
			findings << Finding{
				...finding
				suggestions: [
					Suggestion{
						message_id: 'prefer-minimal-ternary'
						fix:        fix
					},
				]
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upmint_makes_a_value: the ternary is where a member access, a reference, is not the same as its
// value.
fn upmint_makes_a_value(t &estree.EsTree, node int) bool {
	parent := t.nodes[node].parent
	if parent < 0 || parent in t.foreign {
		return false
	}
	return match t.typ(parent) {
		.call_expression { unternary_node(t, parent, .callee) == node }
		.tagged_template_expression { unternary_node(t, parent, .tag) == node }
		.unary_expression { unternary_operator(t, parent) == 'delete' }
		else { int(t.typ(parent)) >= int(estree.NodeType.ts_abstract_accessor_property) }
	}
}

// upmint_fix ports fixMinimalTernary; none when it aborts.
fn (c &Checker) upmint_fix(ctx &UnCtx, node int) ?Fix {
	t := ctx.t
	tokens := ctx.tokens
	in_template := c.vue_wrap_text.snippet != unsafe { nil }
	// Attributes require quote escaping and may contain statements, so they are only reported.
	if in_template && (c.vue_wrap_text.in_attribute || unc_ancestor(t, node, [.block_statement]) >= 0) {
		return none
	}
	start, end := t.nodes[node].start, t.nodes[node].end
	consequent := unternary_node(t, node, .consequent)
	if tokens.comments_inside(start, end).len > 0
		|| (t.typ(consequent) == .member_expression && upmint_makes_a_value(t, node)) {
		return none
	}
	mut text := c.unb_minimal_expression_text(t, tokens, consequent, unternary_node(t, node, .alternate),
		unternary_node(t, node, .test))?
	// A statement starting with `let[…]` is parsed as a declaration in scripts: `/^let\s*\[/u`.
	if text.starts_with('let') && unb_trim_start(text[3..]).starts_with('[') {
		return none
	}
	if t.typ(consequent) == .object_expression || (t.typ(consequent) == .binary_expression
		&& unternary_operator(t, consequent) == 'in') {
		text = '(${text})'
	}
	if !in_template && !c.un_is_parenthesized(t, tokens, node)
		&& c.unb_needs_semicolon(t, tokens, tokens.before(start, false), text) {
		text = ';${text}'
	}
	return fix_replace_range(start, end, text)
}
