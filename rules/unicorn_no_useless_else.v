module rules

import estree
import time

// Port of the `unicorn/no-useless-else` rule of eslint-plugin-unicorn 81.0.2 (it has no options), with
// its fix.

const unuel_messages = {
	'no-useless-else': 'Unexpected `else` after a statement that exits.'
}

fn (mut c Checker) lint_unicorn_no_useless_else(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	mut x := c.unexits_context(root, t, tokens, abs_path)
	x.asks_branch_exit = true
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement {
			continue
		}
		stats.checked++
		alternate := t.node(node, .alternate) or { continue }
		consequent := t.node(node, .consequent) or { continue }
		if t.typ(t.nodes[node].parent) !in [.block_statement, .static_block, .switch_case]
			&& !unb_is_in_program(t, node) {
			continue
		}
		if !c.unexits_branch_always_exits(mut x, consequent) {
			continue
		}
		keyword := tokens.before(t.nodes[alternate].start, false) or { continue }
		has_fix, fix := c.merge_fixes(c.unuel_fixes(t, tokens, consequent, alternate))!
		findings << Finding{
			stmt:       c.position_range(keyword.start, keyword.end)
			message_id: 'no-useless-else'
			has_fix:    has_fix
			fix:        fix
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}

// unuel_starts_with_asi_hazard ports startsWithAsiHazard.
fn (c &Checker) unuel_starts_with_asi_hazard(token SourceToken) bool {
	text := c.token_text(token)
	return text.len > 0 && text[0] in [`[`, `(`, `<`, `/`, `\``, `+`, `-`]
}

// unuel_has_reindent_unsafe_token ports hasReindentUnsafeMultilineToken: a token of several lines but
// the text of a JSX element, whose white space at the line breaks JSX collapses.
fn unuel_has_reindent_unsafe_token(t &estree.EsTree, tokens &SourceTokens, node int) bool {
	for token in tokens.inside(t.nodes[node].start, t.nodes[node].end, false) {
		start, _ := t.line_column(token.start)
		end, _ := t.line_column(token.end)
		if start == end {
			continue
		}
		if token.kind == .jsx_text
			&& un_is_type(t, un_node_by_range_index(t, token.start) or { -1 }, .jsx_text) {
			continue
		}
		return true
	}
	return false
}

// unuel_needs_separator: what goes after the token would continue its statement.
fn (c &Checker) unuel_needs_separator(t &estree.EsTree, tokens &SourceTokens, last SourceToken, next SourceToken) bool {
	return c.unc_token_value(last) != ';'
		&& (c.unb_needs_semicolon(t, tokens, last, c.token_text(next))
			|| c.unuel_starts_with_asi_hazard(next))
}

// unuel_is_safe_to_move_alternate ports isSafeToMoveAlternate.
fn (c &Checker) unuel_is_safe_to_move_alternate(t &estree.EsTree, tokens &SourceTokens, consequent int, alternate int) bool {
	start, end := t.nodes[alternate].start, t.nodes[alternate].end
	is_block := t.typ(alternate) == .block_statement
	if t.typ(consequent) != .block_statement {
		// The first token of a block's body, or its closing brace.
		first := tokens.after(if is_block { start + 1 } else { start }, false) or { return false }
		last := tokens.before(t.nodes[consequent].end, false) or { return false }
		if c.unuel_needs_separator(t, tokens, last, first) {
			return false
		}
	}
	// hasSameLineFollowingTokenOrComment
	line, _ := t.line_column(end)
	following := tokens.after(end, false)
	if next := following {
		next_line, _ := t.line_column(next.start)
		if line == next_line {
			return false
		}
	}
	comments := tokens.comments_after(end)
	if comments.len > 0 {
		comment_line, _ := t.line_column(comments[0].start)
		if line == comment_line {
			return false
		}
	}
	last := tokens.before(if is_block { end - 1 } else { end }, false) or { return true }
	next := following or { return true }
	return !c.unuel_needs_separator(t, tokens, last, next)
}

fn (c &Checker) unuel_fixes(t &estree.EsTree, tokens &SourceTokens, consequent int, alternate int) []Fix {
	if unexits_has_direct_block_scoped_declaration(t, alternate)
		|| (t.typ(alternate) == .block_statement
			&& unuel_has_reindent_unsafe_token(t, tokens, alternate))
		|| !c.unuel_is_safe_to_move_alternate(t, tokens, consequent, alternate) {
		return []
	}
	start, end := t.nodes[consequent].end, t.nodes[alternate].end
	if un_has_comment_in_range(tokens, start, t.nodes[alternate].start) {
		return []
	}
	text := c.unc_unwrapped_branch_text(t, tokens, alternate)
	return [
		fix_replace_range(start, end, if text == '' { '' } else { c.unb_linebreak() + text }),
		// Other rules must not change the branch whose exit makes the `else` useless.
		fix_insert_at(t.nodes[consequent].start, ''),
		fix_insert_at(start, ''),
	]
}
