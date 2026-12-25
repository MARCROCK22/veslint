module rules

import estree
import offsets
import time

// Port of the `unicorn/no-duplicate-if-branches` rule of eslint-plugin-unicorn 81.0.2 (it has no
// options).

const unndib_messages = {
	'no-duplicate-if-branches': 'This branch has the same body as the branch on line {{line}}.'
}

// unndib_branches are the bodies of the `if` chain that starts at the statement.
fn unndib_branches(t &estree.EsTree, statement int) []int {
	mut out := []int{}
	mut node := statement
	for un_is_type(t, node, .if_statement) {
		out << t.node(node, .consequent) or { return out }
		node = t.node(node, .alternate) or { return out }
	}
	out << node
	return out
}

// unndib_statements ports getBranchStatements: the statements of a branch, without the empty ones.
fn unndib_statements(t &estree.EsTree, body int) []int {
	statements := if t.typ(body) == .block_statement {
		t.list(body, .body) or { []int{} }
	} else {
		[body]
	}
	return statements.filter(t.typ(it) != .empty_statement)
}

fn (c &Checker) unndib_is_same(t &estree.EsTree, tokens &SourceTokens, left []int, right []int) bool {
	if left.len == 0 || left.len != right.len {
		return false
	}
	for i, statement in left {
		if !c.unc_is_same_statement(t, tokens, statement, right[i]) {
			return false
		}
	}
	return true
}

fn (mut c Checker) lint_unicorn_no_duplicate_if_branches(root C.vt_node, abs_path string, mut stats Stats) ![]Finding {
	sw := time.new_stopwatch()
	mut findings := []Finding{}
	t := c.es_tree(root, abs_path) or { return findings }
	tokens := c.un_tokens(t)
	lines := offsets.line_starts(c.src)
	for node in 0 .. t.nodes.len {
		if t.typ(node) != .if_statement || unc_is_else_if(t, node) {
			continue
		}
		stats.checked++
		branches := unndib_branches(t, node)
		for i in 1 .. branches.len {
			if !c.unndib_is_same(t, tokens, unndib_statements(t, branches[i]), unndib_statements(t,
				branches[i - 1])) {
				continue
			}
			line, _ := c.line_column(lines, t.nodes[branches[i - 1]].start)
			findings << Finding{
				stmt:       c.es_tree_position(t, branches[i])
				message_id: 'no-duplicate-if-branches'
				data:       {
					'line': line.str()
				}
			}
		}
	}
	stats.eval_ms += ms(sw.elapsed())
	return findings
}
