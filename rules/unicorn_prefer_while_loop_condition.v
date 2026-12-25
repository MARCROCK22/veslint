module rules

import estree
import time
import treesitter { node_end, node_start }

// Port of the `unicorn/prefer-while-loop-condition` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options), with its fixes.

const upwlc_messages = {
	'prefer-while-loop-condition': 'Prefer putting the condition in the `while` statement.'
}

fn (mut c Checker) lint_unicorn_prefer_while_loop_condition(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	for node in 0 .. t.nodes.len {
		if t.typ(node) !in [.do_while_statement, .for_statement, .while_statement] {
			continue
		}
		stats.checked++
		body := t.node(node, .body) or { continue }
		if !upwlc_is_infinite(t, node) || t.typ(body) != .block_statement
			|| un_is_type(t, t.nodes[node].parent, .labeled_statement) {
			continue
		}
		statements := t.list(body, .body) or { continue }
		if statements.len == 0 {
			continue
		}
		first := statements[0]
		if t.typ(first) != .if_statement || t.node(first, .alternate) != none
			|| !upwlc_is_only_break(t, unternary_node(t, first, .consequent))
			|| statements[1..].any(upwlc_has_break(t, it)) || c.upwlc_cannot_lift(root, t, body, first) {
			continue
		}
		finding := Finding{
			stmt:       c.es_tree_position(t, first)
			message_id: 'prefer-while-loop-condition'
		}
		mut commented := unb_node_range(t, node)
		if t.typ(node) == .do_while_statement {
			if comment := c.unb_last_trailing_comment_on_same_line(t, tokens, node, false) {
				commented = UnbRange{commented.start, comment.end}
			}
		}
		mut kept_start := t.nodes[first].end
		if comment := c.unb_last_trailing_comment_on_same_line(t, tokens, first, false) {
			kept_start = comment.end
		}
		if c.unb_would_remove_comments(tokens, commented, [
			UnbRange{kept_start, t.nodes[body].end},
		], false) {
			findings << finding
			continue
		}
		has_fix, fix := c.merge_fixes(c.upwlc_fixes(t, tokens, node, first))!
		findings << Finding{
			...finding
			has_fix: has_fix
			fix:     fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// upwlc_is_infinite ports isInfiniteLoop: `while (true)`, `do … while (true)` or `for (;;)`.
fn upwlc_is_infinite(t &estree.EsTree, node int) bool {
	test := unternary_node(t, node, .test)
	if t.typ(node) == .for_statement {
		return t.node(node, .init) == none && t.node(node, .update) == none
			&& (test < 0 || unc_is_boolean_literal(t, test, true))
	}
	return unc_is_boolean_literal(t, test, true)
}

// upwlc_is_break ports isUnlabeledBreakStatement.
fn upwlc_is_break(t &estree.EsTree, node int) bool {
	return un_is_type(t, node, .break_statement) && t.node(node, .label) == none
}

// upwlc_is_only_break ports getOnlyUnlabeledBreakStatement: `break;` or `{ break; }`.
fn upwlc_is_only_break(t &estree.EsTree, node int) bool {
	if un_is_type(t, node, .block_statement) {
		statements := t.list(node, .body) or { return false }
		return statements.len == 1 && upwlc_is_break(t, statements[0])
	}
	return upwlc_is_break(t, node)
}

// upwlc_has_break ports hasUnlabeledBreakStatement: a `break` of the loop the node is in.
fn upwlc_has_break(t &estree.EsTree, node int) bool {
	if upwlc_is_break(t, node) {
		return true
	}
	if unb_is_function(t, node) || t.typ(node) == .switch_statement || unc_is_loop(t, node) {
		return false
	}
	return t.children(node).any(upwlc_has_break(t, it))
}

// upwlc_cannot_lift ports hasUnsafeLiftReference: the test reads a name the body of the loop declares
// (but with `var`), or a direct `eval` could.
fn (mut c Checker) upwlc_cannot_lift(root C.vt_node, t &estree.EsTree, body int, first int) bool {
	test := unternary_node(t, first, .test)
	if unc_has_direct_eval(t, test) {
		return true
	}
	start, end := t.nodes[body].start, t.nodes[body].end
	tree := c.scope_tree(root)
	for reference in c.unc_references_inside(root, t, test) {
		v := tree.references[reference].resolved
		if v < 0 {
			continue
		}
		for def in tree.variables[v].defs {
			if !(def.kind == .variable && def.parent_kind == 'var') && node_start(def.name) >= start
				&& node_end(def.name) <= end {
				return true
			}
		}
	}
	return false
}

// upwlc_fixes ports fixLoop.
fn (c &Checker) upwlc_fixes(t &estree.EsTree, tokens &SourceTokens, node int, first int) []Fix {
	start, end := t.nodes[node].start, t.nodes[node].end
	body := unternary_node(t, node, .body)
	test := unternary_node(t, first, .test)
	// getLoopConditionText
	condition := if t.typ(test) == .unary_expression && unternary_operator(t, test) == '!' {
		c.un_text(t, unternary_node(t, test, .argument))
	} else {
		c.unb_negated_expression_text(t, tokens, test)
	}
	mut fixes := []Fix{}
	match t.typ(node) {
		.while_statement {
			loop_test := unternary_node(t, node, .test)
			fixes << fix_replace_range(t.nodes[loop_test].start, t.nodes[loop_test].end, condition)
		}
		.for_statement {
			fixes << fix_replace_range(start, t.nodes[body].start, 'while (${condition}) ')
		}
		else {
			// `do`
			fixes << fix_replace_range(start, start + 2, 'while (${condition})')
			fixes << fix_remove_range(t.nodes[body].end, end)
		}
	}
	fixes << c.unc_remove_statement(t, tokens, first, first, false)
	return fixes
}
