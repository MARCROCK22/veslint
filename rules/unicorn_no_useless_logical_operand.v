module rules

import estree
import time

// Port of the `unicorn/no-useless-logical-operand` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fix.

const unnulo_messages = {
	'no-useless-logical-operand': 'Simplify this `{{operator}}` expression.'
}

// unnulo_is_boolean tells whether the operand is the boolean literal, maybe in TypeScript wrappers:
// `true as boolean` and `true!` are the literal at run time.
fn unnulo_is_boolean(t &estree.EsTree, operand int, value bool) bool {
	return unc_is_boolean_literal(t, un_unwrap_ts_expression(t, operand), value)
}

// unnulo_removable ports getRemovableIdentityOperands: `true` in `&&` and `false` in `||`. The last
// one is the value of the expression, so it goes only where that value does not change.
fn (mut c Checker) unnulo_removable(mut ctx UnCtx, operands []int, identity bool) ![]int {
	t := ctx.t
	mut out := []int{}
	for i, operand in operands {
		if !unnulo_is_boolean(t, operand, identity) {
			continue
		}
		if i == operands.len - 1 && !c.un_is_boolean_context(ctx, t.nodes[operand].parent) {
			mut known := true
			for other in operands[..i] {
				if !c.unb_is_boolean(t, other, mut ctx.types)! {
					known = false
					break
				}
			}
			if !known {
				continue
			}
		}
		out << operand
	}
	return out
}

// unnulo_operand_text ports getOperandText.
fn (c &Checker) unnulo_operand_text(t &estree.EsTree, tokens &SourceTokens, node int, operand int, first bool) string {
	text := c.unb_logical_child_text(t, tokens, operand, unconditions_operator(t, node))
	return if first && !c.un_is_parenthesized(t, tokens, operand)
		&& c.unb_should_add_parens_to_expression_start(t, tokens, un_unwrap_ts_expression(t, operand), node) {
		'(${text})'
	} else {
		text
	}
}

// unnulo_fixes is the fix of the rule: none when the expression can not be replaced.
fn (c &Checker) unnulo_fixes(t &estree.EsTree, tokens &SourceTokens, node int, operands []int) []Fix {
	mut fixes := []Fix{}
	start, end := t.nodes[node].start, t.nodes[node].end
	if operands.len == 1 {
		fixes << c.unc_replace_node_with_expression(t, tokens, node, operands[0]) or { return [] }
	} else {
		mut texts := []string{cap: operands.len}
		for i, operand in operands {
			texts << c.unnulo_operand_text(t, tokens, node, operand, i == 0)
		}
		mut replacement := texts.join(' ${unconditions_operator(t, node)} ')
		if c.unb_needs_semicolon(t, tokens, tokens.before(start, false), replacement) {
			replacement = ';${replacement}'
		}
		fixes << fix_replace_range(start, end, replacement)
	}
	fixes << c.unb_fix_space_around_keyword(t, tokens, node)
	return fixes
}

fn (mut c Checker) lint_unicorn_no_useless_logical_operand(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut ctx := c.un_ctx(root, t, tokens, abs_path)
	for node in 0 .. t.nodes.len {
		if !un_is_logical(t, node) || !unc_is_outermost_logical(t, node)
			|| unc_is_reference_context(t, node) {
			continue
		}
		stats.checked++
		operator := unconditions_operator(t, node)
		identity := operator == '&&'
		operands := un_logical_operands(t, node, operator)
		mut target := operands[0]
		mut kept := [operands[0]]
		if !unnulo_is_boolean(t, operands[0], !identity) {
			removable := c.unnulo_removable(mut ctx, operands, identity)!
			if removable.len == 0 {
				continue
			}
			target = removable[0]
			kept = operands.filter(it !in removable)
			if kept.len == 0 {
				kept = [removable.last()]
			}
		}
		if kept.len == 1 && un_is_string_literal(t, un_unwrap_ts_expression(t, kept[0]))
			&& unc_is_in_directive_prologue(t, node) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, target)
			message_id: 'no-useless-logical-operand'
			data:       {
				'operator': operator
			}
		}
		parent := t.nodes[un_outermost_ts_expression(t, node)].parent
		replacement := un_unwrap_ts_expression(t, kept[0])
		// A bare `typeof missing` has no ReferenceError, and the operand of a logical expression has.
		if (kept.len == 1 && un_is_type(t, parent, .unary_expression)
			&& unconditions_operator(t, parent) == 'typeof' && t.typ(replacement) == .identifier
			&& c.unc_is_unresolved_variable(root, t, replacement))
			|| c.unb_would_remove_comments(tokens, unb_node_range(t, node), kept.map(c.unb_parenthesized_range(t, tokens, it)), false) {
			findings << finding
			continue
		}
		findings << c.unarrays2_with_fixes(finding, c.unnulo_fixes(t, tokens, node, kept))
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
